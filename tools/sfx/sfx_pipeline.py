#!/usr/bin/env python3
"""Sound-effect delivery pipeline for "Not a Sound" (docs/specs/sound.md, Appendix C as amended by Appendices E and F).

Python 3 + NumPy + the ffmpeg/ffprobe binaries. No SciPy, no soundfile. Generates nothing and
spends no credits: generation happens through the ElevenLabs tools, and the results are recorded
here with `record`. See README.md next to this file.

Commands
  init      <ledger> --batch NAME [ids...] [--priority P0] [--category c]   create/extend a ledger
  record    <ledger> <id> --session S [--flow F --node N --generation G --credits C --url U]
  failed    <ledger> <id> --reason TEXT [--session S]       a generation that failed / never started
  fetch     <ledger> [ids...]                   download every url that has no raw file yet
  process   <ledger> [ids...] [--force]         decode, treat, check, write the game file
  check     <ledger>                            group-level checks (compare clips with each other)
  leave-out <ledger> <id> --reason TEXT         leave a clip out by hand
  reopen    <ledger> <id> --ruling TEXT         Appendix E: reopen a left-out clip (attempts kept)
  derive    <ledger> <id> --from N [M] ...      Appendix E: attempt from earlier attempts + treatment
  promote   <ledger> [ids...]                   Appendix E: staged outputs that passed replace game files
  status    [--ledger L ...]                    every manifest clip: file, duration, peak, format
  selftest                                      unit tests on synthetic signals (no files, no network)
"""

from __future__ import annotations

import argparse
import contextlib
import datetime as _dt
import fcntl
import hashlib
import json
import os
import subprocess
import sys
import tempfile
from pathlib import Path

import numpy as np

# ---------------------------------------------------------------------------------------------
# Paths and constants
# ---------------------------------------------------------------------------------------------

TOOL_DIR = Path(__file__).resolve().parent
PROJECT_DIR = TOOL_DIR.parent.parent  # P = projects/not-a-sound
DEFAULT_MANIFEST = PROJECT_DIR / "assets" / "audio" / "sfx_manifest.json"
DEFAULT_RAW_DIR = Path("/tmp/claude-0/s/197205128542/scratchpad/sfx_raw")

SR = 44100
SILENCE_DBFS = -50.0  # decode trim, one-shot lead, loop trim
LEAD_MAX_S = 0.002  # one-shot: at most 2 ms before the first sample above -50 dBFS
ENV_WIN_S = 0.005  # envelope: RMS in 5 ms windows
ENV_HOP_S = 0.0025  # hop 2.5 ms
ONSET_UP_DB = -30.0  # an onset is the envelope rising above -30 dB (re peak)
ONSET_QUIET_DB = -40.0  # ... after at least 60 ms below -40 dB
ONSET_QUIET_S = 0.060
SECOND_ONSET_PRE_S = 0.010  # cut 10 ms before a second onset
SECOND_ONSET_FADE_S = 0.010  # with a 10 ms fade-out
MIN_AFTER_CUT_S = 0.15  # less than 0.15 s left -> re-roll
TAIL_DB = -60.0  # tail cut where the envelope stays below -60 dB
TAIL_FADE_S = 0.020
HIGHPASS_HZ = 30
ONESHOT_PEAK_DBFS = -3.0
LOOP_XFADE_S = (0.080, 0.100, 0.120, 0.160)  # E1.2: tried in this order, the first that passes wins
SEAM_MAX_STEP = 0.02  # E1.2: floor of the limit; the limit is max(0.02, 95th percentile over K)
SEAM_MAX_SLOPE = 0.02
SEAM_K = 2205  # E1.2: K = the last 2205 and the first 2205 samples
SEAM_PCT = 95.0
SEAM_RMS_WIN_S = 0.050
SEAM_RMS_MAX_DB = 3.0
LOOP_RMS_DBFS = -20.0
LOOP_PEAK_MAX_DBFS = -6.0
MAX_FAILED_ATTEMPTS = 3  # the first generation + two re-rolls; then the clip is left out

# Single-hit clips: exactly one onset (matched on the manifest `group`).
SINGLE_HIT_PREFIXES = ("footstep_", "stalker_step_")
SINGLE_HIT_GROUPS = {
    "light_switch", "flashlight_click", "pistol_dry", "pistol_shot", "tap_drip", "cellar_drip",
    "metal_tick", "death_crack", "door_slam", "door_shove", "cellar_blow", "key_drop",
    "casing_soft", "ui_tap",
}
EXPECTED_ONSETS = {
    "heartbeat": (1, 2), "shutter_knock": (2, 4), "pipes_knock": (2, 4),
    "door_locked_rattle": (2, 3),
}
# Group checks
AMBIENCE_NO_THUD = ("house_settle", "shutter_knock", "pipes_knock", "fridge_shudder")
AMB_THUD_MIN_ONSETS = 2
AMB_THUD_MIN_CENTROID_HZ = 250.0
SURFACES = ("wood", "carpet", "tile", "concrete", "stairs", "debris")
PLAYER_VOICE_GROUPS = (
    "pant_winded", "breath_fear", "breath_hold_in", "breath_release", "breath_gasp",
    "player_startle",
)  # 2 + 3 + 1 + 1 + 1 + 1 = the nine voiced clips of section 7
VOICE_RATIO = (0.7, 1.4)
DRONE_GROUPS = ("tension_low", "tension_high", "death_drone")
DRONE_MIN_HZ = 150.0
DRONE_MAX_PEAK_DB = 20.0
VARIATION_MAX_CORR = 0.9
BUZZ_MIN_S = 0.200  # flashlight_buzz stays above -20 dB re peak for >= 200 ms
STUTTER_MAX_S = 0.080  # flashlight_stutter for < 80 ms
FLASH_DB = -20.0

STATUSES = ("pending", "generated", "ok", "left_out")

# --- Appendix E (rulings after the first generation pass) -------------------------------------
PASS_NAME = "fixes"  # attempts made under Appendix E carry "pass": "fixes"
TRIM_BELOW_PEAK_DB = 30.0  # E1.5: one-shot trim threshold = min(-50 dBFS, raw peak - 30 dB)
END_FADE_S = 0.020  # E1.5: every one-shot ends in a 20 ms raised-cosine fade-out
CUE_PRE_S = 0.010  # E1.6: cue clips start 10 ms before the first onset ...
CUE_FADE_IN_S = 0.005  # ... with a 5 ms raised-cosine fade-in
CUE_MAX_FIRST_ONSET_S = 0.015  # E1.6 acceptance
CUE_GROUPS = {  # E1.6 (plus every single-hit group)
    "bank_smash", "wood_splinter", "board_break_free", "board_drop", "cellar_door_burst",
    "padlock_skitter", "padlock_rattle", "door_locked_rattle", "window_rattle", "shutter_knock",
    "pipes_knock", "cabinet_snap", "drawer_yank", "drawer_shut", "closet_door", "locker_door",
    "sting_spotted", "stalker_stir", "stalker_snarl", "stalker_attack", "stalker_shriek", "heartbeat",
    "flashlight_cap", "battery_slide", "flashlight_stutter", "casing_hard", "bulb_burst",
    "pickup_pistol", "pickup_key", "pickup_ammo", "pickup_battery",
}
ATTACK_MIN_DB = -18.0  # E1.4 (i)
ATTACK_RISE_DB = 10.0  # E1.4 (ii) a rise of 10 dB ...
ATTACK_RISE_FRAMES = 16  # ... within 40 ms (16 frames)
ATTACK_HOLD_FRAMES = 48  # E1.4 (iii) no attack in the 120 ms before
STEP_THUMP_BAND = (30.0, 1100.0)  # E1.1 (i)
FLOOR_FC_HZ = 420.0  # E1.1 (ii) H(f) = 1 / (1 + (f/420)^4)
FLOOR_MIN_DB = -6.0
DEBRIS_FP_OVER_DB = 10.0
T6_SPLIT_HZ = 300.0
T6_GAINS_DB = (-3.0, -6.0, -9.0, -12.0)
T7_GAINS_DB = (3.0, 6.0, 9.0, 12.0)
T7_MAX_RATIO = 1.30
TREATMENTS = ("none", "T1", "T2", "T3", "T4", "T5", "T6", "T7",  # T8 is an acceptance option
              "T2b", "T9", "T10", "T11", "T12")  # Appendix F
# --- Appendix F (rulings on the last open sounds) ---------------------------------------------
PASS_F = "last_gaps"  # attempts made under Appendix F carry "pass": "last_gaps"
HOP = int(round(ENV_HOP_S * SR))  # one envelope hop: 110 samples (2.5 ms)
CUE_PRE_HOPS = 4  # F1.1: the file starts exactly four hops (440 samples) before the onset frame
CUE_MAX_CORRECTIONS = 2  # F1.1: at most two start corrections, then the attempt fails
F12_MIN_GAIN_S = 0.010  # F1.2: a late cue file is replaced by a candidate at least 10 ms earlier
RING_FADE_IN_S = 0.030  # T10 / T11 / T12
RING_FADE_OUT_S = 0.150  # T10 / T11 / T12: in place of the 20 ms fade-out
T9_PART_S = 0.300
T9_MIX = ((0, 0.000, 1.000, 1.00), (1, 0.070, 0.708, 1.00), (0, 0.300, 0.708, 1.05), (1, 0.365, 0.501, 0.95))
T2B_WITHIN_S, T2B_MAX_KEPT, T2B_TAIL_S, T2B_GAP_S = 0.58, 3, 0.42, 0.010
T11_SKIP_S, T11_MAX_S = 0.040, 2.60
T12_LEN_S, T12_HOLD_S, T12_END_DB = 2.500, 0.40, -40.0
T12_PARTIALS = ((6180.0, 1.0), (6040.0, 0.25), (6330.0, 0.25))


def is_single_hit(group: str) -> bool:
    return group.startswith(SINGLE_HIT_PREFIXES) or group in SINGLE_HIT_GROUPS


def is_cue(group: str) -> bool:
    """E1.6 cue groups: every single-hit group and the listed ones."""
    return is_single_hit(group) or group in CUE_GROUPS


def now() -> str:
    return _dt.datetime.now(_dt.timezone.utc).replace(microsecond=0).isoformat()


def db(x: float) -> float:
    return float(20.0 * np.log10(max(float(x), 1e-12)))


def undb(d: float) -> float:
    return float(10.0 ** (d / 20.0))


def r4(x):
    if isinstance(x, (float, np.floating)):
        return round(float(x), 4)
    if isinstance(x, dict):
        return {k: r4(v) for k, v in x.items()}
    if isinstance(x, (list, tuple)):
        return [r4(v) for v in x]
    if isinstance(x, np.integer):
        return int(x)
    if isinstance(x, np.bool_):
        return bool(x)
    return x


# ---------------------------------------------------------------------------------------------
# ffmpeg I/O
# ---------------------------------------------------------------------------------------------


def decode(path: Path | str, channels: int = 1) -> np.ndarray:
    """Decode any file to float32 at 44.1 kHz. Returns shape (n,) for mono, (n, ch) otherwise."""
    cmd = ["ffmpeg", "-v", "error", "-nostdin", "-i", str(path), "-f", "f32le",
           "-ac", str(channels), "-ar", str(SR), "-"]
    res = subprocess.run(cmd, capture_output=True, check=False)
    if res.returncode != 0:
        raise RuntimeError(f"ffmpeg decode failed for {path}: {res.stderr.decode(errors='replace')[-400:]}")
    a = np.frombuffer(res.stdout, dtype=np.float32).copy()
    if channels > 1:
        a = a[: len(a) - len(a) % channels].reshape(-1, channels)
    return a


def _pipe(x: np.ndarray, out_args: list[str], capture: bool) -> bytes:
    ch = 1 if x.ndim == 1 else x.shape[1]
    cmd = ["ffmpeg", "-v", "error", "-nostdin", "-y", "-f", "f32le", "-ar", str(SR), "-ac", str(ch),
           "-i", "-"] + out_args
    res = subprocess.run(cmd, input=np.ascontiguousarray(x, dtype=np.float32).tobytes(),
                         capture_output=True, check=False)
    if res.returncode != 0:
        raise RuntimeError(f"ffmpeg failed: {' '.join(out_args)}: {res.stderr.decode(errors='replace')[-400:]}")
    return res.stdout


def highpass(x: np.ndarray, hz: int = HIGHPASS_HZ) -> np.ndarray:
    out = _pipe(x, ["-af", f"highpass=f={hz}", "-f", "f32le", "-"], capture=True)
    y = np.frombuffer(out, dtype=np.float32).copy()
    if x.ndim > 1:
        y = y.reshape(-1, x.shape[1])
    return y[: len(x)]


def _filter(x: np.ndarray, af: str) -> np.ndarray:
    out = _pipe(x, ["-af", af, "-f", "f32le", "-"], capture=True)
    y = np.frombuffer(out, dtype=np.float32).copy()
    if x.ndim > 1:
        y = y.reshape(-1, x.shape[1])
    return y


FIREQ_DELAY_S = 0.01


def firequalizer(x: np.ndarray, entries: list[tuple[float, float]]) -> np.ndarray:
    """T1 / T7: ffmpeg firequalizer with gain_entry 'entry(f,dB);...' (gain linear in dB over linear
    frequency between entries), zero phase so nothing moves in time; same length as the input."""
    ge = ";".join(f"entry({f:g},{g:g})" for f, g in entries)
    d = int(round(FIREQ_DELAY_S * SR))  # firequalizer's linear-phase FIR delays by `delay`: removed here
    y = _filter(x, f"firequalizer=gain_entry='{ge}':zero_phase=on:delay={FIREQ_DELAY_S}")[d:]
    if len(y) < len(x):
        y = np.concatenate([y, np.zeros((len(x) - len(y),) + y.shape[1:], np.float32)])
    return y[: len(x)]


def change_speed(x: np.ndarray, speed: float) -> np.ndarray:
    """Play at `speed` (0.96 = 4 % lower and longer): asetrate + aresample back to 44.1 kHz."""
    return _filter(x, f"asetrate={int(round(SR * speed))},aresample={SR}")


def encode_wav(x: np.ndarray, path: Path) -> None:
    _pipe(x, ["-c:a", "pcm_s16le", "-ar", str(SR), "-f", "wav", str(path)], capture=False)


def encode_ogg(x: np.ndarray, path: Path) -> None:
    _pipe(x, ["-c:a", "libvorbis", "-q:a", "5", "-ar", str(SR), "-f", "ogg", str(path)], capture=False)


def probe(path: Path) -> dict:
    res = subprocess.run(["ffprobe", "-v", "error", "-show_entries",
                          "stream=codec_name,sample_rate,channels,bits_per_sample,sample_fmt:format=duration",
                          "-of", "json", str(path)], capture_output=True, check=False)
    if res.returncode != 0:
        return {"error": res.stderr.decode(errors="replace")[-200:]}
    j = json.loads(res.stdout or b"{}")
    st = (j.get("streams") or [{}])[0]
    return {"codec": st.get("codec_name"), "sample_rate": int(st.get("sample_rate", 0) or 0),
            "channels": st.get("channels"), "sample_fmt": st.get("sample_fmt"),
            "duration_s": float((j.get("format") or {}).get("duration", 0) or 0)}


# ---------------------------------------------------------------------------------------------
# Signal analysis (pure NumPy; unit-tested by `selftest`)
# ---------------------------------------------------------------------------------------------


def mono(x: np.ndarray) -> np.ndarray:
    return x if x.ndim == 1 else x.mean(axis=1)


def peak_abs(x: np.ndarray) -> float:
    return float(np.max(np.abs(x))) if x.size else 0.0


def trim_silence(x: np.ndarray, thr_dbfs: float = SILENCE_DBFS, pre_s: float = 0.0,
                 trim_end: bool = True) -> tuple[np.ndarray, int]:
    """Trim leading (and trailing) samples below thr_dbfs; keep up to pre_s before the first loud
    sample. Returns (trimmed, index of first loud sample in the input) or (empty, -1)."""
    a = np.abs(x) if x.ndim == 1 else np.max(np.abs(x), axis=1)
    loud = np.nonzero(a > undb(thr_dbfs))[0]
    if loud.size == 0:
        return x[:0], -1
    first, last = int(loud[0]), int(loud[-1])
    start = max(0, first - int(round(pre_s * SR)))
    end = last + 1 if trim_end else len(x)
    return x[start:end], first


def envelope_db(x: np.ndarray) -> np.ndarray:
    """RMS in 5 ms windows, hop 2.5 ms, in dB relative to the clip's (sample) peak."""
    m = mono(x).astype(np.float64)
    win, hop = int(round(ENV_WIN_S * SR)), int(round(ENV_HOP_S * SR))
    pk = peak_abs(m)
    if m.size == 0 or pk == 0.0:
        return np.full(1, -200.0)
    if m.size < win:
        m = np.pad(m, (0, win - m.size))
    n = 1 + (m.size - win) // hop
    c = np.concatenate(([0.0], np.cumsum(m * m)))
    starts = np.arange(n) * hop
    rms = np.sqrt(np.maximum((c[starts + win] - c[starts]) / win, 0.0))
    return 20.0 * np.log10(np.maximum(rms, 1e-12) / pk)


def onset_frames(env: np.ndarray) -> list[int]:
    """Onset = envelope rising above -30 dB after at least 60 ms below -40 dB; the first sound
    counts as one (the clip starts armed)."""
    need = int(np.ceil(ONSET_QUIET_S / ENV_HOP_S - 1e-9))
    armed, quiet, out = True, 0, []
    for i, v in enumerate(env):
        if v < ONSET_QUIET_DB:
            quiet += 1
            if quiet >= need:
                armed = True
        else:
            quiet = 0
        if v > ONSET_UP_DB and armed:
            out.append(i)
            armed = False
    return out


def onset_samples(x: np.ndarray) -> list[int]:
    hop = int(round(ENV_HOP_S * SR))
    return [i * hop for i in onset_frames(envelope_db(x))]


def fade_out(x: np.ndarray, seconds: float) -> np.ndarray:
    n = min(len(x), int(round(seconds * SR)))
    if n <= 0:
        return x
    y = x.copy()
    g = np.linspace(1.0, 0.0, n, dtype=np.float64)
    y[-n:] = (y[-n:] * (g if y.ndim == 1 else g[:, None])).astype(y.dtype)
    return y


def rc_fade_out(x: np.ndarray, seconds: float) -> np.ndarray:
    """Raised-cosine fade-out over the last `seconds`; the last sample is 0."""
    n = min(len(x), int(round(seconds * SR)))
    if n <= 0:
        return x
    y = x.astype(np.float64).copy()
    g = 0.5 * (1.0 + np.cos(np.pi * np.arange(1, n + 1) / n))
    y[-n:] *= g if y.ndim == 1 else g[:, None]
    return y.astype(np.float32)


def rc_fade_in(x: np.ndarray, seconds: float = 0.0, samples: int | None = None) -> np.ndarray:
    """Raised-cosine fade-in over the first `seconds` (or `samples`); the first sample is 0."""
    n = min(len(x), int(round(seconds * SR)) if samples is None else int(samples))
    if n <= 0:
        return x
    y = x.astype(np.float64).copy()
    g = 0.5 * (1.0 - np.cos(np.pi * np.arange(n) / n))
    y[:n] *= g if y.ndim == 1 else g[:, None]
    return y.astype(np.float32)


def tail_cut(x: np.ndarray, fade_s: float = END_FADE_S) -> tuple[np.ndarray, float]:
    """Cut where the envelope stays below -60 dB (re peak) to the end; then the 20 ms raised-cosine
    fade-out that E1.5 gives every one-shot, whether or not anything was cut (T10/T11: 150 ms)."""
    env = envelope_db(x)
    win, hop = int(round(ENV_WIN_S * SR)), int(round(ENV_HOP_S * SR))
    above = np.nonzero(env >= TAIL_DB)[0]
    end = len(x) if above.size == 0 else min(len(x), int(above[-1]) * hop + win)
    removed = (len(x) - end) / SR
    return rc_fade_out(x[:end], fade_s), removed


def attack_frames(env: np.ndarray) -> list[int]:
    """E1.4: an attack starts at frame k when e[k] >= -18 dB, e[k] - min(e[k-16..k-1]) >= 10 dB
    (frames before the file count as -120 dB) and no attack started in the 48 frames before."""
    e = np.concatenate([np.full(ATTACK_RISE_FRAMES, -120.0), np.asarray(env, dtype=np.float64)])
    out: list[int] = []
    for k in range(len(env)):
        v = e[k + ATTACK_RISE_FRAMES]
        if v < ATTACK_MIN_DB:
            continue
        if v - e[k:k + ATTACK_RISE_FRAMES].min() < ATTACK_RISE_DB:
            continue
        if out and k - out[-1] <= ATTACK_HOLD_FRAMES:
            continue
        out.append(k)
    return out


def attacks_info(x: np.ndarray) -> dict:
    """Attack times (E1.4) and the start of the loudest attack (highest envelope until the next one)."""
    env = envelope_db(x)
    at = attack_frames(env)
    times = [k * ENV_HOP_S for k in at]
    loud = None
    if at:
        peaks = [float(env[k:(at[i + 1] if i + 1 < len(at) else len(env))].max()) for i, k in enumerate(at)]
        loud = times[int(np.argmax(peaks))]
    return {"attacks": len(at), "attack_times_s": times[:12], "loudest_attack_s": loud}


def _spectrum(x: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
    m = mono(x).astype(np.float64)
    return np.fft.rfftfreq(m.size, 1.0 / SR), np.abs(np.fft.rfft(m)) ** 2


def band_energy(x: np.ndarray, lo: float, hi: float) -> float:
    """E(a-b) of Appendix E: sum of |X(f)|^2 over the bins with a <= f <= b (whole-file FFT)."""
    f, p = _spectrum(x)
    return float(p[(f >= lo) & (f <= hi)].sum())


def band_ratio_db(x: np.ndarray, num: tuple[float, float], den: tuple[float, float]) -> float:
    return float(10.0 * np.log10(max(band_energy(x, *num), 1e-30) / max(band_energy(x, *den), 1e-30)))


def air_ratio_db(x: np.ndarray) -> float:
    """breath_fear_02 acceptance: 10*log10(E(8000-16000) / E(500-8000))."""
    return band_ratio_db(x, (8000.0, 16000.0), (500.0, 8000.0))


def body_share_db(x: np.ndarray) -> float:
    """breath_hold_in_01 acceptance: 10*log10(E(100-2000) / E(100-16000))."""
    return band_ratio_db(x, (100.0, 2000.0), (100.0, 16000.0))


def thump_centroid_hz(x: np.ndarray) -> float:
    """E1.1 (i): C_T = sum(f |X|^2) / sum(|X|^2) over 30-1100 Hz."""
    f, p = _spectrum(x)
    sel = (f >= STEP_THUMP_BAND[0]) & (f <= STEP_THUMP_BAND[1])
    s = p[sel].sum()
    return float((f[sel] * p[sel]).sum() / s) if s > 0 else 0.0


def fft_filter(x: np.ndarray, kind: str, fc: float) -> np.ndarray:
    """Zero-phase FFT-domain filter: 'lp' H = 1/(1+(f/fc)^4), 'hp' H = (f/fc)^4/(1+(f/fc)^4).
    Zero-padded so the filter does not wrap around."""
    m = mono(x).astype(np.float64)
    n = 1 << int(np.ceil(np.log2(m.size + 8192)))
    f = np.fft.rfftfreq(n, 1.0 / SR)
    r = (f / fc) ** 4
    h = 1.0 / (1.0 + r) if kind == "lp" else r / (1.0 + r)
    return np.fft.irfft(np.fft.rfft(m, n) * h, n)[: m.size]


def floor_survival_db(x: np.ndarray) -> float:
    """E1.1 (ii): FP = 20 log10(max|y| / max|x|), y = x through 1/(1+(f/420)^4), zero phase."""
    return db(peak_abs(fft_filter(x, "lp", FLOOR_FC_HZ)) / max(peak_abs(mono(x)), 1e-12))


def fine_onset(x: np.ndarray) -> int:
    """Sample-accurate first onset for T6 alignment: first sample where the 5 ms RMS (hop 1 sample)
    rises above -30 dB re peak."""
    m = mono(x).astype(np.float64)
    win = int(round(ENV_WIN_S * SR))
    pk = peak_abs(m)
    if pk == 0 or m.size < win:
        return 0
    c = np.concatenate(([0.0], np.cumsum(m * m)))
    rms = np.sqrt(np.maximum((c[win:] - c[:-win]) / win, 0.0))
    idx = np.nonzero(rms > pk * undb(ONSET_UP_DB))[0]
    return int(idx[0]) if idx.size else 0


def longest_run_s(env: np.ndarray, thr_db: float) -> float:
    best = run = 0
    for v in env:
        run = run + 1 if v > thr_db else 0
        best = max(best, run)
    if best == 0:
        return 0.0
    return (best - 1) * ENV_HOP_S + ENV_WIN_S


def centroid_hz(x: np.ndarray) -> float:
    m = mono(x).astype(np.float64)
    if m.size < 2:
        return 0.0
    mag = np.abs(np.fft.rfft(m))
    f = np.fft.rfftfreq(m.size, 1.0 / SR)
    s = mag.sum()
    return float((mag * f).sum() / s) if s > 0 else 0.0


def loudest_window(x: np.ndarray, seconds: float = 0.100) -> np.ndarray:
    m = mono(x).astype(np.float64)
    n = int(round(seconds * SR))
    if m.size <= n:
        return m
    c = np.concatenate(([0.0], np.cumsum(m * m)))
    e = c[n:] - c[:-n]
    i = int(np.argmax(e))
    return m[i:i + n]


def equal_power_crossfade(x: np.ndarray, seconds: float) -> np.ndarray:
    """Tail over head: the last L samples are mixed over the first L with an equal-power curve
    (tail fading out, head fading in) and then dropped. Output is L samples shorter."""
    L = int(round(seconds * SR))
    if len(x) <= 2 * L:
        raise ValueError("clip too short for the crossfade")
    t = (np.arange(L, dtype=np.float64) + 0.5) / L
    fin, fout = np.sin(t * np.pi / 2), np.cos(t * np.pi / 2)
    if x.ndim > 1:
        fin, fout = fin[:, None], fout[:, None]
    y = x[:-L].astype(np.float64).copy()
    y[:L] = x[:L] * fin + x[-L:] * fout
    return y.astype(np.float32)


def _d2(b: np.ndarray) -> np.ndarray:
    """E1.2: d2[n] = |(s[n+2] - s[n+1]) - (s[n] - s[n-1])| inside one block."""
    return np.abs((b[3:] - b[2:-1]) - (b[1:-2] - b[:-3]))


def seam_check(x: np.ndarray) -> dict:
    """Loop step 3 as amended by E1.2, per channel, on samples divided by the channel's sample peak.
    K = the last 2205 and the first 2205 samples (differences inside each block only).
    sample step |s[0]-s[N-1]| <= max(0.02, p95 of d1 over K); slope step <= max(0.02, p95 of d2 over K);
    head and tail 50 ms RMS within 3 dB."""
    xs = x[:, None] if x.ndim == 1 else x
    n = int(round(SEAM_RMS_WIN_S * SR))
    chans, ok = [], True
    for c in range(xs.shape[1]):
        s = xs[:, c].astype(np.float64)
        pk = peak_abs(s)
        if pk == 0.0 or len(s) < max(2 * n, 2 * SEAM_K, 3):
            chans.append({"error": "silent or too short"})
            ok = False
            continue
        s = s / pk
        step = abs(s[0] - s[-1])
        slope = abs((s[1] - s[0]) - (s[-1] - s[-2]))
        r_head = db(np.sqrt(np.mean(s[:n] ** 2)))
        r_tail = db(np.sqrt(np.mean(s[-n:] ** 2)))
        head, tail = s[:SEAM_K], s[-SEAM_K:]
        d1 = np.concatenate([np.abs(np.diff(head)), np.abs(np.diff(tail))])
        d2 = np.concatenate([_d2(head), _d2(tail)])
        p1, p2 = float(np.percentile(d1, SEAM_PCT)), float(np.percentile(d2, SEAM_PCT))
        lim1, lim2 = max(SEAM_MAX_STEP, p1), max(SEAM_MAX_SLOPE, p2)
        # For information: how unusual the seam step is among all sample steps of the clip.
        steps = np.abs(np.diff(s))
        pct = float((steps < step).mean() * 100.0)
        cok = step <= lim1 and slope <= lim2 and abs(r_head - r_tail) <= SEAM_RMS_MAX_DB
        ok = ok and cok
        chans.append({"step": step, "slope": slope, "step_p95_k": p1, "slope_p95_k": p2,
                      "step_limit": lim1, "slope_limit": lim2, "rms_head_db": r_head, "rms_tail_db": r_tail,
                      "rms_diff_db": abs(r_head - r_tail), "median_inner_step": float(np.median(steps)),
                      "step_percentile": pct, "ok": bool(cok)})
    reasons = []
    for i, ch in enumerate(chans):
        if "error" in ch:
            reasons.append(f"ch{i} {ch['error']}")
            continue
        if ch["step"] > ch["step_limit"]:
            reasons.append(f"ch{i} sample step {ch['step']:.4f} > {ch['step_limit']:.4f}")
        if ch["slope"] > ch["slope_limit"]:
            reasons.append(f"ch{i} slope step {ch['slope']:.4f} > {ch['slope_limit']:.4f}")
        if ch["rms_diff_db"] > SEAM_RMS_MAX_DB:
            reasons.append(f"ch{i} head/tail RMS differ {ch['rms_diff_db']:.2f} dB > {SEAM_RMS_MAX_DB}")
    return {"ok": ok, "channels": chans, "reason": "; ".join(reasons)}


def drone_peak(x: np.ndarray) -> dict:
    """Averaged magnitude spectrum (8192-pt Hann frames, 50 % overlap). Reports the strongest bin
    above 150 Hz against (a) the median of the whole spectrum and (b) the median of the spectrum
    within +/-1/6 octave of it (local). The verdict uses (b); see README "drone check"."""
    m = mono(x).astype(np.float64)
    nfft = 8192
    if m.size < nfft:
        m = np.pad(m, (0, nfft - m.size))
    hop = nfft // 2
    w = np.hanning(nfft)
    frames = 1 + (m.size - nfft) // hop
    acc = np.zeros(nfft // 2 + 1)
    for i in range(frames):
        acc += np.abs(np.fft.rfft(m[i * hop:i * hop + nfft] * w))
    mag = acc / frames
    f = np.fft.rfftfreq(nfft, 1.0 / SR)
    spec_db = 20 * np.log10(np.maximum(mag, 1e-12))
    # E1.3: encoder cut = the highest bin within 40 dB of the median of the whole spectrum;
    # f_top = min(16 kHz, cut / 2^(1/6)); every bin from 150 Hz to f_top against the median of the
    # bins within +/- 1/6 octave of it.
    global_med = float(np.median(spec_db))
    live = np.nonzero(spec_db >= global_med - 40.0)[0]
    cutoff = float(f[live[-1]]) if live.size else 16000.0
    top = min(16000.0, cutoff * 2 ** (-1 / 6))
    band = np.nonzero((f >= DRONE_MIN_HZ) & (f <= top))[0]
    best = {"freq_hz": 0.0, "over_local_db": -999.0, "over_global_db": -999.0}
    lo_edges = np.searchsorted(f, f[band] * 2 ** (-1 / 6), side="left")
    hi_edges = np.searchsorted(f, f[band] * 2 ** (1 / 6), side="right")
    for k, b in enumerate(band):
        local = float(np.median(spec_db[lo_edges[k]:hi_edges[k]]))
        over = spec_db[b] - local
        if over > best["over_local_db"]:
            best = {"freq_hz": float(f[b]), "over_local_db": float(over),
                    "over_global_db": float(spec_db[b] - global_med)}
    best["max_over_global_db"] = float(spec_db[band].max() - global_med) if band.size else 0.0
    best["encoder_cut_hz"], best["f_top_hz"] = cutoff, top
    return best


def max_xcorr(a: np.ndarray, b: np.ndarray) -> float:
    """Peak of the normalised cross-correlation over all lags (alignment), |polarity|-blind."""
    a = mono(a).astype(np.float64)
    b = mono(b).astype(np.float64)
    na, nb = np.linalg.norm(a), np.linalg.norm(b)
    if na == 0 or nb == 0:
        return 0.0
    n = 1 << int(np.ceil(np.log2(len(a) + len(b) - 1)))
    c = np.fft.irfft(np.fft.rfft(a, n) * np.conj(np.fft.rfft(b, n)), n)
    return float(np.max(np.abs(c)) / (na * nb))


def measure(x: np.ndarray) -> dict:
    env = envelope_db(x)
    ons = onset_frames(env)
    pk = peak_abs(x)
    return {
        "duration_s": len(x) / SR,
        "channels": 1 if x.ndim == 1 else int(x.shape[1]),
        "peak_dbfs": db(pk),
        "rms_dbfs": db(np.sqrt(np.mean(np.square(x, dtype=np.float64)))) if x.size else -200.0,
        "onsets": len(ons),
        "onset_times_s": [i * ENV_HOP_S for i in ons][:12],
        "centroid_hz": centroid_hz(x),
        "loud100_centroid_hz": centroid_hz(loudest_window(x)),
        "above_m20_run_s": longest_run_s(env, FLASH_DB),
        **attacks_info(x),
        "env_max_s": float(np.argmax(env)) * ENV_HOP_S if env.size else 0.0,
        "env_max_minus_median_db": float(env.max() - np.median(env)) if env.size else 0.0,
    }


# ---------------------------------------------------------------------------------------------
# Treatments
# ---------------------------------------------------------------------------------------------


def trim_threshold_dbfs(raw: np.ndarray) -> float:
    """E1.5: one-shot trim threshold = min(-50 dBFS, raw sample peak - 30 dB)."""
    return min(SILENCE_DBFS, db(peak_abs(raw)) - TRIM_BELOW_PEAK_DB)


def trim_oneshot(raw: np.ndarray, pre_s: float = 0.0) -> tuple[np.ndarray, dict]:
    """E1.5 decode trim of a one-shot (both ends); keeps up to pre_s before the first loud sample."""
    thr = trim_threshold_dbfs(raw)
    x, first = trim_silence(raw, thr, pre_s=pre_s)
    a = np.abs(raw)
    loud = np.nonzero(a > undb(thr))[0]
    end_trim = (len(raw) - 1 - int(loud[-1])) / SR if loud.size else 0.0
    return x, {"raw_peak_dbfs": db(peak_abs(raw)), "trim_dbfs": thr, "first": first,
               "end_trimmed_s": end_trim, "raw_duration_s": len(raw) / SR}


def end_level_db(x: np.ndarray) -> float:
    """E4.1: the last envelope frame before the 20 ms fade-out (dB re peak)."""
    win, hop = int(round(ENV_WIN_S * SR)), int(round(ENV_HOP_S * SR))
    env = envelope_db(x)
    k = (len(x) - int(round(END_FADE_S * SR)) - win) // hop
    return float(env[max(0, min(k, len(env) - 1))])


def step4(x: np.ndarray) -> np.ndarray | None:
    """One-shot step 4: highpass 30 Hz, peak-normalise to -3 dBFS."""
    x = highpass(x)
    pk = peak_abs(x)
    if pk == 0:
        return None
    return (x * (undb(ONESHOT_PEAK_DBFS) / pk)).astype(np.float32)


def normalise(x: np.ndarray, peak_dbfs: float) -> np.ndarray | None:
    """Peak-normalise (no filter); None when silent."""
    pk = peak_abs(x)
    if pk == 0:
        return None
    return (np.asarray(x, dtype=np.float64) * (undb(peak_dbfs) / pk)).astype(np.float32)


def as_written(y: np.ndarray) -> np.ndarray:
    """The samples of `y` as a 16-bit WAV file would hold them (written and decoded again)."""
    with tempfile.TemporaryDirectory() as td:
        p = Path(td) / "w.wav"
        encode_wav(y, p)
        return decode(p)


def first_onset_s(x: np.ndarray) -> float | None:
    ons = onset_frames(envelope_db(x))
    return ons[0] * ENV_HOP_S if ons else None


def _cue_rest(seg: np.ndarray, group: str) -> tuple[np.ndarray | None, dict]:
    """F1.1 steps 4 (fade-in) to 6 on a segment of the high-passed signal: 5 ms raised-cosine fade-in,
    Appendix C steps 2 and 3 (onset count / E1.4, tail) with the E1.5 fade-out, peak -3 dBFS, no
    second high-pass."""
    sub: dict = {"notes": []}
    x = rc_fade_in(seg, CUE_FADE_IN_S)
    ons = onset_samples(x)
    sub["raw_onsets"] = len(ons)
    if is_single_hit(group) and len(ons) >= 2:
        x, why = _second_onset_cut(x, group, sub)
        if x is None:
            return None, {**sub, "verdict": "reroll", "reason": why}
        sub["cut_at_second_onset"] = True
    if group in EXPECTED_ONSETS:
        lo, hi = EXPECTED_ONSETS[group]
        na = len(attack_frames(envelope_db(x)))
        sub["raw_attacks"] = na
        if not lo <= na <= hi:
            return None, {**sub, "verdict": "reroll", "reason": f"{na} attacks (E1.4), expected {lo}-{hi}"}
    x, removed = tail_cut(x)
    sub["tail_removed_s"] = removed
    y = normalise(x, ONESHOT_PEAK_DBFS)
    if y is None:
        return None, {**sub, "verdict": "reroll", "reason": "silent after high-pass"}
    return y, sub


def treat_cue_f11(x: np.ndarray, group: str, info: dict, first: int) -> tuple[np.ndarray | None, dict]:
    """F1.1 cue cut on the trimmed raw `x` (steps 2-6), with at most two start corrections."""
    h = highpass(x)  # step 2: on the whole trimmed signal
    ons = onset_frames(envelope_db(h))  # step 3
    k = ons[0] if ons else 0
    s0 = max(0, k * HOP - CUE_PRE_HOPS * HOP)  # step 4
    info["cue_rule"] = "F1.1"
    info["hp_onset_s"] = (first + k * HOP) / SR
    shift, tries, y, sub = 0, [], None, {}
    for t in range(CUE_MAX_CORRECTIONS + 1):
        start = s0 + shift
        y, sub = _cue_rest(h[start:], group)
        if y is None:
            break
        fo = first_onset_s(as_written(y))
        tries.append({"start_s": (first + start) / SR, "first_onset_s": fo})
        if fo is not None and fo <= CUE_MAX_FIRST_ONSET_S + 1e-9:
            break
        step = int(np.floor((fo - CUE_PRE_S) / ENV_HOP_S + 1e-9)) * HOP if fo is not None else 0
        if t == CUE_MAX_CORRECTIONS or step <= 0:
            break
        shift += step
    info["cue_tries"] = tries
    info["lead_removed_s"] = (first + s0 + shift) / SR
    info["notes"] += sub.pop("notes", [])
    info.update({k_: v for k_, v in sub.items() if k_ not in ("verdict", "reason")})
    if y is None:
        return None, {**info, "verdict": "reroll", "reason": sub.get("reason", "")}
    if is_single_hit(group):
        n = len(onset_samples(y))
        if n != 1:
            return None, {**info, "verdict": "reroll", "reason": f"single-hit clip has {n} onsets after treatment"}
    info["end_db_before_fade"] = end_level_db(y)
    return y, {**info, "verdict": "ok", "reason": ""}


def treat_oneshot(raw: np.ndarray, group: str, cue_cut: str = "F1.1") -> tuple[np.ndarray | None, dict]:
    """Appendix C one-shot steps with E1.4-E1.6 and F1.1 (cue clips). Returns (processed float32 mono
    or None, info with verdict/reason/notes). cue_cut "E1.6" reproduces the superseded cue cut (only to
    remake an earlier E1.6 result for the F1.2 comparison)."""
    info: dict = {"notes": []}
    cue = is_cue(group)
    x, tinfo = trim_oneshot(raw, pre_s=0.0 if cue else LEAD_MAX_S)
    first = tinfo.pop("first")
    info.update(tinfo)
    if first < 0:
        return None, {**info, "verdict": "reroll", "reason": f"silent: no sample above {info['trim_dbfs']:.1f} dBFS"}
    if cue and cue_cut == "F1.1":
        return treat_cue_f11(x, group, info, first)
    if cue:  # E1.6 (superseded by F1.1): start 10 ms before the first onset with a 5 ms raised-cosine fade-in
        info["cue_rule"] = "E1.6"
        ons = onset_samples(x)
        start = max(0, (ons[0] if ons else 0) - int(round(CUE_PRE_S * SR)))
        info["lead_removed_s"] = (first + start) / SR
        x = rc_fade_in(x[start:], CUE_FADE_IN_S)
    else:  # step 1 with the E1.5 threshold; the at most 2 ms of lead are faded in
        lead = min(first, int(round(LEAD_MAX_S * SR)))
        info["lead_ms"] = lead / SR * 1000
        x = rc_fade_in(x, samples=lead)
    info["cue"] = cue
    ons = onset_samples(x)
    info["raw_onsets"] = len(ons)
    if is_single_hit(group) and len(ons) >= 2:
        cut = ons[1] - int(round(SECOND_ONSET_PRE_S * SR))
        info["notes"].append(f"second onset at {ons[1] / SR:.3f}s: cut at {max(cut, 0) / SR:.3f}s")
        if cut / SR < MIN_AFTER_CUT_S:
            return None, {**info, "verdict": "reroll",
                          "reason": f"second onset at {ons[1] / SR:.3f}s leaves {max(cut, 0) / SR:.3f}s "
                                    f"(< {MIN_AFTER_CUT_S}s)"}
        x = fade_out(x[:cut], SECOND_ONSET_FADE_S)
        info["cut_at_second_onset"] = True
        ons = onset_samples(x)
    if group in EXPECTED_ONSETS:  # E1.4 replaces the onset count for these groups (ranges unchanged)
        lo, hi = EXPECTED_ONSETS[group]
        na = len(attack_frames(envelope_db(x)))
        info["raw_attacks"] = na
        if not lo <= na <= hi:
            return None, {**info, "verdict": "reroll",
                          "reason": f"{na} attacks (E1.4), expected {lo}-{hi}"}
    x, removed = tail_cut(x)
    info["tail_removed_s"] = removed
    info["raw_ends_there"] = bool(not info.get("cut_at_second_onset")
                                  and info["end_trimmed_s"] + removed <= 0.010)
    x = step4(x)
    if x is None:
        return None, {**info, "verdict": "reroll", "reason": "silent after high-pass"}
    if is_single_hit(group):
        n = len(onset_samples(x))
        if n != 1:
            return None, {**info, "verdict": "reroll", "reason": f"single-hit clip has {n} onsets after treatment"}
    info["end_db_before_fade"] = end_level_db(x)
    return x, {**info, "verdict": "ok", "reason": ""}


def treat_loop(raw: np.ndarray) -> tuple[np.ndarray | None, dict]:
    info: dict = {"notes": []}
    x, first = trim_silence(raw, SILENCE_DBFS)
    if first < 0:
        return None, {**info, "verdict": "reroll", "reason": "silent: no sample above -50 dBFS"}
    info["raw_duration_s"] = len(raw) / SR
    info["trimmed_s"] = (len(raw) - len(x)) / SR
    seam = None
    for xf in LOOP_XFADE_S:
        if len(x) <= 2 * int(round(xf * SR)) + int(SEAM_RMS_WIN_S * SR):
            return None, {**info, "verdict": "reroll", "reason": f"too short for a {xf * 1000:.0f} ms crossfade"}
        y = equal_power_crossfade(x, xf)
        seam = seam_check(y)
        info.setdefault("seam_tries", []).append({"crossfade_ms": xf * 1000, **seam})
        if seam["ok"]:
            info["crossfade_ms"] = xf * 1000
            break
    if not seam["ok"]:
        tried = "/".join(f"{v * 1000:.0f}" for v in LOOP_XFADE_S)
        return None, {**info, "verdict": "reroll", "reason": f"seam ({tried} ms): {seam['reason']}"}
    rms = float(np.sqrt(np.mean(np.square(y, dtype=np.float64))))
    pk = peak_abs(y)
    g = min(undb(LOOP_RMS_DBFS) / rms, undb(LOOP_PEAK_MAX_DBFS) * 0.999 / pk)
    if g < undb(LOOP_RMS_DBFS) / rms:
        info["notes"].append(f"peak limit (-6 dBFS) kept RMS at {db(rms * g):.2f} dBFS, below -20 dBFS (E5.3)")
    info["loop_rms_dbfs"] = db(rms * g)
    return (y * g).astype(np.float32), {**info, "verdict": "ok", "reason": ""}


# ---------------------------------------------------------------------------------------------
# Appendix E treatments (T1-T8) and acceptance
# ---------------------------------------------------------------------------------------------

T1_ENTRIES = lambda shelf_db: [(0, 0), (7000, 0), (9000, shelf_db), (22050, shelf_db)]  # noqa: E731
T7_ENTRIES = lambda g: [(0, 0), (3500, 0), (7000, -g), (10000, -2 * g), (22050, -2 * g)]  # noqa: E731


def _second_onset_cut(x: np.ndarray, group: str, info: dict) -> tuple[np.ndarray | None, str]:
    """Step 2 for a single-hit clip: cut 10 ms before a second onset (re-roll if < 0.15 s is left)."""
    ons = onset_samples(x)
    if is_single_hit(group) and len(ons) >= 2:
        cut = ons[1] - int(round(SECOND_ONSET_PRE_S * SR))
        info["notes"].append(f"second onset at {ons[1] / SR:.3f}s: cut at {max(cut, 0) / SR:.3f}s")
        if cut / SR < MIN_AFTER_CUT_S:
            return None, f"second onset at {ons[1] / SR:.3f}s leaves {max(cut, 0) / SR:.3f}s (< {MIN_AFTER_CUT_S}s)"
        x = fade_out(x[:cut], SECOND_ONSET_FADE_S)
    return x, ""


def treat_t2(raw: np.ndarray) -> tuple[np.ndarray | None, dict]:
    """T2 rattle cut: on the trimmed raw (E1.5), start 10 ms before the first attack (E1.4) with a 5 ms
    fade-in, end 0.42 s after the start of the last attack with an 80 ms raised-cosine fade-out; step 4."""
    x, info = trim_oneshot(raw)
    info["notes"] = []
    if info.pop("first") < 0:
        return None, {**info, "verdict": "reroll", "reason": "silent"}
    at = attack_frames(envelope_db(x))
    info["raw_attack_times_s"] = [k * ENV_HOP_S for k in at]
    if not at:
        return None, {**info, "verdict": "reroll", "reason": "no attack (E1.4)"}
    hop = int(round(ENV_HOP_S * SR))
    start = max(0, at[0] * hop - int(round(CUE_PRE_S * SR)))
    end = min(len(x), at[-1] * hop + int(round(0.42 * SR)))
    y = rc_fade_out(rc_fade_in(x[start:end], CUE_FADE_IN_S), 0.080)
    y = step4(y)
    if y is None:
        return None, {**info, "verdict": "reroll", "reason": "silent after high-pass"}
    return y, {**info, "verdict": "ok", "reason": ""}


def _t3_part(raw: np.ndarray) -> np.ndarray:
    x, _ = trim_oneshot(raw, pre_s=0.002)
    x = rc_fade_out(x[: int(round(0.90 * SR))], 0.150).astype(np.float64)
    pk = peak_abs(x)
    return x / pk if pk else x


def treat_t3(raw_a: np.ndarray, raw_b: np.ndarray) -> tuple[np.ndarray | None, dict]:
    """T3 pipe assembly: A, B trimmed (E1.5) from 2 ms before the first loud sample, cut at 0.90 s with a
    150 ms raised-cosine fade-out, peak 0 dBFS; C = A at 0.96 speed;
    y = A(t) + 0.708 B(t - 0.360) + 0.501 C(t - 0.680); then steps 3 and 4."""
    info: dict = {"notes": [], "raw_peak_dbfs": db(peak_abs(raw_a)),
                  "raw_peak_b_dbfs": db(peak_abs(raw_b))}
    a, b = _t3_part(raw_a), _t3_part(raw_b)
    c = change_speed(a.astype(np.float32), 0.96).astype(np.float64)
    parts = [(a, 0.0, 1.0), (b, 0.360, 0.708), (c, 0.680, 0.501)]
    n = max(int(round(t * SR)) + len(p) for p, t, _ in parts)
    y = np.zeros(n)
    for p, t, g in parts:
        i = int(round(t * SR))
        y[i:i + len(p)] += g * p
    y, removed = tail_cut(y.astype(np.float32))
    info["tail_removed_s"] = removed
    y = step4(y)
    if y is None:
        return None, {**info, "verdict": "reroll", "reason": "silent"}
    return y, {**info, "verdict": "ok", "reason": ""}


def treat_t4(raw: np.ndarray) -> tuple[np.ndarray | None, dict]:
    """T4 stutter cut: start 2 ms before the first onset, 70 ms long, raised-cosine fade-out over the
    last 40 ms; step 4."""
    x, info = trim_oneshot(raw)
    info["notes"] = []
    if info.pop("first") < 0:
        return None, {**info, "verdict": "reroll", "reason": "silent"}
    ons = onset_samples(x)
    start = max(0, (ons[0] if ons else 0) - int(round(0.002 * SR)))
    y = rc_fade_out(x[start:start + int(round(0.070 * SR))], 0.040)
    y = step4(y)
    if y is None:
        return None, {**info, "verdict": "reroll", "reason": "silent after high-pass"}
    return y, {**info, "verdict": "ok", "reason": ""}


def treat_t5(raw: np.ndarray) -> tuple[np.ndarray | None, dict]:
    """T5 tick cut: start 3 ms before the sample peak with a 2 ms fade-in, 90 ms long, raised-cosine
    fade-out over the last 60 ms; step 4."""
    info: dict = {"notes": [], "raw_peak_dbfs": db(peak_abs(raw))}
    m = mono(raw)
    if peak_abs(m) == 0:
        return None, {**info, "verdict": "reroll", "reason": "silent"}
    i = int(np.argmax(np.abs(m)))
    start = max(0, i - int(round(0.003 * SR)))
    info["raw_peak_at_s"] = i / SR
    y = rc_fade_out(rc_fade_in(m[start:start + int(round(0.090 * SR))], 0.002), 0.060)
    y = step4(y)
    if y is None:
        return None, {**info, "verdict": "reroll", "reason": "silent after high-pass"}
    return y, {**info, "verdict": "ok", "reason": ""}


def step_weight(x: np.ndarray, players: list[np.ndarray], debris: bool = False) -> dict:
    """E1.1 for one stalker step against the delivered player steps of its surface."""
    ct, fp = thump_centroid_hz(x), floor_survival_db(x)
    med_ct = float(np.median([thump_centroid_hz(p) for p in players])) if players else float("nan")
    lim = FLOOR_MIN_DB
    if debris and players:
        lim = float(np.median([floor_survival_db(p) for p in players])) + DEBRIS_FP_OVER_DB
    reasons = []
    if not players:
        reasons.append("no delivered player steps to compare")
    elif not ct < med_ct:
        reasons.append(f"thump centroid {ct:.0f} Hz >= player median {med_ct:.0f} Hz")
    if not fp >= lim:
        reasons.append(f"floor survival {fp:.1f} dB < {lim:.1f} dB")
    return {"thump_centroid_hz": ct, "player_median_thump_hz": med_ct, "floor_survival_db": fp,
            "floor_limit_db": lim, "ok": not reasons, "reasons": reasons}


def treat_t6(body: np.ndarray, tops: list[tuple[int, np.ndarray]], group: str,
             players: list[np.ndarray]) -> tuple[np.ndarray | None, dict]:
    """T6 step layering: body = a delivered stalker step through 1/(1+(f/300)^4); top = the failed attempt
    with the highest FP through (f/300)^4/(1+(f/300)^4); both peak 0 dBFS, first onsets aligned;
    y = body + g top, g the largest of -3/-6/-9/-12 dB for which E1.1 passes; then steps 2-4."""
    info: dict = {"notes": []}
    debris = group.endswith("_debris")
    fps = [(n, floor_survival_db(t)) for n, t in tops]
    info["top_candidates_fp_db"] = {str(n): v for n, v in fps}
    n_top = max(fps, key=lambda v: v[1])[0]
    top = dict(tops)[n_top]
    info["top_attempt"] = n_top
    b = fft_filter(body, "lp", T6_SPLIT_HZ)
    t = fft_filter(top, "hp", T6_SPLIT_HZ)
    b, t = b / max(peak_abs(b), 1e-12), t / max(peak_abs(t), 1e-12)
    ob, ot = fine_onset(b), fine_onset(t)
    if ot > ob:
        t = t[ot - ob:]
    else:
        t = np.concatenate([np.zeros(ob - ot), t])
    info["onset_offset_ms"] = abs(fine_onset(t) - ob) / SR * 1000
    n = max(len(b), len(t))
    b, t = np.pad(b, (0, n - len(b))), np.pad(t, (0, n - len(t)))
    tries = []
    for g in T6_GAINS_DB:
        y = (b + undb(g) * t).astype(np.float32)
        y, why = _second_onset_cut(y, group, info)
        if y is None:
            tries.append({"gain_db": g, "ok": False, "reasons": [why]})
            continue
        y, _ = tail_cut(y)
        y = step4(y)
        if y is None:
            continue
        w = step_weight(y, players, debris)
        w["onsets"] = len(onset_samples(y))
        w["gain_db"] = g
        tries.append(w)
        if w["ok"] and w["onsets"] == 1:
            info["t6_tries"] = tries
            info["top_gain_db"] = g
            return y, {**info, "verdict": "ok", "reason": ""}
    info["t6_tries"] = tries
    return None, {**info, "verdict": "reroll", "reason": "T6: no top gain of -3/-6/-9/-12 dB passes E1.1"}


def treat_t7(raws: list[tuple[int, np.ndarray]], group: str,
             other_voice_centroids: list[float]) -> tuple[np.ndarray | None, dict]:
    """T7 voice tilt on the attempt with the lowest centroid (after the normal steps): firequalizer
    entry(0,0);entry(3500,0);entry(7000,-G);entry(10000,-2G);entry(22050,-2G), G the smallest of
    3/6/9/12 dB for which the voice rule gives a ratio of 1.30 or less."""
    info: dict = {"notes": []}
    cands = []
    for n, raw in raws:
        y, _ = treat_oneshot(raw, group)
        if y is not None:
            cands.append((centroid_hz(y), n, raw))
    if not cands:
        return None, {**info, "verdict": "reroll", "reason": "T7: no source attempt survives the normal steps"}
    info["source_centroids_hz"] = {str(n): c for c, n, _ in cands}
    _, n_src, raw = min(cands, key=lambda v: v[0])
    info["source_attempt"] = n_src
    info["raw_peak_dbfs"] = db(peak_abs(raw))
    tries = []
    for g in T7_GAINS_DB:
        y, inf = treat_oneshot(firequalizer(raw, T7_ENTRIES(g)), group)
        if y is None:
            tries.append({"G_db": g, "reason": inf["reason"]})
            continue
        c = centroid_hz(y)
        med = float(np.median(other_voice_centroids + [c]))
        ratio = c / med if med else 0.0
        tries.append({"G_db": g, "centroid_hz": c, "ratio": ratio})
        if ratio <= T7_MAX_RATIO:
            info["t7_tries"], info["tilt_G_db"] = tries, g
            return y, {**info, **{k: v for k, v in inf.items() if k not in ("notes", "verdict", "reason")},
                       "verdict": "ok", "reason": ""}
    info["t7_tries"] = tries
    return None, {**info, "verdict": "reroll", "reason": "T7: no G of 3/6/9/12 dB gives a voice ratio <= 1.30"}


def t8_ring_fade(x: np.ndarray) -> np.ndarray:
    """T8: 0 dB up to 0.30 s, then linear in dB to -40 dB at the end of the file."""
    t = np.arange(len(x)) / SR
    end = max(len(x) / SR, 0.3001)
    g_db = np.where(t <= 0.30, 0.0, -40.0 * (t - 0.30) / (end - 0.30))
    return (x * 10.0 ** (g_db / 20.0)).astype(np.float32)


def ring_drop_db(x: np.ndarray, seconds: float = 0.3) -> float:
    """RMS of the first `seconds` minus RMS of the last `seconds` (dB)."""
    m = mono(x).astype(np.float64)
    n = int(round(seconds * SR))
    return db(np.sqrt(np.mean(m[:n] ** 2))) - db(np.sqrt(np.mean(m[-n:] ** 2)))


def rms_swing_db(x: np.ndarray, win_s: float = 0.25) -> float:
    """Max minus min of the RMS in consecutive `win_s` windows (dB)."""
    m = mono(x).astype(np.float64)
    n = int(round(win_s * SR))
    k = len(m) // n
    if k < 2:
        return 0.0
    r = np.sqrt(np.mean(m[: k * n].reshape(k, n) ** 2, axis=1))
    return db(r.max()) - db(max(r.min(), 1e-12))


# ---------------------------------------------------------------------------------------------
# Appendix F treatments (T2b, T9-T12) and the ring acceptance (R4, R5)
# ---------------------------------------------------------------------------------------------


def _hp_trimmed(raw: np.ndarray) -> tuple[np.ndarray | None, dict]:
    """Decode result -> mono, trimmed (E1.5), high-passed at 30 Hz (the F1.1 order)."""
    x, info = trim_oneshot(mono(raw))
    info["notes"] = []
    if info.pop("first") < 0:
        return None, info
    return highpass(x), info


def _t9_part(raw: np.ndarray) -> tuple[np.ndarray | None, dict]:
    """T9 part: trimmed, high-passed, started four hops before the frame of its first attack (E1.4 on
    that signal), 0.300 s long with a 5 ms fade-in and an 80 ms fade-out (raised cosine), peak 0 dBFS."""
    h, info = _hp_trimmed(raw)
    if h is None:
        return None, info
    at = attack_frames(envelope_db(h))
    info["attack_times_s"] = [k * ENV_HOP_S for k in at][:12]
    if not at:
        return None, info
    start = max(0, at[0] * HOP - CUE_PRE_HOPS * HOP)
    n = int(round(T9_PART_S * SR))
    seg = h[start:start + n]
    if len(seg) < n:
        seg = np.concatenate([seg, np.zeros(n - len(seg), np.float32)])
    seg = rc_fade_out(rc_fade_in(seg, CUE_FADE_IN_S), 0.080)
    info["start_s"] = start / SR
    return normalise(seg, 0.0), info


def treat_t9(raw_a: np.ndarray, raw_b: np.ndarray) -> tuple[np.ndarray | None, dict]:
    """T9 rattle assembly: y = A(t) + 0.708 B(t-0.070) + 0.708 A2(t-0.300) + 0.501 B2(t-0.365),
    A2 = A at 1.05 speed, B2 = B at 0.95 speed; then step 3 and peak -3 dBFS (no second high-pass)."""
    info: dict = {"notes": [], "raw_peak_dbfs": db(peak_abs(raw_a)), "raw_peak_b_dbfs": db(peak_abs(raw_b))}
    a, ia = _t9_part(raw_a)
    b, ib = _t9_part(raw_b)
    info["part_a"], info["part_b"] = ia, ib
    if a is None or b is None:
        return None, {**info, "verdict": "reroll", "reason": "T9: a part has no attack (E1.4)"}
    parts = [a, b]
    layers = []
    for src, t, g, speed in T9_MIX:
        p = parts[src].astype(np.float32)
        if speed != 1.0:
            p = change_speed(p, speed)
        layers.append((p.astype(np.float64), int(round(t * SR)), g))
    n = max(i + len(p) for p, i, _ in layers)
    y = np.zeros(n)
    for p, i, g in layers:
        y[i:i + len(p)] += g * p
    y, removed = tail_cut(y.astype(np.float32))
    info["tail_removed_s"] = removed
    y = normalise(y, ONESHOT_PEAK_DBFS)
    if y is None:
        return None, {**info, "verdict": "reroll", "reason": "silent"}
    return y, {**info, "verdict": "ok", "reason": ""}


def treat_t2b(raw: np.ndarray) -> tuple[np.ndarray | None, dict]:
    """T2b rattle cut, at most three attacks, on the trimmed high-passed raw: keep the attacks that start
    within 0.58 s of the first (at most three); start four hops before the first with a 5 ms fade-in; end
    0.42 s after the last kept attack, or 10 ms before the next attack not kept, or at the end of the raw
    (whichever comes first), with an 80 ms raised-cosine fade-out; peak -3 dBFS."""
    h, info = _hp_trimmed(raw)
    info["raw_peak_dbfs"] = db(peak_abs(raw))
    if h is None:
        return None, {**info, "verdict": "reroll", "reason": "silent"}
    at = attack_frames(envelope_db(h))
    info["raw_attack_times_s"] = [k * ENV_HOP_S for k in at][:12]
    if not at:
        return None, {**info, "verdict": "reroll", "reason": "no attack (E1.4)"}
    kept = [k for k in at if (k - at[0]) * ENV_HOP_S <= T2B_WITHIN_S + 1e-9][:T2B_MAX_KEPT]
    info["kept_attacks"] = len(kept)
    start = max(0, at[0] * HOP - CUE_PRE_HOPS * HOP)
    end = min(len(h), kept[-1] * HOP + int(round(T2B_TAIL_S * SR)))
    if len(at) > len(kept):
        end = min(end, at[len(kept)] * HOP - int(round(T2B_GAP_S * SR)))
    y = rc_fade_out(rc_fade_in(h[start:end], CUE_FADE_IN_S), 0.080)
    y = normalise(y, ONESHOT_PEAK_DBFS)
    if y is None:
        return None, {**info, "verdict": "reroll", "reason": "silent after high-pass"}
    return y, {**info, "verdict": "ok", "reason": ""}


def treat_t10(raw: np.ndarray) -> tuple[np.ndarray | None, dict]:
    """T10 ring reverse: trim (E1.5), reverse, high-pass 30 Hz; k = first envelope frame at -18 dB or more;
    start four hops before k with a 30 ms raised-cosine fade-in; step 3 with a 150 ms fade-out; peak
    -3 dBFS. No T8."""
    x, info = trim_oneshot(mono(raw))
    info["notes"] = []
    if info.pop("first") < 0:
        return None, {**info, "verdict": "reroll", "reason": "silent"}
    h = highpass(np.ascontiguousarray(x[::-1]))
    env = envelope_db(h)
    idx = np.nonzero(env >= ATTACK_MIN_DB)[0]
    k = int(idx[0]) if idx.size else 0
    start = max(0, k * HOP - CUE_PRE_HOPS * HOP)
    info["k_s"], info["start_s"] = k * ENV_HOP_S, start / SR
    y = rc_fade_in(h[start:], RING_FADE_IN_S)
    y, removed = tail_cut(y, RING_FADE_OUT_S)
    info["tail_removed_s"] = removed
    y = normalise(y, ONESHOT_PEAK_DBFS)
    if y is None:
        return None, {**info, "verdict": "reroll", "reason": "silent after high-pass"}
    return y, {**info, "verdict": "ok", "reason": ""}


def treat_t11(raw: np.ndarray) -> tuple[np.ndarray | None, dict]:
    """T11 struck ring cut: trim, high-pass; start 40 ms after the first sample of the first onset frame
    with a 30 ms raised-cosine fade-in; cut at 2.60 s if longer; step 3 with a 150 ms fade-out; -3 dBFS."""
    h, info = _hp_trimmed(raw)
    info["raw_peak_dbfs"] = db(peak_abs(raw))
    if h is None:
        return None, {**info, "verdict": "reroll", "reason": "silent"}
    ons = onset_frames(envelope_db(h))
    k = ons[0] if ons else 0
    start = k * HOP + int(round(T11_SKIP_S * SR))
    info["start_s"] = start / SR
    y = rc_fade_in(h[start:], RING_FADE_IN_S)
    if len(y) > int(round(T11_MAX_S * SR)):
        y = y[: int(round(T11_MAX_S * SR))]
    y, removed = tail_cut(y, RING_FADE_OUT_S)
    info["tail_removed_s"] = removed
    y = normalise(y, ONESHOT_PEAK_DBFS)
    if y is None:
        return None, {**info, "verdict": "reroll", "reason": "silent after high-pass"}
    return y, {**info, "verdict": "ok", "reason": ""}


def treat_t12() -> tuple[np.ndarray, dict]:
    """T12 synthesised ring: 2.500 s of sin(6180) + 0.25 sin(6040) + 0.25 sin(6330), gain 0 dB to 0.40 s
    then linear in dB to -40 dB at 2.50 s, 30 ms fade-in, 150 ms fade-out, peak -3 dBFS."""
    t = np.arange(int(round(T12_LEN_S * SR))) / SR
    s = sum(a * np.sin(2 * np.pi * f * t) for f, a in T12_PARTIALS)
    g_db = np.where(t <= T12_HOLD_S, 0.0, T12_END_DB * (t - T12_HOLD_S) / (T12_LEN_S - T12_HOLD_S))
    y = rc_fade_out(rc_fade_in((s * 10.0 ** (g_db / 20.0)).astype(np.float32), RING_FADE_IN_S), RING_FADE_OUT_S)
    return normalise(y, ONESHOT_PEAK_DBFS), {"notes": ["synthesised (T12) - tell the owner"], "synthesised": True,
                                             "verdict": "ok", "reason": ""}


def block_rms_db(x: np.ndarray, block_s: float = 0.25) -> list[float]:
    """R4: RMS in dB of consecutive `block_s` blocks from the start; an incomplete last block is ignored."""
    m = mono(x).astype(np.float64)
    n = int(round(block_s * SR))
    k = len(m) // n
    if k == 0:
        return []
    r = np.sqrt(np.mean(m[: k * n].reshape(k, n) ** 2, axis=1))
    return [db(v) for v in r]


def avg_mag_spectrum(x: np.ndarray, nfft: int = 8192) -> tuple[np.ndarray, np.ndarray]:
    """The averaged magnitude spectrum of E1.3 (8192-point Hann frames, 50 % overlap)."""
    m = mono(x).astype(np.float64)
    if m.size < nfft:
        m = np.pad(m, (0, nfft - m.size))
    hop = nfft // 2
    w = np.hanning(nfft)
    frames = 1 + (m.size - nfft) // hop
    acc = np.zeros(nfft // 2 + 1)
    for i in range(frames):
        acc += np.abs(np.fft.rfft(m[i * hop:i * hop + nfft] * w))
    return np.fft.rfftfreq(nfft, 1.0 / SR), acc / frames


def whine_measure(x: np.ndarray, band: tuple[float, float] = (1500.0, 16000.0), ratio: float = 1.19) -> dict:
    """R5: f_p = largest bin of the averaged magnitude spectrum in `band`;
    share = 10 log10(E(f_p/1.19 - f_p*1.19) / E(100-16000)), E summed over |mag|^2 of that spectrum."""
    f, mag = avg_mag_spectrum(x)
    p = mag ** 2
    sel = np.nonzero((f >= band[0]) & (f <= band[1]))[0]
    fp = float(f[sel[np.argmax(mag[sel])]])
    num = float(p[(f >= fp / ratio) & (f <= fp * ratio)].sum())
    den = float(p[(f >= 100.0) & (f <= 16000.0)].sum())
    return {"f_p_hz": fp, "share_db": float(10.0 * np.log10(max(num, 1e-30) / max(den, 1e-30)))}


def f12_exception(cand_onset_s: float | None, game_onset_s: float | None) -> bool:
    """F1.2: a cue candidate that misses 0.015 s replaces a game file whose first onset is later than
    0.015 s only when it is at least 0.010 s earlier than the game file."""
    if cand_onset_s is None or game_onset_s is None:
        return False
    return game_onset_s > CUE_MAX_FIRST_ONSET_S + 1e-9 and cand_onset_s <= game_onset_s - F12_MIN_GAIN_S + 1e-9


def evaluate_accept(acc: dict, x: np.ndarray, meas: dict, info: dict) -> dict:
    """Appendix E acceptance options measured on the delivered (decoded) file. Returns
    {name: {"value": ..., "ok": bool}}."""
    res: dict = {}
    env = envelope_db(x)

    def put(name, value, ok_):
        res[name] = {"value": value, "ok": bool(ok_)}

    if "onsets" in acc:
        put("onsets", meas["onsets"], meas["onsets"] == acc["onsets"])
    if "attacks" in acc:
        lo, hi = acc["attacks"]
        put("attacks", meas["attacks"], lo <= meas["attacks"] <= hi)
    if "attack_times" in acc:
        want, tol = acc["attack_times"]["times"], acc["attack_times"]["tol"]
        got = meas["attack_times_s"]
        put("attack_times", got, len(got) == len(want) and all(abs(g - w) <= tol + 1e-9 for g, w in zip(got, want)))
    if "first_attack_max_s" in acc:
        v = meas["attack_times_s"][0] if meas["attack_times_s"] else None
        put("first_attack_max_s", v, v is not None and v <= acc["first_attack_max_s"] + 1e-9)
    if "loudest_attack_max_s" in acc:
        v = meas["loudest_attack_s"]
        put("loudest_attack_max_s", v, v is not None and v <= acc["loudest_attack_max_s"] + 1e-9)
    if "duration_s" in acc:
        lo, hi = acc["duration_s"]
        put("duration_s", meas["duration_s"], lo - 1e-9 <= meas["duration_s"] <= hi + 1e-9)
    if "first_onset_max_s" in acc:
        v = meas["onset_times_s"][0] if meas["onset_times_s"] else None
        put("first_onset_max_s", v, v is not None and v <= acc["first_onset_max_s"] + 1e-9)
    if "env_max_within_s" in acc:
        put("env_max_within_s", meas["env_max_s"], meas["env_max_s"] <= acc["env_max_within_s"] + 1e-9)
    if "raw_peak_min_dbfs" in acc:
        v = info.get("raw_peak_dbfs")
        put("raw_peak_min_dbfs", v, v is not None and v >= acc["raw_peak_min_dbfs"])
    if "air_ratio_db" in acc:
        lo, hi = acc["air_ratio_db"]
        v = air_ratio_db(x)
        put("air_ratio_db", v, lo <= v <= hi)
    if "body_share_min_db" in acc:
        v = body_share_db(x)
        put("body_share_min_db", v, v >= acc["body_share_min_db"])
    if "env_after_max" in acc:
        k = int(np.argmax(env)) + int(round(acc["env_after_max"]["after_s"] / ENV_HOP_S))
        v = float(env[k]) if k < len(env) else -200.0
        put("env_after_max", v, v <= acc["env_after_max"]["max_db"])
    if "dynamic_min_db" in acc:
        put("dynamic_min_db", meas["env_max_minus_median_db"], meas["env_max_minus_median_db"] >= acc["dynamic_min_db"])
    if "no_frame_below" in acc:
        nf = acc["no_frame_below"]
        t = np.arange(len(env)) * ENV_HOP_S
        sel = env[(t >= nf["from"]) & (t <= nf["to"])]
        v = float(sel.min()) if sel.size else -200.0
        put("no_frame_below", v, sel.size > 0 and v >= nf["db"])
    if "ring_fade" in acc:
        v = ring_drop_db(x, acc["ring_fade"]["window_s"])
        put("ring_fade", v, v >= acc["ring_fade"]["min_db"])
    if acc.get("tail_m30"):
        v = end_level_db(x)
        put("tail_m30", v, v <= -30.0 or bool(info.get("raw_ends_there")))
    if "rms_swing_min_db" in acc:
        v = rms_swing_db(x, acc.get("rms_swing_win_s", 0.25))
        put("rms_swing_min_db", v, v >= acc["rms_swing_min_db"])
    # --- Appendix F ---
    if acc.get("first_attack_loudest"):  # T9: the first attack is the loudest
        at = meas["attack_times_s"]
        put("first_attack_loudest", meas["loudest_attack_s"],
            bool(at) and meas["loudest_attack_s"] is not None and abs(meas["loudest_attack_s"] - at[0]) < 1e-9)
    if "env_window_drop" in acc:  # T9: envelope max of `win` is min_db..max_db under the envelope max of `ref`
        o = acc["env_window_drop"]
        t = np.arange(len(env)) * ENV_HOP_S
        ref = env[(t >= o["ref"][0] - 1e-9) & (t <= o["ref"][1] + 1e-9)]
        win = env[(t >= o["win"][0] - 1e-9) & (t <= o["win"][1] + 1e-9)]
        v = float(ref.max() - win.max()) if ref.size and win.size else None
        put("env_window_drop", v, v is not None and o["min_db"] - 1e-9 <= v <= o["max_db"] + 1e-9)
    if "split_xcorr_max" in acc:  # T9: samples before at_s against the samples from at_s on
        i = int(round(acc["split_xcorr_max"]["at_s"] * SR))
        v = max_xcorr(x[:i], x[i:]) if 0 < i < len(x) else None
        put("split_xcorr_max", v, v is not None and v < acc["split_xcorr_max"]["max"])
    if "block_rise_max" in acc:  # R4: r[i] <= r[i-1] + max_db for every i >= from_i
        o = acc["block_rise_max"]
        r = block_rms_db(x, o.get("block_s", 0.25))
        rises = [r[i] - r[i - 1] for i in range(max(1, o.get("from_i", 3)), len(r))]
        v = max(rises) if rises else None
        put("block_rise_max", v, v is None or v <= o["max_db"] + 1e-9)
    if "whine" in acc:  # R5
        o = acc["whine"]
        w = whine_measure(x, tuple(o.get("band", (1500.0, 16000.0))), o.get("ratio", 1.19))
        put("whine", w, w["f_p_hz"] >= o["fp_min_hz"] and w["share_db"] >= o["min_db"] - 1e-9)
    return res


# ---------------------------------------------------------------------------------------------
# Manifest and ledger
# ---------------------------------------------------------------------------------------------


def load_manifest(path: Path) -> dict[str, dict]:
    clips = json.loads(Path(path).read_text())["clips"]
    return {c["id"]: c for c in clips}


def res_to_path(res: str, out_root: Path) -> Path:
    if not res.startswith("res://"):
        raise ValueError(f"not a res:// path: {res}")
    return out_root / res[len("res://"):]


class Ledger:
    """One JSON file per batch. Only ever added to / updated; written atomically (temp + rename);
    a lock file serialises concurrent runs."""

    def __init__(self, path: Path):
        self.path = Path(path).resolve()
        self._lock_fh = None
        self.data: dict = {}
        self._attempt_counts: dict[str, int] = {}

    @contextlib.contextmanager
    def locked(self, create: bool = False):
        # lock file outside the repo, one per ledger path
        lockp = Path(tempfile.gettempdir()) / f"sfx_ledger_{hashlib.sha1(str(self.path).encode()).hexdigest()[:12]}.lock"
        self.path.parent.mkdir(parents=True, exist_ok=True)
        with open(lockp, "a") as fh:
            fcntl.flock(fh, fcntl.LOCK_EX)
            try:
                if self.path.exists():
                    self.data = json.loads(self.path.read_text())
                elif create:
                    self.data = {"format": 1, "batch": None, "created_at": now(), "clips": []}
                else:
                    raise SystemExit(f"no ledger at {self.path} (run init first)")
                self._attempt_counts = {c["id"]: len(c.get("attempts", [])) for c in self.data["clips"]}
                yield self
            finally:
                fcntl.flock(fh, fcntl.LOCK_UN)

    def save(self) -> None:
        for c in self.data["clips"]:  # guard: never lose an attempt
            if len(c.get("attempts", [])) < self._attempt_counts.get(c["id"], 0):
                raise RuntimeError(f"refusing to save: attempts of {c['id']} would shrink")
        self.data["updated_at"] = now()
        fd, tmp = tempfile.mkstemp(prefix=self.path.name + ".", suffix=".tmp", dir=self.path.parent)
        with os.fdopen(fd, "w") as fh:
            json.dump(self.data, fh, indent=1, ensure_ascii=False)
            fh.write("\n")
            fh.flush()
            os.fsync(fh.fileno())
        os.replace(tmp, self.path)
        self._attempt_counts = {c["id"]: len(c.get("attempts", [])) for c in self.data["clips"]}

    # settings stored in the ledger so every later command uses the same ones
    def manifest_path(self) -> Path:
        return Path(self.data.get("manifest") or DEFAULT_MANIFEST)

    def out_root(self) -> Path:
        return Path(self.data.get("out_root") or PROJECT_DIR)

    def raw_dir(self) -> Path:
        return Path(self.data.get("raw_dir") or DEFAULT_RAW_DIR)

    def clip(self, cid: str) -> dict:
        for c in self.data["clips"]:
            if c["id"] == cid:
                return c
        raise SystemExit(f"{cid} is not in ledger {self.path}")

    def has(self, cid: str) -> bool:
        return any(c["id"] == cid for c in self.data["clips"])


def failed_count(clip: dict) -> int:
    return sum(1 for a in clip["attempts"] if a.get("verdict") in ("reroll", "failed"))


def is_source(att: dict) -> bool:
    """An attempt that can be processed: a generation, or a derived attempt (Appendix E, no credits)."""
    return bool(att.get("generation_id") or att.get("derived_from"))


def live_attempt(clip: dict) -> dict | None:
    """The latest processable attempt that is not closed. A pass attempt is closed by `promote` when it
    did not pass, so the attempt whose output is the game file becomes live again (E5.4)."""
    return next((x for x in reversed(clip["attempts"]) if is_source(x) and not x.get("closed")), None)


def in_pass(clip: dict) -> bool:
    return bool(clip.get("reopened")) or any(x.get("pass") for x in clip["attempts"])


def refresh_clip(clip: dict, out_root: Path, man: dict[str, dict]) -> None:
    """Derive clip status/verdict from its attempts. A clip with MAX_FAILED_ATTEMPTS failed
    attempts and no ok latest attempt is left out (and its game file removed so Sfx skips it).
    Appendix E: a clip touched by the pass (reopened, or with an attempt of the pass) is never left out
    automatically, only by hand (`leave-out`), and a game file whose attempt was only flagged by a group
    check is never removed automatically (E5.4)."""
    att = clip["attempts"]
    m = man.get(clip["id"])
    game = res_to_path(m["file"], out_root) if m else None
    if clip.get("left_out_by_hand"):
        clip["status"] = "left_out"
        last = att[-1] if att else {}
    elif in_pass(clip):
        last = live_attempt(clip) or (att[-1] if att else {})
        since = clip["reopened"][-1]["attempts_before"] if clip.get("reopened") else 0
        if not att:
            clip["status"] = "pending"
        elif last.get("verdict") == "ok":
            clip["status"] = "ok"
        elif clip.get("reopened") and len(att) <= since:
            clip["status"] = "pending"
        else:
            clip["status"] = "generated"
    else:
        last = att[-1] if att else {}
        flagged_only = (last.get("process") or {}).get("verdict") == "ok" and game is not None and game.exists()
        if not att:
            clip["status"] = "pending"
        elif last.get("verdict") == "ok":
            clip["status"] = "ok"
        elif failed_count(clip) >= MAX_FAILED_ATTEMPTS and last.get("verdict") in ("reroll", "failed") \
                and not flagged_only:
            clip["status"] = "left_out"
        else:
            clip["status"] = "generated"
    clip["verdict"] = last.get("verdict")
    clip["reason"] = last.get("reason")
    if clip["status"] == "left_out":
        clip.setdefault("left_out_at", now())
        if game is not None and game.exists():
            game.unlink()
            clip.setdefault("notes", []).append(f"{now()} removed {game} (left out)")


def set_verdict(att: dict) -> None:
    proc = att.get("process") or {}
    chk = att.get("check") or {}
    if att.get("generation_failed"):
        att["verdict"], att["reason"] = "failed", att.get("generation_failed")
    elif proc.get("verdict") == "reroll":
        att["verdict"], att["reason"] = "reroll", proc.get("reason")
    elif proc.get("verdict") == "ok" and chk.get("verdict") == "reroll":
        att["verdict"], att["reason"] = "reroll", "check: " + "; ".join(chk.get("reasons", []))
    elif proc.get("verdict") == "ok":
        att["verdict"], att["reason"] = "ok", proc.get("e16_not_met") or ""  # F1.2: the miss stays reported
    else:
        att["verdict"], att["reason"] = None, None
    if att.get("derived_from") and att["verdict"] == "reroll":
        att["verdict"] = "rejected"  # a derived attempt cost nothing; it is not a failed generation


# ---------------------------------------------------------------------------------------------
# Commands
# ---------------------------------------------------------------------------------------------


def cmd_init(a) -> None:
    lg = Ledger(a.ledger)
    with lg.locked(create=True):
        d = lg.data
        for key, val in (("batch", a.batch), ("manifest", a.manifest), ("out_root", a.out_root),
                         ("raw_dir", a.raw_dir)):
            if val is not None:
                val = str(Path(val).resolve()) if key != "batch" else val
                if d.get(key) not in (None, val):
                    raise SystemExit(f"ledger already has {key}={d.get(key)!r}; not changing it")
                d[key] = val
        man = load_manifest(lg.manifest_path())
        ids = list(a.ids)
        for cid, c in man.items():
            if (a.priority and c["priority"] in a.priority) or (a.category and c["category"] in a.category):
                ids.append(cid)
        added = 0
        for cid in ids:
            if cid not in man:
                raise SystemExit(f"{cid} is not in the manifest")
            if not lg.has(cid):
                d["clips"].append({"id": cid, "node_id": None, "flow_id": None, "status": "pending",
                                   "verdict": None, "reason": None, "attempts": []})
                added += 1
        lg.save()
    print(f"{lg.path}: {added} clip(s) added, {len(lg.data['clips'])} in ledger")


def cmd_record(a) -> None:
    lg = Ledger(a.ledger)
    with lg.locked():
        man = load_manifest(lg.manifest_path())
        c = lg.clip(a.id)
        if a.node:
            c["node_id"] = a.node
        if a.flow:
            c["flow_id"] = a.flow
        if a.node and getattr(a, "pass_", None):
            c.setdefault("pass_nodes", {})[a.pass_] = {"node_id": a.node, "flow_id": a.flow or c.get("flow_id"),
                                                       "at": now()}
        if not a.session and not a.generation:  # node only: written as soon as the node exists
            lg.save()
            print(f"{a.id}: node {a.node} recorded (no session yet)")
            return
        att = None
        for x in c["attempts"]:
            if (a.session and x.get("session_id") == a.session) or \
               (a.generation and x.get("generation_id") == a.generation):
                att = x
        if att is None:
            att = {"n": len(c["attempts"]) + 1, "recorded_at": now(), "session_id": a.session,
                   "generation_id": None, "flow_id": a.flow or c.get("flow_id"),
                   "node_id": a.node or c.get("node_id"), "credits": None, "url": None, "raw": None,
                   "verdict": None, "reason": None}
            c["attempts"].append(att)
            print(f"{a.id}: attempt {att['n']} added")
        else:
            print(f"{a.id}: attempt {att['n']} updated")
        for k, v in (("session_id", a.session), ("generation_id", a.generation), ("credits", a.credits),
                     ("flow_id", a.flow), ("node_id", a.node), ("model_id", a.model)):
            if v is not None:
                if att.get(k) not in (None, v) and k in ("generation_id", "session_id"):
                    raise SystemExit(f"attempt {att['n']} already has {k}={att[k]}")
                att[k] = v
        if a.url:
            if att.get("url") != a.url:
                att["url"] = a.url
                att["url_at"] = now()
        if getattr(a, "pass_", None):
            att["pass"] = a.pass_
        plan = make_plan(a)
        if plan:
            att["plan"] = plan
        refresh_clip(c, lg.out_root(), man)
        lg.save()


def make_plan(a) -> dict | None:
    """Treatment / acceptance plan of an Appendix E attempt, from --treatment --params --accept --ruling."""
    if not any(getattr(a, k, None) for k in ("treatment", "params", "accept", "ruling")):
        return None
    tr = getattr(a, "treatment", None) or "none"
    if tr not in TREATMENTS:
        raise SystemExit(f"unknown treatment {tr} (one of {', '.join(TREATMENTS)})")
    return {"treatment": tr, "params": json.loads(a.params) if getattr(a, "params", None) else {},
            "accept": json.loads(a.accept) if getattr(a, "accept", None) else {}, "ruling": a.ruling}


def cmd_derive(a) -> None:
    """Appendix E kind a/b: a new attempt made from earlier attempts (no generation, no credits)."""
    lg = Ledger(a.ledger)
    with lg.locked():
        man = load_manifest(lg.manifest_path())
        c = lg.clip(a.id)
        by_n = {x["n"]: x for x in c["attempts"]}
        srcs = [int(v) for v in a.source or []]
        for n in srcs:
            if n not in by_n or not by_n[n].get("generation_id"):
                raise SystemExit(f"{a.id}: attempt {n} has no generation")
        if not a.ruling:
            raise SystemExit("--ruling is required")
        plan = make_plan(a)
        synth = plan["treatment"] == "T12"
        if synth == bool(srcs):
            raise SystemExit("--from is required (and T12, synthesised, takes none)")
        att = {"n": len(c["attempts"]) + 1, "recorded_at": now(), "pass": a.pass_ or PASS_NAME,
               "session_id": None, "generation_id": None, "credits": 0.0,
               "derived_from": {"attempts": srcs, "generation_ids": [by_n[n]["generation_id"] for n in srcs]},
               "raw": by_n[srcs[0]].get("raw") if srcs else None, "plan": plan, "verdict": None, "reason": None}
        if synth:
            att["derived_from"]["synthesised"] = "T12"
        c["attempts"].append(att)
        refresh_clip(c, lg.out_root(), man)
        lg.save()
        print(f"{a.id}: attempt {att['n']} derived from {srcs} ({plan['treatment']})")


def cmd_reopen(a) -> None:
    """Reopen a left-out clip under a ruling. Every earlier attempt is kept; the reopen is recorded."""
    lg = Ledger(a.ledger)
    with lg.locked():
        man = load_manifest(lg.manifest_path())
        c = lg.clip(a.id)
        if c.get("status") != "left_out":
            raise SystemExit(f"{a.id} is {c.get('status')}, not left_out")
        rec = {"at": now(), "ruling": a.ruling, "attempts_before": len(c["attempts"]),
               "was": {k: c.get(k) for k in ("status", "verdict", "reason", "left_out_by_hand", "left_out_at")}}
        c.setdefault("reopened", []).append(rec)
        c.pop("left_out_by_hand", None)
        c.pop("left_out_at", None)
        refresh_clip(c, lg.out_root(), man)
        lg.save()
        print(f"{a.id}: reopened ({a.ruling}); {len(c['attempts'])} earlier attempt(s) kept; status {c['status']}")


def cmd_failed(a) -> None:
    lg = Ledger(a.ledger)
    with lg.locked():
        man = load_manifest(lg.manifest_path())
        c = lg.clip(a.id)
        att = next((x for x in c["attempts"] if a.session and x.get("session_id") == a.session), None)
        if att is None:
            att = {"n": len(c["attempts"]) + 1, "recorded_at": now(), "session_id": a.session,
                   "generation_id": None, "credits": a.credits, "url": None, "raw": None}
            c["attempts"].append(att)
        att["generation_failed"] = a.reason
        set_verdict(att)
        refresh_clip(c, lg.out_root(), man)
        lg.save()
        print(f"{a.id}: attempt {att['n']} failed; clip {c['status']}")


def _sha256(p: Path) -> str:
    h = hashlib.sha256()
    with open(p, "rb") as fh:
        for chunk in iter(lambda: fh.read(1 << 16), b""):
            h.update(chunk)
    return h.hexdigest()


def cmd_fetch(a) -> int:
    lg = Ledger(a.ledger)
    bad = 0
    with lg.locked():
        raw_dir = lg.raw_dir()
        raw_dir.mkdir(parents=True, exist_ok=True)
        for c in lg.data["clips"]:
            if a.ids and c["id"] not in a.ids:
                continue
            for att in c["attempts"]:
                if not att.get("url") or not att.get("generation_id"):
                    continue
                if att.get("raw") and Path(att["raw"]).exists():
                    continue
                dest = raw_dir / f"{c['id']}__{att['generation_id']}.mp3"
                if dest.exists() and dest.stat().st_size > 0:
                    try:
                        decode(dest)
                        ok_existing = True
                    except RuntimeError:
                        ok_existing = False
                    if ok_existing:
                        att.update(raw=str(dest), raw_bytes=dest.stat().st_size, raw_sha256=_sha256(dest))
                        lg.save()
                        print(f"{c['id']} #{att['n']}: raw already on disk {dest}")
                        continue
                tmp = dest.with_name(dest.name + ".part")
                res = subprocess.run(["curl", "-sS", "-f", "-L", "--retry", "3", "--retry-delay", "2",
                                      "--max-time", "120", "-o", str(tmp), att["url"]],
                                     capture_output=True, check=False)
                if res.returncode != 0:
                    msg = res.stderr.decode(errors="replace").strip()[-300:]
                    att["fetch_error"] = f"{now()} curl {res.returncode}: {msg}"
                    lg.save()
                    print(f"{c['id']} #{att['n']}: DOWNLOAD FAILED ({msg}); url expired? refresh it "
                          f"with creative_get_flow_run_status and `record --session ... --url ...`")
                    bad += 1
                    tmp.unlink(missing_ok=True)
                    continue
                try:
                    pcm = decode(tmp)
                    if pcm.size == 0:
                        raise RuntimeError("decoded to 0 samples")
                except RuntimeError as e:
                    att["fetch_error"] = f"{now()} does not decode: {e}"
                    lg.save()
                    print(f"{c['id']} #{att['n']}: DOES NOT DECODE ({e}); kept as {tmp}")
                    bad += 1
                    continue
                os.replace(tmp, dest)
                att.update(raw=str(dest), raw_bytes=dest.stat().st_size, raw_sha256=_sha256(dest),
                           raw_duration_s=round(pcm.size / SR, 4), fetched_at=now(),
                           raw_format=probe(dest))
                att.pop("fetch_error", None)
                lg.save()
                print(f"{c['id']} #{att['n']}: {dest} ({pcm.size / SR:.2f}s)")
    return 1 if bad else 0


def staging_path(raw_dir: Path, cid: str, n: int, suffix: str) -> Path:
    return raw_dir / "staging" / f"{cid}__a{n}{suffix}"


def _game_audio(man: dict[str, dict], out_root: Path, ids: list[str]) -> list[np.ndarray]:
    out = []
    for cid in ids:
        p = res_to_path(man[cid]["file"], out_root)
        if p.exists():
            out.append(decode(p))
    return out


def _treat_planned(c: dict, att: dict, man_c: dict, man: dict[str, dict], out_root: Path,
                   raw_dir: Path) -> tuple[np.ndarray | None, dict]:
    """Run the attempt's Appendix E plan (treatment) on its source attempt(s)."""
    plan = att.get("plan") or {}
    tr, params = plan.get("treatment") or "none", plan.get("params") or {}
    group = man_c["group"]
    by_n = {x["n"]: x for x in c["attempts"]}
    if tr == "T12":  # synthesised: no source attempt
        return treat_t12()
    srcs = [by_n[n] for n in (att.get("derived_from") or {}).get("attempts", [])] or [att]
    for x in srcs:
        if not x.get("raw") or not Path(x["raw"]).exists():
            raise RuntimeError(f"raw file of attempt {x['n']} is missing (run fetch)")
    if tr == "T2b":
        return treat_t2b(decode(srcs[0]["raw"]))
    if tr == "T9":
        return treat_t9(decode(srcs[0]["raw"]), decode(srcs[1]["raw"]))
    if tr == "T10":
        return treat_t10(decode(srcs[0]["raw"]))
    if tr == "T11":
        return treat_t11(decode(srcs[0]["raw"]))
    if tr in ("none", "T1"):
        raw = decode(srcs[0]["raw"])
        if tr == "T1":
            raw = firequalizer(raw, T1_ENTRIES(float(params.get("shelf_db", -9.0))))
        y, info = treat_oneshot(raw, group, cue_cut=params.get("cue_cut", "F1.1"))
        info["raw_peak_dbfs"] = db(peak_abs(decode(srcs[0]["raw"]))) if tr == "T1" else info.get("raw_peak_dbfs")
        return y, info
    if tr == "T2":
        return treat_t2(decode(srcs[0]["raw"]))
    if tr == "T3":
        return treat_t3(decode(srcs[0]["raw"]), decode(srcs[1]["raw"]))
    if tr == "T4":
        return treat_t4(decode(srcs[0]["raw"]))
    if tr == "T5":
        return treat_t5(decode(srcs[0]["raw"]))
    if tr == "T6":
        body = decode(res_to_path(man[params["body"]]["file"], out_root))
        if params.get("body_speed"):
            body = change_speed(body, float(params["body_speed"]))
        tops = []
        for x in srcs:  # the failed attempts: their processed output if there is one, else the trimmed raw
            o = (x.get("process") or {}).get("output_staged")
            tops.append((x["n"], decode(o) if o and Path(o).exists() else trim_oneshot(decode(x["raw"]))[0]))
        surface = group[len("stalker_step_"):]
        players = _game_audio(man, out_root, [k for k, v in man.items() if v["group"] == f"footstep_{surface}"])
        return treat_t6(body, tops, group, players)
    if tr == "T7":
        voices = [k for k, v in man.items() if v["group"] in PLAYER_VOICE_GROUPS and k != c["id"]]
        others = [centroid_hz(x) for x in _game_audio(man, out_root, voices)]
        return treat_t7([(x["n"], decode(x["raw"])) for x in srcs], group, others)
    raise RuntimeError(f"unknown treatment {tr}")


def process_clip(c: dict, att: dict, man_c: dict, out_root: Path, man: dict[str, dict] | None = None,
                 raw_dir: Path = DEFAULT_RAW_DIR) -> dict:
    loop = bool(man_c["loop"])
    out = res_to_path(man_c["file"], out_root)
    want_ext = ".ogg" if loop else ".wav"
    if out.suffix != want_ext:
        return {"verdict": "reroll", "reason": f"manifest file {out.name} should be {want_ext}"}
    ch = 2 if (loop and man_c.get("spatial") == "2d") else 1
    staged = bool(att.get("pass"))  # Appendix E: output is staged; `promote` replaces the game file
    plan = att.get("plan") or {}
    tr = plan.get("treatment") or "none"
    acc = dict(plan.get("accept") or {})
    if loop:
        if tr != "none":
            return {"verdict": "reroll", "reason": f"treatment {tr} is for one-shots"}
        src = att
        if att.get("derived_from"):
            src = {x["n"]: x for x in c["attempts"]}[att["derived_from"]["attempts"][0]]
        raw = decode(src["raw"], channels=ch)
        y, info = treat_loop(raw)
    elif staged or plan:
        y, info = _treat_planned(c, att, man_c, man or {}, out_root, raw_dir)
        if tr in ("none", "T1", "T7") and is_cue(man_c["group"]):
            acc.setdefault("first_onset_max_s", CUE_MAX_FIRST_ONSET_S)  # E1.6 acceptance
    else:
        raw = decode(att["raw"], channels=ch)
        y, info = treat_oneshot(raw, man_c["group"])
        if is_cue(man_c["group"]):
            acc.setdefault("first_onset_max_s", CUE_MAX_FIRST_ONSET_S)
    result = {"processed_at": now(), "kind": "loop" if loop else "oneshot", "treatment": tr, **info}
    if plan:
        result["plan"] = plan
    if y is None:
        return result
    dest = staging_path(raw_dir, c["id"], att["n"], out.suffix) if staged else out
    dest.parent.mkdir(parents=True, exist_ok=True)
    tmp = dest.with_name(f".{dest.stem}.tmp{dest.suffix}")
    (encode_ogg if loop else encode_wav)(y, tmp)
    back = decode(tmp, channels=ch)
    meas = measure(back)
    result["measure"] = meas
    result["format"] = probe(tmp)
    if loop:
        s2 = seam_check(back)
        result["seam_after_encode"] = s2
        result["length_change_samples"] = int(len(back) - len(y))
        if not s2["ok"]:
            tmp.unlink(missing_ok=True)
            result.update(verdict="reroll", reason=f"seam after OGG round trip: {s2['reason']}")
            return result
        if meas["peak_dbfs"] > LOOP_PEAK_MAX_DBFS + 0.5:
            result["notes"].append(f"decoded peak {meas['peak_dbfs']:.2f} dBFS (vorbis overshoot)")
    else:
        if is_single_hit(man_c["group"]) and meas["onsets"] != 1:
            tmp.unlink(missing_ok=True)
            result.update(verdict="reroll", reason=f"{meas['onsets']} onsets after encode")
            return result
    if acc:
        ar = evaluate_accept(acc, back, meas, info)
        bad = [k for k, v in ar.items() if not v["ok"]]
        params = plan.get("params") or {}
        t8_keys = set(params.get("t8_if_only_fail") or (["ring_fade"] if params.get("t8_if_only_ring_fade_fails")
                                                        else []))
        if bad and set(bad) <= t8_keys:  # T8 once (E4.6: only R3; T11: only R3 and/or R4)
            result["notes"].append(f"only {'/'.join(bad)} failed: T8 applied and measured again")
            result["accept_before_t8"] = ar
            y = t8_ring_fade(back)
            y = (y * (undb(ONESHOT_PEAK_DBFS) / max(peak_abs(y), 1e-12))).astype(np.float32)
            encode_wav(y, tmp)
            back = decode(tmp)
            meas = measure(back)
            result["measure"], result["t8_applied"] = meas, True
            ar = evaluate_accept(acc, back, meas, info)
            bad = [k for k, v in ar.items() if not v["ok"]]
        if staged and bad == ["first_onset_max_s"] and is_cue(man_c["group"]) and out.exists():
            # F1.2: a late cue game file is replaced by a candidate at least 10 ms earlier
            g_on = first_onset_s(decode(out))
            c_on = ar["first_onset_max_s"]["value"]
            result["f12"] = {"game_first_onset_s": g_on, "candidate_first_onset_s": c_on,
                             "applies": f12_exception(c_on, g_on)}
            if result["f12"]["applies"]:
                result["e16_not_met"] = f"E1.6 not met: first onset {c_on:.4f} s"
                result["notes"].append(f"F1.2: {result['e16_not_met']} (game file {g_on:.4f} s)")
                bad = []
        result["accept"] = ar
        if bad:
            tmp.unlink(missing_ok=True)
            result.update(verdict="reroll", reason="acceptance: " + "; ".join(
                f"{k} {ar[k]['value'] if not isinstance(ar[k]['value'], float) else round(ar[k]['value'], 4)}"
                for k in bad))
            return result
    os.replace(tmp, dest)
    result["output_staged" if staged else "output"] = str(dest)
    return result


def cmd_process(a) -> int:
    lg = Ledger(a.ledger)
    n_ok = n_rr = n_skip = 0
    with lg.locked():
        man = load_manifest(lg.manifest_path())
        out_root = lg.out_root()
        for c in lg.data["clips"]:
            if a.ids and c["id"] not in a.ids:
                continue
            att = live_attempt(c)
            synth = att is not None and (att.get("derived_from") or {}).get("synthesised")
            if att is None or (not synth and (not att.get("raw") or not Path(att["raw"]).exists())):
                if att is not None and att.get("url"):
                    print(f"{c['id']}: no raw file for attempt {att['n']} (run fetch)")
                n_skip += 1
                continue
            if att.get("process") and not (a.force or a.ids):
                n_skip += 1
                continue
            if in_pass(c) and not att.get("pass"):
                print(f"{c['id']}: live attempt {att['n']} predates the Appendix E pass; not re-processed in "
                      f"place (use derive)")
                n_skip += 1
                continue
            try:
                res = process_clip(c, att, man[c["id"]], out_root, man, lg.raw_dir())
            except Exception as e:  # keep going; record it
                res = {"processed_at": now(), "verdict": "error", "reason": f"{type(e).__name__}: {e}"}
            att["process"] = r4(res)
            att.pop("check", None)  # a new processing result needs a new group check
            set_verdict(att)
            if res.get("verdict") == "error":
                att["verdict"], att["reason"] = None, res["reason"]
            refresh_clip(c, out_root, man)
            lg.save()
            tag = att["verdict"] or "ERROR"
            n_ok += tag == "ok"
            n_rr += tag == "reroll"
            m = res.get("measure") or {}
            print(f"{c['id']} #{att['n']}: {tag} {att.get('reason') or ''} "
                  f"[{m.get('duration_s', 0):.3f}s peak {m.get('peak_dbfs', 0):.1f} dBFS "
                  f"onsets {m.get('onsets', '-')}] -> {c['status']}")
    print(f"process: {n_ok} ok, {n_rr} reroll, {n_skip} skipped")
    return 0


def _ok_clips(lg: Ledger, man: dict[str, dict]) -> dict[str, tuple[dict, dict, dict]]:
    """id -> (clip, latest attempt, manifest entry) for clips whose latest attempt processed ok."""
    out = {}
    for c in lg.data["clips"]:
        att = live_attempt(c)
        if c.get("status") == "left_out":
            continue
        if c.get("reopened") and att and att["n"] <= c["reopened"][-1]["attempts_before"]:
            continue  # reopened: its earlier attempts have no game file; only attempts since count
        if att and (att.get("process") or {}).get("verdict") == "ok" and c["id"] in man:
            out[c["id"]] = (c, att, man[c["id"]])
    return out


def group_checks(clips: dict[str, dict], audio: dict[str, np.ndarray]) -> tuple[dict, dict]:
    """clips: id -> manifest entry (only clips that passed process). audio: id -> samples.
    Returns (reasons: id -> [str], info: id -> {metric: value})."""
    reasons: dict[str, list[str]] = {}
    info: dict[str, dict] = {}
    by_group: dict[str, list[str]] = {}
    for cid, m in clips.items():
        by_group.setdefault(m["group"], []).append(cid)
    cen = {cid: centroid_hz(audio[cid]) for cid in clips}

    def flag(cid, msg):
        reasons.setdefault(cid, []).append(msg)

    def put(cid, k, v):
        info.setdefault(cid, {})[k] = v

    for cid, m in clips.items():
        put(cid, "centroid_hz", cen[cid])
        g = m["group"]
        x = audio[cid]
        if g in EXPECTED_ONSETS:  # E1.4 (re-check E4.5): attack count on the delivered file
            na = len(attack_frames(envelope_db(x)))
            put(cid, "attacks", na)
            lo, hi = EXPECTED_ONSETS[g]
            if not lo <= na <= hi:
                flag(cid, f"{na} attacks (E1.4), expected {lo}-{hi}")
        if g in AMBIENCE_NO_THUD:
            # onsets; for the groups whose count E1.4 replaced (shutter_knock, pipes_knock): attacks
            env_x = envelope_db(x)
            n = len(attack_frames(env_x)) if g in EXPECTED_ONSETS else len(onset_frames(env_x))
            lc = centroid_hz(loudest_window(x))
            put(cid, "onsets", n)
            put(cid, "loud100_centroid_hz", lc)
            if n < AMB_THUD_MIN_ONSETS and lc <= AMB_THUD_MIN_CENTROID_HZ:
                flag(cid, f"single low thud ({n} onset, loudest-100ms centroid {lc:.0f} Hz <= 250)")
        if g == "flashlight_buzz":
            r = longest_run_s(envelope_db(x), FLASH_DB)
            put(cid, "above_m20_run_s", r)
            if r < BUZZ_MIN_S:
                flag(cid, f"buzz above -20 dB for {r * 1000:.0f} ms (< 200)")
        if g == "flashlight_stutter":
            r = longest_run_s(envelope_db(x), FLASH_DB)
            put(cid, "above_m20_run_s", r)
            if r >= STUTTER_MAX_S:
                flag(cid, f"stutter above -20 dB for {r * 1000:.0f} ms (>= 80)")
        if g in DRONE_GROUPS:
            dp = drone_peak(x)
            put(cid, "drone_peak", dp)
            if dp["over_local_db"] > DRONE_MAX_PEAK_DB:
                flag(cid, f"tonal: peak at {dp['freq_hz']:.0f} Hz stands {dp['over_local_db']:.1f} dB "
                          f"over the spectrum around it (> 20)")
    for s in SURFACES:  # E1.1 stalker step weight (thump centroid and floor survival)
        players = [audio[c] for c in by_group.get(f"footstep_{s}", [])]
        if not players:
            continue
        for cid in by_group.get(f"stalker_step_{s}", []):
            w = step_weight(audio[cid], players, debris=(s == "debris"))
            for k in ("thump_centroid_hz", "player_median_thump_hz", "floor_survival_db", "floor_limit_db"):
                put(cid, k, w[k])
            for r in w["reasons"]:
                flag(cid, f"stalker step not heavier (E1.1): {r}")
    voices = [cid for g in PLAYER_VOICE_GROUPS for cid in sorted(by_group.get(g, []))]
    if len(voices) >= 2:
        med = float(np.median([cen[c] for c in voices]))
        for cid in voices:
            ratio = cen[cid] / med if med else 0.0
            put(cid, "voice_centroid_ratio", ratio)
            if not VOICE_RATIO[0] <= ratio <= VOICE_RATIO[1]:
                flag(cid, f"voice centroid {ratio:.2f} x median of {len(voices)} player-voice clips "
                          f"(outside 0.7-1.4)")
    order = {cid: i for i, cid in enumerate(clips)}
    for g, ids in by_group.items():
        ids = sorted(ids, key=lambda c: order[c])
        for j in range(1, len(ids)):
            for i in range(j):
                if ids[i] in reasons and any(r.startswith("same as") for r in reasons[ids[i]]):
                    continue
                corr = max_xcorr(audio[ids[i]], audio[ids[j]])
                info.setdefault(ids[j], {}).setdefault("max_corr", {})[ids[i]] = corr
                if corr > VARIATION_MAX_CORR:
                    flag(ids[j], f"same as {ids[i]} (correlation {corr:.3f} > 0.9)")
    return reasons, info


def cmd_check(a) -> int:
    lg = Ledger(a.ledger)
    with lg.locked():
        man = load_manifest(lg.manifest_path())
        out_root = lg.out_root()
        # Compare against every clip that is ok in this ledger AND any other game file already present
        # for the groups involved (other batches), so medians use all delivered clips.
        okc = _ok_clips(lg, man)
        clips, audio = {}, {}
        for cid, m in man.items():  # manifest order
            p = res_to_path(m["file"], out_root)
            if cid in okc:
                pr = okc[cid][1]["process"]
                p = Path(pr.get("output") or pr.get("output_staged") or p)  # staged candidate (Appendix E)
            elif not p.exists():
                continue
            if not p.exists():
                print(f"{cid}: processed ok but {p} is missing; re-run process")
                continue
            ch = 2 if (m["loop"] and m.get("spatial") == "2d") else 1
            clips[cid] = m
            audio[cid] = decode(p, channels=ch)
        reasons, info = group_checks(clips, audio)
        n_rr = 0
        for cid, (c, att, m) in okc.items():
            if cid not in clips:
                continue
            rs = reasons.get(cid, [])
            att["check"] = r4({"checked_at": now(), "verdict": "reroll" if rs else "ok", "reasons": rs,
                               "info": info.get(cid, {})})
            set_verdict(att)
            refresh_clip(c, out_root, man)
            n_rr += bool(rs)
            if rs:
                print(f"{cid}: reroll - {'; '.join(rs)}")
        for cid, rs in reasons.items():
            if cid not in okc:
                print(f"(not in this ledger) {cid}: {'; '.join(rs)}")
        lg.save()
    print(f"check: {len(okc)} clip(s) in ledger checked against {len(clips)} delivered; {n_rr} reroll")
    return 0


def cmd_promote(a) -> int:
    """Appendix E replacement rule: a staged output replaces the game file only when its attempt passed
    process, its acceptance and the group check. Staged attempts that did not pass are closed, so the
    attempt whose output is the game file is live again."""
    lg = Ledger(a.ledger)
    n_prom = n_closed = 0
    with lg.locked():
        man = load_manifest(lg.manifest_path())
        out_root = lg.out_root()
        for c in lg.data["clips"]:
            if a.ids and c["id"] not in a.ids:
                continue
            live = live_attempt(c)
            for att in c["attempts"]:
                if not att.get("pass") or att.get("closed") or att.get("promoted_at"):
                    continue
                pr = att.get("process") or {}
                if att.get("generation_failed"):
                    att["closed"] = f"{now()} generation failed"
                    n_closed += 1
                    continue
                if not pr:
                    continue  # not processed yet
                if pr.get("verdict") == "ok" and not att.get("check"):
                    print(f"{c['id']} #{att['n']}: processed ok but not checked yet (run check)")
                    continue
                if att.get("verdict") == "ok" and att is live and pr.get("output_staged"):
                    src = Path(pr["output_staged"])
                    dest = res_to_path(man[c["id"]]["file"], out_root)
                    dest.parent.mkdir(parents=True, exist_ok=True)
                    tmp = dest.with_name(f".{dest.stem}.promote{dest.suffix}")
                    tmp.write_bytes(src.read_bytes())
                    os.replace(tmp, dest)
                    pr["output"] = str(dest)
                    att["promoted_at"] = now()
                    n_prom += 1
                    print(f"{c['id']} #{att['n']}: promoted -> {dest}")
                elif att.get("verdict") in ("reroll", "rejected", "failed") or pr.get("verdict") in ("reroll", "error"):
                    att["closed"] = f"{now()} not promoted: {att.get('reason') or pr.get('reason')}"
                    n_closed += 1
                    print(f"{c['id']} #{att['n']}: closed ({att.get('reason') or pr.get('reason')})")
            refresh_clip(c, out_root, man)
        lg.save()
    print(f"promote: {n_prom} promoted, {n_closed} closed")
    return 0


def cmd_leave_out(a) -> None:
    lg = Ledger(a.ledger)
    with lg.locked():
        man = load_manifest(lg.manifest_path())
        c = lg.clip(a.id)
        c["left_out_by_hand"] = f"{now()} {a.reason}"
        refresh_clip(c, lg.out_root(), man)
        lg.save()
        print(f"{a.id}: left_out")


def cmd_status(a) -> None:
    man_path = Path(a.manifest or DEFAULT_MANIFEST)
    out_root = Path(a.out_root or PROJECT_DIR)
    man = load_manifest(man_path)
    led: dict[str, dict] = {}
    credits, pass_credits = 0.0, {}
    for lp in a.ledger or sorted(TOOL_DIR.glob("ledger_*.json")):
        d = json.loads(Path(lp).read_text())
        for c in d["clips"]:
            led[c["id"]] = c
            credits += sum(float(x.get("credits") or 0) for x in c["attempts"])
            for x in c["attempts"]:
                if x.get("pass"):
                    pass_credits[x["pass"]] = pass_credits.get(x["pass"], 0.0) + float(x.get("credits") or 0)
    rows, summ = [], {}
    for cid, m in man.items():
        p = res_to_path(m["file"], out_root)
        st = led.get(cid, {}).get("status", "-")
        if p.exists():
            pr = probe(p)
            x = decode(p, channels=pr.get("channels") or 1)
            line = (f"{cid:28s} {m['priority']} {st:9s} yes {len(x) / SR:6.2f}s peak {db(peak_abs(x)):6.1f} "
                    f"{pr.get('codec')} {pr.get('sample_rate')}Hz {pr.get('channels')}ch")
        else:
            line = f"{cid:28s} {m['priority']} {st:9s} --"
        rows.append(line)
        k = (m["category"], m["priority"])
        s = summ.setdefault(k, [0, 0])
        s[0] += p.exists()
        s[1] += 1
    if not a.summary:
        print("\n".join(rows))
    print("\ncategory        priority  present/total")
    tot = [0, 0]
    for (cat, pri), (h, t) in sorted(summ.items()):
        print(f"{cat:15s} {pri:8s}  {h}/{t}")
        tot[0] += h
        tot[1] += t
    for pri in ("P0", "P1", "P2"):
        h = sum(v[0] for (cc, pp), v in summ.items() if pp == pri)
        t = sum(v[1] for (cc, pp), v in summ.items() if pp == pri)
        print(f"{'all':15s} {pri:8s}  {h}/{t}")
    print(f"TOTAL {tot[0]}/{tot[1]} files present; ledger credits recorded: {credits:.1f} "
          f"(by pass: {', '.join(f'{k} {v:.2f}' for k, v in sorted(pass_credits.items())) or 'none'})")
    if led:
        from collections import Counter
        print("ledger status:", dict(Counter(c["status"] for c in led.values())))
        rr = [f"{c['id']} ({c.get('reason')})" for c in led.values()
              if c["status"] == "generated" and c.get("verdict") == "reroll"]
        if rr:
            print("needs a re-roll:\n  " + "\n  ".join(rr))
        late = [f"{c['id']} ({c.get('reason')})" for c in led.values()
                if c["status"] == "ok" and str(c.get("reason") or "").startswith("E1.6 not met")]
        if late:
            print("delivered under F1.2, still reported:\n  " + "\n  ".join(late))
        synth = [c["id"] for c in led.values() if c["status"] == "ok"
                 and ((live_attempt(c) or {}).get("derived_from") or {}).get("synthesised")]
        if synth:
            print("synthesised (T12) - tell the owner: " + ", ".join(synth))


# ---------------------------------------------------------------------------------------------
# Self-test on synthetic signals
# ---------------------------------------------------------------------------------------------


def _hit(t0: float, dur: float, total: float, f: float = 200.0, amp: float = 0.8, decay: float = 40.0,
         seed: int = 0) -> np.ndarray:
    n = int(total * SR)
    x = np.zeros(n, dtype=np.float64)
    i0 = int(t0 * SR)
    m = min(int(dur * SR), n - i0)
    t = np.arange(m) / SR
    rng = np.random.default_rng(seed)
    x[i0:i0 + m] = amp * np.exp(-decay * t) * (np.sin(2 * np.pi * f * t) + 0.3 * rng.standard_normal(m))
    return x


def cmd_selftest(_a) -> int:
    fails = []

    def ok(cond, name):
        print(("PASS " if cond else "FAIL ") + name)
        if not cond:
            fails.append(name)

    # trim
    x = np.concatenate([np.zeros(4410), _hit(0, 0.3, 0.3), np.zeros(4410)]).astype(np.float32)
    y, first = trim_silence(x, pre_s=LEAD_MAX_S)
    ok(first == 4410, "trim: first loud sample found")
    lead = np.nonzero(np.abs(y) > undb(-50))[0][0]
    ok(lead == int(round(0.002 * SR)), f"trim: lead {lead} samples = 2 ms")
    ok(abs(y[-1]) > undb(-50) and len(y) < len(x) - 4410, "trim: trailing silence removed")
    ok(trim_silence(np.zeros(1000, np.float32))[1] == -1, "trim: all-silent detected")
    # onset counting
    one = _hit(0.0, 0.4, 0.6)
    ok(len(onset_samples(one)) == 1, "onsets: single hit = 1")
    two = _hit(0.0, 0.2, 0.8) + _hit(0.35, 0.2, 0.8, seed=1)
    ons = onset_samples(two)
    ok(len(ons) == 2 and abs(ons[1] / SR - 0.35) < 0.01, f"onsets: two hits = 2 at ~0.35s ({[o / SR for o in ons]})")
    close = _hit(0.0, 0.03, 0.5, decay=200) + _hit(0.06, 0.2, 0.5, seed=2)
    ok(len(onset_samples(close)) == 1, "onsets: second hit after <60 ms quiet does not count")
    ok(len(onset_samples(_hit(0.0, 0.03, 0.5, decay=200) + _hit(0.12, 0.2, 0.5, seed=3))) == 2,
       "onsets: second hit after >60 ms quiet counts")
    # one-shot treatment: second onset cut
    y, info = treat_oneshot(two.astype(np.float32), "footstep_wood")
    ok(y is not None and info["verdict"] == "ok", "oneshot: double footstep is cut, not re-rolled")
    if y is not None:
        ok(len(y) / SR <= 0.35 and len(onset_samples(y)) == 1, f"oneshot: cut before 2nd onset ({len(y) / SR:.3f}s)")
        ok(abs(db(peak_abs(y)) - ONESHOT_PEAK_DBFS) < 0.05, "oneshot: peak -3 dBFS")
        ok(abs(y[-1]) < 1e-3, "oneshot: ends on a fade")
    early = _hit(0.0, 0.05, 0.5, decay=150) + _hit(0.13, 0.2, 0.5, seed=4)
    _, info = treat_oneshot(early.astype(np.float32), "stalker_step_wood")
    ok(info["verdict"] == "reroll" and "0.15" in info["reason"], f"oneshot: <0.15 s left -> reroll ({info['reason']})")
    _, info = treat_oneshot(_hit(0, 0.3, 0.5).astype(np.float32), "shutter_knock")
    ok(info["verdict"] == "reroll" and "expected 2-4" in info["reason"], "oneshot: shutter_knock with 1 onset -> reroll")
    y, info = treat_oneshot(_hit(0, 0.3, 0.5).astype(np.float32), "door_creak_slow")
    ok(info["verdict"] == "ok", "oneshot: other clip with one onset ok")
    # tail cut
    t = _hit(0, 2.0, 2.0, decay=8)
    y, removed = tail_cut(t.astype(np.float32))
    env = envelope_db(t)
    exp = (np.nonzero(env >= -60)[0][-1] * 110 + 220) / SR
    ok(abs(len(y) / SR - exp) < 1e-3 and removed > 0.1, f"tail: cut at -60 dB ({len(y) / SR:.3f}s)")
    # crossfade + seam
    n = int(3.0 * SR)
    tt = np.arange(n) / SR
    rng = np.random.default_rng(5)
    # incoherent low texture (40 random-phase partials, 30-90 Hz), like a room tone
    sig = sum(np.sin(2 * np.pi * f * tt + rng.uniform(0, 2 * np.pi)) for f in rng.uniform(30, 90, 40))
    sig = (0.5 * sig / np.abs(sig).max()).astype(np.float32)
    raw_seam = seam_check(sig)
    ok(not raw_seam["ok"], f"seam: unlooped texture fails ({raw_seam['reason']})")
    xf = equal_power_crossfade(sig, 0.080)
    ok(len(xf) == n - int(0.08 * SR), "crossfade: 80 ms shorter")
    L = int(0.08 * SR)
    ok(np.allclose(xf[L:], sig[L:n - L], atol=1e-6), "crossfade: middle untouched")
    ok(abs(xf[0] - sig[n - L]) < 0.02 and abs(xf[L - 1] - sig[L - 1]) < 0.02,
       "crossfade: starts on the tail, ends on the head")
    sc = seam_check(xf)
    ok(sc["ok"], f"seam: crossfaded texture passes ({sc['channels'][0]['step']:.4f}/{sc['channels'][0]['slope']:.4f})")
    st = np.stack([sig, sig * 0.5], axis=1)
    ok(seam_check(equal_power_crossfade(st, 0.080))["ok"], "seam: stereo crossfade passes")
    ramp = (np.linspace(0.05, 1.0, n) * np.sin(2 * np.pi * 50 * tt)).astype(np.float32)
    sr_ = seam_check(ramp)
    ok(not sr_["ok"] and "RMS" in sr_["reason"], f"seam: head/tail level mismatch fails on RMS ({sr_['reason']})")
    tone = (0.5 * np.sin(2 * np.pi * 1000.0 * tt)).astype(np.float32)
    st_ = seam_check(tone[: n - 7])
    ok(not st_["ok"] and "step" in st_["reason"], f"seam: cut 1 kHz tone fails on step ({st_['reason']})")
    y, info = treat_loop(sig)
    ok(y is not None and abs(db(np.sqrt(np.mean(y.astype(np.float64) ** 2))) - LOOP_RMS_DBFS) < 0.05
       and db(peak_abs(y)) < -6, f"loop: -20 dBFS RMS, peak < -6 ({info['verdict']})")
    # analysis helpers
    a = _hit(0, 0.5, 0.5, f=300)
    b = np.concatenate([np.zeros(1000), a])[: len(a)]
    ok(max_xcorr(a, b) > 0.9, "xcorr: shifted copy > 0.9")
    ok(max_xcorr(a, _hit(0, 0.5, 0.5, f=900, seed=9)) < 0.9, "xcorr: different hit < 0.9")
    ok(abs(centroid_hz(np.sin(2 * np.pi * 1000 * np.arange(SR) / SR)) - 1000) < 20, "centroid: 1 kHz sine")
    noise = np.random.default_rng(1).standard_normal(SR * 4) * 0.1
    tone = noise + 0.2 * np.sin(2 * np.pi * 440 * np.arange(SR * 4) / SR)
    ok(drone_peak(noise)["over_local_db"] < 20 and drone_peak(tone)["over_local_db"] > 20,
       "drone: noise not tonal, noise+440 Hz tonal")
    buzz = np.concatenate([np.zeros(2000), np.ones(int(0.3 * SR)) * 0.5, np.zeros(2000)])
    ok(abs(longest_run_s(envelope_db(buzz), -20) - 0.3) < 0.01, "flash: 300 ms run measured")
    # group checks
    clips = {"footstep_wood_01": {"group": "footstep_wood"}, "footstep_wood_02": {"group": "footstep_wood"},
             "stalker_step_wood_01": {"group": "stalker_step_wood"},
             "house_settle_01": {"group": "house_settle"}}
    audio = {"footstep_wood_01": _hit(0, 0.4, 0.4, f=900, seed=1),
             "footstep_wood_02": _hit(0, 0.4, 0.4, f=900, seed=1)[::-1].copy(),
             "stalker_step_wood_01": _hit(0, 0.4, 0.4, f=2500, seed=3),
             "house_settle_01": 0.8 * np.exp(-5 * np.arange(SR) / SR) * np.sin(2 * np.pi * 60 * np.arange(SR) / SR)}
    rs, _ = group_checks(clips, audio)
    ok("stalker_step_wood_01" in rs, "check: bright stalker step flagged")
    ok("house_settle_01" in rs, "check: single low thud flagged")
    ok("footstep_wood_02" not in rs and "footstep_wood_01" not in rs, "check: reversed variation not a duplicate")
    clips = {f"breath_fear_0{i}": {"group": "breath_fear"} for i in range(1, 4)}
    clips.update({"breath_gasp_01": {"group": "breath_gasp"}, "flashlight_buzz_01": {"group": "flashlight_buzz"},
                  "flashlight_stutter_01": {"group": "flashlight_stutter"},
                  "tension_low_01": {"group": "tension_low"}})
    rng = np.random.default_rng(11)
    tv = np.arange(SR) / SR
    audio = {f"breath_fear_0{i}": np.sin(2 * np.pi * (650 + 50 * i) * tv) for i in range(1, 4)}
    audio["breath_gasp_01"] = np.sin(2 * np.pi * 3000 * tv)
    audio["flashlight_buzz_01"] = np.concatenate([np.zeros(2000), 0.5 * np.ones(int(0.05 * SR)), np.zeros(4000)])
    audio["flashlight_stutter_01"] = 0.5 * np.ones(int(0.5 * SR))
    tl = rng.standard_normal(SR * 6) * 0.1 + 0.3 * np.sin(2 * np.pi * 220 * np.arange(SR * 6) / SR)
    audio["tension_low_01"] = tl
    rs, _ = group_checks(clips, audio)
    ok(set(rs) == {"breath_gasp_01", "flashlight_buzz_01", "flashlight_stutter_01", "tension_low_01"},
       f"check: voice outlier, short buzz, long stutter, tonal drone flagged ({sorted(rs)})")
    # ---- Appendix E: each amended rule and treatment, one signal it passes and one it still rejects ----
    rng = np.random.default_rng(21)
    tv = np.arange(int(0.5 * SR)) / SR

    def thump(f0=70.0, amp=0.9, hiss=0.0, seed=0):
        r = np.random.default_rng(seed)
        x = amp * np.exp(-12 * tv) * np.sin(2 * np.pi * f0 * tv)
        return x + hiss * np.exp(-30 * tv) * r.standard_normal(tv.size)

    def slap(seed=0):  # thin slap: noise burst high-passed at 2 kHz, no body
        r = np.random.default_rng(seed)
        return fft_filter(np.exp(-60 * tv) * r.standard_normal(tv.size), "hp", 2000.0)

    players = [thump(f0=400.0, seed=s) + 0.3 * slap(s) for s in (1, 2, 3)]
    heavy = thump(f0=70.0, hiss=0.25, seed=4)  # thump with hiss and a tick: old centroid reads it bright
    ok(centroid_hz(heavy) > np.median([centroid_hz(p) for p in players]) and step_weight(heavy, players)["ok"],
       "E1.1: heavy step with hiss passes (old whole-band centroid would have refused it)")
    ok(not step_weight(slap(5), players)["ok"], "E1.1: thin slap with no body rejected")
    w = step_weight(thump(f0=70.0) * 0 + slap(6) * 0.2 + 0.05 * thump(f0=70.0), players)
    ok(not w["ok"] and any("floor survival" in r for r in w["reasons"]),
       f"E1.1: step that vanishes through the floor rejected (FP {w['floor_survival_db']:.1f} dB)")
    # E1.2 seam: a noisy texture (rain) passes on its own 95th percentile; a click at the seam fails
    rain = (0.3 * rng.standard_normal(int(3 * SR))).astype(np.float32)
    rx = equal_power_crossfade(rain, 0.080)
    sc_old = abs(rx[0] / peak_abs(rx) - rx[-1] / peak_abs(rx))
    ok(seam_check(rx)["ok"], f"E1.2: crossfaded rain passes (seam step {sc_old:.3f}, limit "
                             f"{seam_check(rx)['channels'][0]['step_limit']:.3f})")
    smooth = (0.5 * np.sin(2 * np.pi * 50 * np.arange(int(3 * SR)) / SR)).astype(np.float32)
    clicked = smooth.copy()
    clicked[-1] += 0.3  # a click in a smooth loop: the limit is still 0.02
    ok(not seam_check(clicked)["ok"], "E1.2: step in a smooth loop rejected")
    rc = rx.copy()
    rc[-1] = np.sign(rc[0]) * -peak_abs(rx)  # a jump larger than the texture makes 19 times in 20
    ok(not seam_check(rc)["ok"], "E1.2: seam step larger than the texture rejected")
    y, inf = treat_loop(rain)
    ok(y is not None and inf.get("crossfade_ms") == 80.0, "E1.2: rain loop accepted at 80 ms")
    # E1.3 drone: a low rumble (brown noise) passes; a note fails
    brown = np.cumsum(rng.standard_normal(SR * 6))
    brown = fft_filter(brown - brown.mean(), "hp", 20.0)
    ok(drone_peak(brown)["over_local_db"] <= 20.0, f"E1.3: brown-noise drone passes "
                                                    f"({drone_peak(brown)['over_local_db']:.1f} dB)")
    ok(drone_peak(brown / peak_abs(brown) * 0.3 + 0.2 * np.sin(2 * np.pi * 660 * np.arange(brown.size) / SR))
       ["over_local_db"] > 20.0, "E1.3: drone with a 660 Hz note rejected")
    # E1.4 attacks: two rattle hits 0.18 s apart with no -40 dB gap = 2 attacks (old onset count: 1)
    t1 = np.arange(int(0.8 * SR)) / SR
    ring = 0.05 * np.sin(2 * np.pi * 900 * t1)
    rattle = ring + _hit(0.02, 0.3, 0.8, f=900, amp=0.3, decay=15) + _hit(0.20, 0.4, 0.8, f=1100, amp=0.9, decay=12, seed=7)
    ok(len(onset_samples(rattle)) == 1 and len(attack_frames(envelope_db(rattle))) == 2,
       "E1.4: double rattle = 2 attacks (old onset rule counted 1)")
    ok(len(attack_frames(envelope_db(_hit(0, 0.6, 0.8, decay=6)))) == 1, "E1.4: single clack = 1 attack")
    scrape = 0.5 * np.minimum(1.0, t1 / 0.3) * rng.standard_normal(t1.size)
    ok(len(attack_frames(envelope_db(scrape))) <= 1, "E1.4: slowly rising scrape has no second attack")
    _, inf = treat_oneshot(rattle.astype(np.float32), "door_locked_rattle")
    ok(inf["verdict"] == "ok", f"E1.4: door_locked_rattle with 2 attacks accepted ({inf['reason']})")
    _, inf = treat_oneshot(_hit(0, 0.6, 0.8, decay=6).astype(np.float32), "door_locked_rattle")
    ok(inf["verdict"] == "reroll" and "attacks" in inf["reason"], "E1.4: single clack rejected for the rattle")
    # E1.5 trim: a quiet raw (-38 dBFS) keeps its decay; padding/silence is still removed
    quiet = np.concatenate([np.zeros(2205), _hit(0, 1.0, 1.0, decay=6) * undb(-38) / 0.8, np.zeros(4410)])
    y, inf = treat_oneshot(quiet.astype(np.float32), "door_creak_slow")
    old_len = len(trim_silence(quiet, SILENCE_DBFS)[0]) / SR
    ok(y is not None and len(y) / SR > old_len + 0.2 and inf["trim_dbfs"] < -60,
       f"E1.5: quiet raw keeps its decay ({len(y) / SR:.2f}s vs {old_len:.2f}s at -50 dBFS)")
    ok(y is not None and abs(y[0]) < 1e-4 and abs(y[-1]) < 1e-4, "E1.5: faded in and out")
    loud = np.concatenate([np.zeros(4410), _hit(0, 0.5, 0.5, decay=10), np.zeros(4410)])
    _, inf2 = treat_oneshot(loud.astype(np.float32), "door_creak_slow")
    ok(inf2["trim_dbfs"] == SILENCE_DBFS and inf2["lead_ms"] <= 2.0 + 1e-9,
       "E1.5: loud raw still trimmed at -50 dBFS with at most 2 ms lead")
    ok(evaluate_accept({"tail_m30": True}, y, measure(y), inf)["tail_m30"]["ok"], "E4.1: decayed tail passes")
    cut = rc_fade_out(_hit(0, 0.3, 0.3, decay=2).astype(np.float32), END_FADE_S)
    ok(not evaluate_accept({"tail_m30": True}, cut, measure(cut), {})["tail_m30"]["ok"],
       "E4.1: clip cut mid-decay rejected")
    # E1.6 cue: room noise lead-in at -35 dB for 0.6 s, then the slam: the file starts on the slam
    lead = np.concatenate([0.9 * undb(-35) * rng.standard_normal(int(0.6 * SR)), _hit(0, 0.4, 0.4, amp=0.9)])
    y, inf = treat_oneshot(lead.astype(np.float32), "door_slam")
    m = measure(y)
    ok(m["onset_times_s"][0] <= CUE_MAX_FIRST_ONSET_S and inf["lead_removed_s"] > 0.55,
       f"E1.6: cue clip starts on the hit (first onset {m['onset_times_s'][0]:.4f}s)")
    old_y, _ = trim_silence(lead, SILENCE_DBFS, pre_s=LEAD_MAX_S)
    ok(not evaluate_accept({"first_onset_max_s": 0.015}, old_y, measure(old_y), {})["first_onset_max_s"]["ok"],
       "E1.6: late hit (old trim) rejected")
    # T1 air shelf: -9 dB at 12 kHz, 0 dB at 1 kHz, nothing moves in time
    tt = np.arange(SR) / SR
    sig = (0.3 * np.sin(2 * np.pi * 1000 * tt) + 0.3 * np.sin(2 * np.pi * 12000 * tt)).astype(np.float32)
    f1 = firequalizer(sig, T1_ENTRIES(-9.0))
    sp_in, sp_out = np.abs(np.fft.rfft(sig[4410:-4410])), np.abs(np.fft.rfft(f1[4410:-4410]))
    fr = np.fft.rfftfreq(len(sig) - 8820, 1 / SR)
    lo_i, hi_i = int(np.argmin(abs(fr - 1000))), int(np.argmin(abs(fr - 12000)))
    ok(abs(db(sp_out[lo_i] / sp_in[lo_i])) < 0.5 and abs(db(sp_out[hi_i] / sp_in[hi_i]) + 9) < 0.7
       and len(f1) == len(sig), "T1: 0 dB at 1 kHz, -9 dB at 12 kHz, same length")
    imp = np.zeros(SR, np.float32)
    imp[SR // 2] = 1.0
    ok(int(np.argmax(np.abs(firequalizer(imp, T1_ENTRIES(-9.0))))) == SR // 2, "T1: zero phase (no delay)")
    hissy = (rng.standard_normal(SR) * 0.3).astype(np.float32)  # white noise: air ratio about 0 dB
    ok(not -24 <= air_ratio_db(hissy) <= -12, "T1 acceptance: hiss with too much air rejected")
    # T2 rattle cut
    y, inf = treat_t2(np.concatenate([0.9 * undb(-40) * rng.standard_normal(9000), rattle]).astype(np.float32))
    m = measure(y)
    acc2 = {"attacks": [2, 3], "first_attack_max_s": 0.015, "loudest_attack_max_s": 0.35, "duration_s": [0.4, 1.0]}
    r2 = evaluate_accept(acc2, y, m, inf)
    ok(all(v["ok"] for v in r2.values()), f"T2: rattle cut accepted ({m['attack_times_s']}, {m['duration_s']:.2f}s)")
    y, inf = treat_t2(_hit(0, 0.7, 0.8, decay=6).astype(np.float32))
    ok(not evaluate_accept(acc2, y, measure(y), inf)["attacks"]["ok"], "T2: single clack still rejected")
    # T3 pipe assembly: two single clunks -> 3 knocks at 0, 0.36, 0.68 s
    ca = np.concatenate([np.zeros(500), _hit(0, 1.5, 1.5, f=180, decay=8, seed=12)]).astype(np.float32)
    cb = np.concatenate([np.zeros(900), _hit(0, 1.5, 1.5, f=220, decay=8, seed=13)]).astype(np.float32)
    y, inf = treat_t3(ca, cb)
    m = measure(y)
    acc3 = {"attack_times": {"times": [0.0, 0.36, 0.68], "tol": 0.010}, "duration_s": [1.3, 1.8]}
    r3 = evaluate_accept(acc3, y, m, inf)
    ok(all(v["ok"] for v in r3.values()), f"T3: assembled knocks accepted ({m['attack_times_s']}, {m['duration_s']:.2f}s)")
    hum = (0.5 * np.sin(2 * np.pi * 120 * np.arange(int(1.5 * SR)) / SR)).astype(np.float32)
    y, inf = treat_t3(hum, hum)
    ok(not evaluate_accept(acc3, y, measure(y), inf)["attack_times"]["ok"], "T3: steady hum gives no 3 knocks: rejected")
    # T4 stutter cut
    tick = np.concatenate([np.zeros(3000), _hit(0, 0.4, 0.4, f=3000, decay=80)]).astype(np.float32)
    y, inf = treat_t4(tick)
    acc4 = {"onsets": 1, "env_max_within_s": 0.015, "raw_peak_min_dbfs": -30.0}
    ok(abs(len(y) / SR - 0.070) < 1e-3 and all(v["ok"] for v in evaluate_accept(acc4, y, measure(y), inf).values())
       and longest_run_s(envelope_db(y), FLASH_DB) < STUTTER_MAX_S, "T4: 70 ms tick accepted")
    crackle = (undb(-52) * rng.standard_normal(int(0.4 * SR))).astype(np.float32)  # peak near -40 dBFS
    y, inf = treat_t4(crackle)
    ok(not evaluate_accept(acc4, y, measure(y), inf)["raw_peak_min_dbfs"]["ok"], "T4: crackle at -40 dBFS rejected")
    # T5 tick cut
    tn = np.concatenate([_hit(0, 0.02, 0.02, f=4000, amp=0.9, decay=300),
                         0.9 * undb(-12) * rng.standard_normal(int(0.45 * SR))]).astype(np.float32)
    y, inf = treat_t5(tn * undb(-37))
    acc5 = {"onsets": 1, "duration_s": [0.085, 0.095], "env_after_max": {"after_s": 0.05, "max_db": -12.0}}
    ok(all(v["ok"] for v in evaluate_accept(acc5, y, measure(y), inf).values()),
       f"T5: tick cut accepted ({len(y) / SR:.3f}s)")
    y, inf = treat_t5((0.5 * np.sin(2 * np.pi * 300 * np.arange(int(0.5 * SR)) / SR)).astype(np.float32))
    ok(not evaluate_accept(acc5, y, measure(y), inf)["env_after_max"]["ok"], "T5: steady hum (no tick) rejected")
    # T6 step layering
    body = thump(f0=70.0, seed=8)
    y, inf = treat_t6(body, [(1, slap(9)), (2, 0.5 * slap(10) + 0.5 * thump(f0=150.0))], "stalker_step_tile", players)
    ok(y is not None and inf["top_attempt"] == 2 and step_weight(y, players)["ok"] and inf["onset_offset_ms"] <= 1.0,
       f"T6: layered step passes E1.1 (top gain {inf.get('top_gain_db')} dB)")
    y, inf = treat_t6(slap(11), [(1, slap(12))], "stalker_step_tile", players)
    ok(y is None, "T6: a body with no low end is still rejected")
    # T7 voice tilt
    vt = np.arange(int(0.5 * SR)) / SR
    bright = (0.5 * np.sin(2 * np.pi * 900 * vt) + 0.25 * np.sin(2 * np.pi * 7000 * vt)) * np.hanning(vt.size)
    others = [1500.0, 1600.0, 1700.0, 1800.0, 1650.0, 1550.0, 1750.0, 1600.0]
    y, inf = treat_t7([(1, bright.astype(np.float32))], "breath_hold_in", others)
    ok(y is not None and inf["t7_tries"][-1]["ratio"] <= 1.30, f"T7: tilted breath accepted (G {inf.get('tilt_G_db')} dB)")
    whistle = (0.5 * np.sin(2 * np.pi * 8000 * vt) * np.hanning(vt.size)).astype(np.float32)
    y, inf = treat_t7([(1, whistle)], "breath_hold_in", others)
    ok(y is None, "T7: a clip no tilt can bring into the voice band is rejected")
    # T8 ring fade
    rt = np.arange(int(3.0 * SR)) / SR
    tone = (0.5 * np.sin(2 * np.pi * 6000 * rt)).astype(np.float32)
    acc8 = {"no_frame_below": {"from": 0.05, "to": 1.0, "db": -30.0}, "ring_fade": {"window_s": 0.3, "min_db": 10.0}}
    r8 = evaluate_accept(acc8, tone, measure(tone), {})
    y = t8_ring_fade(tone)
    r8b = evaluate_accept(acc8, y, measure(y), {})
    ok(not r8["ring_fade"]["ok"] and all(v["ok"] for v in r8b.values()), "T8: steady ring passes after the fade")
    bursts = tone * (np.sin(2 * np.pi * 2 * rt) > 0)
    y = t8_ring_fade(bursts.astype(np.float32))
    ok(not evaluate_accept(acc8, y, measure(y), {})["no_frame_below"]["ok"], "T8: bursts with gaps still rejected")
    # ---- Appendix F: each amended rule and treatment, one signal it passes and one it still rejects ----
    rng = np.random.default_rng(31)
    # F1.1: a sub-30 Hz rumble lead at -26 dB re peak crosses -30 dB un-filtered but not after the high-pass
    rum = 0.9 * undb(-23) * np.sin(2 * np.pi * 10.0 * np.arange(int(0.3 * SR)) / SR)
    shove = np.concatenate([rum, _hit(0, 0.5, 0.5, f=400, amp=0.9, decay=12, seed=32)]).astype(np.float32)
    y_old, _ = treat_oneshot(shove, "door_shove", cue_cut="E1.6")
    y_new, inf = treat_oneshot(shove, "door_shove")
    fo_old = first_onset_s(as_written(y_old)) if y_old is not None else None
    fo_new = first_onset_s(as_written(y_new)) if y_new is not None else None
    ok(fo_old is not None and fo_old > CUE_MAX_FIRST_ONSET_S and fo_new is not None
       and abs(fo_new - CUE_PRE_HOPS * ENV_HOP_S) < 1e-9 and inf.get("cue_rule") == "F1.1",
       f"F1.1: cut measured after the high-pass lands the onset at 0.010 s (old E1.6 cut: {fo_old} s)")
    if y_new is not None:
        late = np.concatenate([0.9 * undb(-35) * rng.standard_normal(int(0.05 * SR)), y_new]).astype(np.float32)
        ok(not evaluate_accept({"first_onset_max_s": 0.015}, late, measure(late), {})["first_onset_max_s"]["ok"],
           "F1.1: a lead-in left in the delivered file is still rejected (0.015 s)")
    # F1.2: a near miss replaces a far later game file; a candidate that is not 10 ms better does not
    ok(f12_exception(0.0175, 0.28) and f12_exception(0.020, 0.07), "F1.2: 0.0175 s replaces 0.28 s, 0.020 s replaces 0.07 s")
    ok(not f12_exception(0.0175, 0.020) and not f12_exception(0.020, 0.012) and not f12_exception(None, 0.28),
       "F1.2: no better by 10 ms, or a game file within the limit: not replaced")
    # T9: two clean clacks -> two tries of a double clack at 0.010 and 0.310 s
    acc9 = {"attacks": [2, 2], "attack_times": {"times": [0.010, 0.310], "tol": 0.015}, "first_attack_max_s": 0.015,
            "first_attack_loudest": True, "first_onset_max_s": 0.015, "duration_s": [0.55, 0.80],
            "env_window_drop": {"ref": [0.0, 0.160], "win": [0.290, 0.450], "min_db": 1.0, "max_db": 6.0},
            "split_xcorr_max": {"at_s": 0.290, "max": 0.9}}
    ka = np.concatenate([undb(-45) * rng.standard_normal(4000), _hit(0, 0.5, 0.5, f=1800, decay=20, seed=33)])
    kb = np.concatenate([undb(-45) * rng.standard_normal(3000), _hit(0, 0.5, 0.5, f=2300, decay=20, seed=34)])
    y, inf = treat_t9(ka.astype(np.float32), (0.7 * kb).astype(np.float32))
    r9 = evaluate_accept(acc9, as_written(y), measure(as_written(y)), inf) if y is not None else {}
    ok(y is not None and all(v["ok"] for v in r9.values()),
       f"T9: assembled rattle accepted ({[k for k, v in r9.items() if not v['ok']]})")
    hum_a = _hit(0, 0.5, 0.5, f=1800, decay=1, seed=35).astype(np.float32)  # rings on: no second attack
    y, inf = treat_t9(hum_a, hum_a)
    r9 = evaluate_accept(acc9, as_written(y), measure(as_written(y)), inf) if y is not None else {"x": {"ok": False}}
    ok(not all(v["ok"] for v in r9.values()), "T9: parts that do not decay give no second try: rejected")
    # T2b: four attacks, the fourth 0.65 s after the first: three kept, cut 10 ms before the fourth
    acc2b = {"attacks": [2, 3], "first_attack_max_s": 0.015, "first_onset_max_s": 0.015,
             "loudest_attack_max_s": 0.35, "duration_s": [0.40, 1.00], "raw_peak_min_dbfs": -30.0}
    r4h = sum(_hit(t0, 0.3, 1.2, f=1500, amp=a, decay=30, seed=40 + i)
              for i, (t0, a) in enumerate(((0.05, 0.9), (0.25, 0.6), (0.45, 0.5), (0.70, 0.5))))
    y, inf = treat_t2b(r4h.astype(np.float32))
    m = measure(as_written(y))
    r2b = evaluate_accept(acc2b, as_written(y), m, inf)
    ok(all(v["ok"] for v in r2b.values()) and inf["kept_attacks"] == 3 and abs(m["duration_s"] - 0.64) < 0.01,
       f"T2b: three attacks kept, cut before the fourth ({m['duration_s']:.3f}s)")
    y, inf = treat_t2b(_hit(0, 0.7, 0.8, decay=6).astype(np.float32))
    ok(not evaluate_accept(acc2b, y, measure(y), inf)["attacks"]["ok"], "T2b: single clack still rejected")
    # Ring acceptance R1-R6, T10, T11, T12
    acc_r = {"onsets": 1, "first_onset_max_s": 0.030, "no_frame_below": {"from": 0.05, "to": 1.0, "db": -30.0},
             "ring_fade": {"window_s": 0.3, "min_db": 10.0},
             "block_rise_max": {"block_s": 0.25, "from_i": 3, "max_db": 2.0},
             "whine": {"band": [1500, 16000], "fp_min_hz": 3000, "ratio": 1.19, "min_db": -3.0},
             "duration_s": [2.0, 3.0]}

    def ring_ok(y_, inf_):
        if y_ is None:
            return False, {"none": inf_.get("reason")}
        b_ = as_written(y_)
        r_ = evaluate_accept(acc_r, b_, measure(b_), inf_)
        return all(v["ok"] for v in r_.values()), [k for k, v in r_.items() if not v["ok"]]

    ts = np.arange(int(2.8 * SR)) / SR
    g_sw = np.where(ts < 0.4, -80.0, np.minimum(-11.0, -54.0 + 43.0 * (ts - 0.4) / 1.6))
    swell = (np.sin(2 * np.pi * 10300 * ts) * (1 + 0.1 * rng.standard_normal(ts.size)) * undb(0) * 10 ** (g_sw / 20))
    swell[int(2.75 * SR):] = 0.0
    good, why = ring_ok(*treat_t10(swell.astype(np.float32)))
    ok(good, f"T10/R1-R6: a whine that swells, reversed, fades and is accepted ({why})")
    fading = swell[::-1].copy()  # already fades: reversed it swells
    good, why = ring_ok(*treat_t10(fading.astype(np.float32)))
    ok(not good, f"T10: a take that already fades swells when reversed: rejected ({why})")
    g_re = np.interp(ts[: int(2.5 * SR)], [0.0, 0.5, 1.0, 1.5, 2.5], [0.0, 0.0, -20.0, -5.0, -40.0])
    again = (0.5 * np.sin(2 * np.pi * 8000 * ts[: int(2.5 * SR)]) * 10 ** (g_re / 20)).astype(np.float32)
    r_ag = evaluate_accept(acc_r, again, measure(again), {})
    ok(not r_ag["block_rise_max"]["ok"] and r_ag["ring_fade"]["ok"] and r_ag["no_frame_below"]["ok"],
       f"R4: a ring that swells again after fading is rejected (rise {r_ag['block_rise_max']['value']:.1f} dB)")
    tf = np.arange(int(3.0 * SR)) / SR
    fork = 0.8 * np.sin(2 * np.pi * 4200 * tf) * 10 ** (-15 * tf / 20)
    fork[: int(0.02 * SR)] += 0.9 * rng.standard_normal(int(0.02 * SR))  # the strike
    good, why = ring_ok(*treat_t11(fork.astype(np.float32)))
    ok(good, f"T11: struck fork, strike left out, accepted ({why})")
    knock = (0.8 * rng.standard_normal(tf.size) * 10 ** (-15 * tf / 20)).astype(np.float32)
    good, why = ring_ok(*treat_t11(knock))
    ok(not good and "whine" in why, f"T11/R5: a struck noise with no tone is rejected ({why})")
    y12, inf12 = treat_t12()
    good, why = ring_ok(y12, inf12)
    ok(good and len(as_written(y12)) == int(2.5 * SR), f"T12: synthesised ring meets R1-R6 ({why})")
    held = normalise(rc_fade_out(rc_fade_in(sum(a * np.sin(2 * np.pi * f * tf[: int(2.5 * SR)])
                                                for f, a in T12_PARTIALS).astype(np.float32), 0.03), 0.15), -3.0)
    good, why = ring_ok(held, {})
    ok(not good and "ring_fade" in why, f"R3: the same tone without its decay is rejected ({why})")
    # reopen / replacement rule (ledger logic on a scratch ledger)
    with tempfile.TemporaryDirectory() as td:
        tdp = Path(td)
        man_p = tdp / "m.json"
        man_p.write_text(json.dumps({"clips": [{"id": "x_01", "group": "x", "file": "res://x_01.wav",
                                                 "loop": False, "category": "c", "priority": "P0"}]}))
        lp = tdp / "ledger_t.json"
        main(["init", str(lp), "x_01", "--batch", "t", "--manifest", str(man_p), "--out-root", td, "--raw-dir", td])
        d = json.loads(lp.read_text())
        d["clips"][0]["attempts"] = [{"n": i, "generation_id": f"g{i}", "verdict": "reroll", "reason": "r"}
                                     for i in (1, 2, 3)]
        d["clips"][0]["status"] = "left_out"
        lp.write_text(json.dumps(d))
        main(["reopen", str(lp), "x_01", "--ruling", "E2 test"])
        c = json.loads(lp.read_text())["clips"][0]
        ok(c["status"] == "pending" and len(c["attempts"]) == 3 and c["reopened"][0]["ruling"] == "E2 test"
           and c["reopened"][0]["attempts_before"] == 3, "reopen: earlier attempts kept, ruling recorded")
        try:
            main(["reopen", str(lp), "x_01", "--ruling", "again"])
            ok(False, "reopen: a clip that is not left out is refused")
        except SystemExit:
            ok(True, "reopen: a clip that is not left out is refused")
    cl = {"id": "y", "attempts": [{"n": 1, "generation_id": "g", "verdict": "ok"},
                                  {"n": 2, "derived_from": {"attempts": [1]}, "pass": "fixes", "verdict": "rejected",
                                   "closed": "not promoted"}]}
    ok(live_attempt(cl)["n"] == 1, "promote: a closed candidate leaves the delivered attempt live (E5.4)")
    print(f"\n{len(fails)} failure(s)")
    return 1 if fails else 0


# ---------------------------------------------------------------------------------------------


def _plan_args(s) -> None:
    s.add_argument("--pass", dest="pass_", help=f"mark the attempt as part of a pass (Appendix E: {PASS_NAME})")
    s.add_argument("--treatment", help="none, T1-T7 (Appendix E3)")
    s.add_argument("--params", help='JSON, e.g. {"shelf_db": -9} or {"body": "stalker_step_carpet_01"}')
    s.add_argument("--accept", help='JSON acceptance, e.g. {"attacks": [2, 3], "duration_s": [0.4, 1.0]}')
    s.add_argument("--ruling", help="the ruling this attempt follows")


def main(argv=None) -> int:
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sp = p.add_subparsers(dest="cmd", required=True)
    s = sp.add_parser("init")
    s.add_argument("ledger")
    s.add_argument("ids", nargs="*")
    s.add_argument("--batch")
    s.add_argument("--priority", nargs="*")
    s.add_argument("--category", nargs="*")
    s.add_argument("--manifest", help="other manifest (tests only)")
    s.add_argument("--out-root", help="write res:// paths under this dir instead of the game (tests only)")
    s.add_argument("--raw-dir")
    s = sp.add_parser("record")
    s.add_argument("ledger")
    s.add_argument("id")
    s.add_argument("--session")
    s.add_argument("--generation")
    s.add_argument("--credits", type=float)
    s.add_argument("--url")
    s.add_argument("--flow")
    s.add_argument("--node")
    s.add_argument("--model")
    _plan_args(s)
    s = sp.add_parser("derive", help="Appendix E: new attempt from earlier attempts (no credits)")
    s.add_argument("ledger")
    s.add_argument("id")
    s.add_argument("--from", dest="source", nargs="*", default=[],
                   help="attempt number(s) used (none for T12, synthesised)")
    _plan_args(s)
    s = sp.add_parser("reopen", help="Appendix E: reopen a left-out clip, keeping every attempt")
    s.add_argument("ledger")
    s.add_argument("id")
    s.add_argument("--ruling", required=True)
    s = sp.add_parser("promote", help="Appendix E: staged outputs that passed replace the game files")
    s.add_argument("ledger")
    s.add_argument("ids", nargs="*")
    s = sp.add_parser("failed")
    s.add_argument("ledger")
    s.add_argument("id")
    s.add_argument("--reason", required=True)
    s.add_argument("--session")
    s.add_argument("--credits", type=float)
    s = sp.add_parser("fetch")
    s.add_argument("ledger")
    s.add_argument("ids", nargs="*")
    s = sp.add_parser("process")
    s.add_argument("ledger")
    s.add_argument("ids", nargs="*")
    s.add_argument("--force", action="store_true")
    s = sp.add_parser("check")
    s.add_argument("ledger")
    s = sp.add_parser("leave-out")
    s.add_argument("ledger")
    s.add_argument("id")
    s.add_argument("--reason", required=True)
    s = sp.add_parser("status")
    s.add_argument("--ledger", nargs="*")
    s.add_argument("--manifest")
    s.add_argument("--out-root")
    s.add_argument("--summary", action="store_true", help="summary only")
    sp.add_parser("selftest")
    a = p.parse_args(argv)
    fn = {"init": cmd_init, "record": cmd_record, "failed": cmd_failed, "fetch": cmd_fetch,
          "process": cmd_process, "check": cmd_check, "leave-out": cmd_leave_out, "status": cmd_status,
          "derive": cmd_derive, "reopen": cmd_reopen, "promote": cmd_promote,
          "selftest": cmd_selftest}[a.cmd]
    return fn(a) or 0


if __name__ == "__main__":
    sys.exit(main())
