#!/usr/bin/env python3
"""Sound-effect delivery pipeline for "Not a Sound" (docs/specs/sound.md, Appendix C).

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
LOOP_XFADE_S = (0.080, 0.100)  # first try, then retry once
SEAM_MAX_STEP = 0.02
SEAM_MAX_SLOPE = 0.02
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


def is_single_hit(group: str) -> bool:
    return group.startswith(SINGLE_HIT_PREFIXES) or group in SINGLE_HIT_GROUPS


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


def tail_cut(x: np.ndarray) -> tuple[np.ndarray, float]:
    """Cut where the envelope stays below -60 dB (re peak) to the end; 20 ms fade-out."""
    env = envelope_db(x)
    win, hop = int(round(ENV_WIN_S * SR)), int(round(ENV_HOP_S * SR))
    above = np.nonzero(env >= TAIL_DB)[0]
    end = len(x) if above.size == 0 else min(len(x), int(above[-1]) * hop + win)
    removed = (len(x) - end) / SR
    return fade_out(x[:end], TAIL_FADE_S), removed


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


def seam_check(x: np.ndarray) -> dict:
    """Appendix C loop step 3, per channel, on samples scaled to +/-1."""
    xs = x[:, None] if x.ndim == 1 else x
    n = int(round(SEAM_RMS_WIN_S * SR))
    chans, ok = [], True
    for c in range(xs.shape[1]):
        s = xs[:, c].astype(np.float64)
        pk = peak_abs(s)
        if pk == 0.0 or len(s) < max(2 * n, 3):
            chans.append({"error": "silent or too short"})
            ok = False
            continue
        s = s / pk
        step = abs(s[0] - s[-1])
        slope = abs((s[1] - s[0]) - (s[-1] - s[-2]))
        r_head = db(np.sqrt(np.mean(s[:n] ** 2)))
        r_tail = db(np.sqrt(np.mean(s[-n:] ** 2)))
        # For information: how unusual the seam step is among all sample steps of the clip.
        steps = np.abs(np.diff(s))
        pct = float((steps < step).mean() * 100.0)
        cok = step <= SEAM_MAX_STEP and slope <= SEAM_MAX_SLOPE and abs(r_head - r_tail) <= SEAM_RMS_MAX_DB
        ok = ok and cok
        chans.append({"step": step, "slope": slope, "rms_head_db": r_head, "rms_tail_db": r_tail,
                      "rms_diff_db": abs(r_head - r_tail), "median_inner_step": float(np.median(steps)),
                      "step_percentile": pct, "ok": bool(cok)})
    reasons = []
    for i, ch in enumerate(chans):
        if "error" in ch:
            reasons.append(f"ch{i} {ch['error']}")
            continue
        if ch["step"] > SEAM_MAX_STEP:
            reasons.append(f"ch{i} sample step {ch['step']:.4f} > {SEAM_MAX_STEP}")
        if ch["slope"] > SEAM_MAX_SLOPE:
            reasons.append(f"ch{i} slope step {ch['slope']:.4f} > {SEAM_MAX_SLOPE}")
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
    global_med = float(np.median(spec_db[1:]))
    # Encoder low-pass (MP3/Vorbis cut near 16 kHz): above it the spectrum falls ~60 dB, so a bin whose
    # +/-1/6-octave window reaches into that dead band looks like a peak although it is flat noise.
    # Only test bins whose whole local window lies below the cut-off.
    live = np.nonzero(spec_db > global_med - 40.0)[0]
    cutoff = float(f[live[-1]]) if live.size else 16000.0
    top = min(16000.0, cutoff * 2 ** (-1 / 6))
    band = np.nonzero((f > DRONE_MIN_HZ) & (f < top))[0]
    best = {"freq_hz": 0.0, "over_local_db": -999.0, "over_global_db": -999.0}
    lo_edges = np.searchsorted(f, f[band] * 2 ** (-1 / 6))
    hi_edges = np.searchsorted(f, f[band] * 2 ** (1 / 6))
    for k, b in enumerate(band):
        lo, hi = lo_edges[k], max(hi_edges[k], lo_edges[k] + 8)
        local = float(np.median(spec_db[lo:hi + 1]))
        over = spec_db[b] - local
        if over > best["over_local_db"]:
            best = {"freq_hz": float(f[b]), "over_local_db": float(over),
                    "over_global_db": float(spec_db[b] - global_med)}
    best["max_over_global_db"] = float(spec_db[band].max() - global_med) if band.size else 0.0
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
    }


# ---------------------------------------------------------------------------------------------
# Treatments
# ---------------------------------------------------------------------------------------------


def treat_oneshot(raw: np.ndarray, group: str) -> tuple[np.ndarray | None, dict]:
    """Returns (processed float32 mono or None, info with verdict/reason/notes)."""
    info: dict = {"notes": []}
    x, first = trim_silence(raw, SILENCE_DBFS, pre_s=LEAD_MAX_S)
    if first < 0:
        return None, {**info, "verdict": "reroll", "reason": "silent: no sample above -50 dBFS"}
    info["raw_duration_s"] = len(raw) / SR
    info["lead_ms"] = min(first, int(round(LEAD_MAX_S * SR))) / SR * 1000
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
        ons = onset_samples(x)
    if group in EXPECTED_ONSETS:
        lo, hi = EXPECTED_ONSETS[group]
        if not lo <= len(ons) <= hi:
            return None, {**info, "verdict": "reroll",
                          "reason": f"{len(ons)} onsets, expected {lo}-{hi}"}
    x, removed = tail_cut(x)
    info["tail_removed_s"] = removed
    x = highpass(x)
    pk = peak_abs(x)
    if pk == 0:
        return None, {**info, "verdict": "reroll", "reason": "silent after high-pass"}
    x = (x * (undb(ONESHOT_PEAK_DBFS) / pk)).astype(np.float32)
    if is_single_hit(group):
        n = len(onset_samples(x))
        if n != 1:
            return None, {**info, "verdict": "reroll", "reason": f"single-hit clip has {n} onsets after treatment"}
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
        return None, {**info, "verdict": "reroll", "reason": f"seam (80 and 100 ms): {seam['reason']}"}
    rms = float(np.sqrt(np.mean(np.square(y, dtype=np.float64))))
    pk = peak_abs(y)
    g = min(undb(LOOP_RMS_DBFS) / rms, undb(LOOP_PEAK_MAX_DBFS) * 0.999 / pk)
    if g < undb(LOOP_RMS_DBFS) / rms:
        info["notes"].append("peak limit (-6 dBFS) kept RMS below -20 dBFS")
    return (y * g).astype(np.float32), {**info, "verdict": "ok", "reason": ""}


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


def refresh_clip(clip: dict, out_root: Path, man: dict[str, dict]) -> None:
    """Derive clip status/verdict from its attempts. A clip with MAX_FAILED_ATTEMPTS failed
    attempts and no ok latest attempt is left out (and its game file removed so Sfx skips it)."""
    att = clip["attempts"]
    if clip.get("left_out_by_hand"):
        clip["status"] = "left_out"
    elif not att:
        clip["status"] = "pending"
    elif att[-1].get("verdict") == "ok":
        clip["status"] = "ok"
    elif failed_count(clip) >= MAX_FAILED_ATTEMPTS and att[-1].get("verdict") in ("reroll", "failed"):
        clip["status"] = "left_out"
    else:
        clip["status"] = "generated"
    last = att[-1] if att else {}
    clip["verdict"] = last.get("verdict")
    clip["reason"] = last.get("reason")
    if clip["status"] == "left_out":
        clip.setdefault("left_out_at", now())
        m = man.get(clip["id"])
        if m:
            p = res_to_path(m["file"], out_root)
            if p.exists():
                p.unlink()
                clip.setdefault("notes", []).append(f"{now()} removed {p} (left out)")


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
        att["verdict"], att["reason"] = "ok", ""
    else:
        att["verdict"], att["reason"] = None, None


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
        refresh_clip(c, lg.out_root(), man)
        lg.save()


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


def process_clip(c: dict, att: dict, man_c: dict, out_root: Path) -> dict:
    loop = bool(man_c["loop"])
    out = res_to_path(man_c["file"], out_root)
    want_ext = ".ogg" if loop else ".wav"
    if out.suffix != want_ext:
        return {"verdict": "reroll", "reason": f"manifest file {out.name} should be {want_ext}"}
    ch = 2 if (loop and man_c.get("spatial") == "2d") else 1
    raw = decode(att["raw"], channels=ch)
    if loop:
        y, info = treat_loop(raw)
    else:
        y, info = treat_oneshot(raw, man_c["group"])
    result = {"processed_at": now(), "kind": "loop" if loop else "oneshot", **info}
    if y is None:
        result["measure_untreated"] = measure(trim_silence(raw)[0]) if raw.size else {}
        return result
    out.parent.mkdir(parents=True, exist_ok=True)
    tmp = out.with_name(f".{out.stem}.tmp{out.suffix}")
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
    os.replace(tmp, out)
    result["output"] = str(out)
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
            att = next((x for x in reversed(c["attempts"]) if x.get("generation_id")), None)
            if att is None or not att.get("raw") or not Path(att["raw"]).exists():
                if att is not None and att.get("url"):
                    print(f"{c['id']}: no raw file for attempt {att['n']} (run fetch)")
                n_skip += 1
                continue
            if att.get("process") and not (a.force or a.ids):
                n_skip += 1
                continue
            try:
                res = process_clip(c, att, man[c["id"]], out_root)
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
        att = next((x for x in reversed(c["attempts"]) if x.get("generation_id")), None)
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
        if g in AMBIENCE_NO_THUD:
            n = len(onset_frames(envelope_db(x)))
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
    for s in SURFACES:
        players = [cen[c] for c in by_group.get(f"footstep_{s}", [])]
        if not players:
            continue
        med = float(np.median(players))
        for cid in by_group.get(f"stalker_step_{s}", []):
            put(cid, "player_median_centroid_hz", med)
            if not cen[cid] < med:
                flag(cid, f"stalker step not heavier: centroid {cen[cid]:.0f} Hz >= player {s} median {med:.0f} Hz")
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
                p = Path(okc[cid][1]["process"].get("output") or p)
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
    credits = 0.0
    for lp in a.ledger or sorted(TOOL_DIR.glob("ledger_*.json")):
        d = json.loads(Path(lp).read_text())
        for c in d["clips"]:
            led[c["id"]] = c
            credits += sum(float(x.get("credits") or 0) for x in c["attempts"])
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
    print(f"TOTAL {tot[0]}/{tot[1]} files present; ledger credits recorded: {credits:.1f}")
    if led:
        from collections import Counter
        print("ledger status:", dict(Counter(c["status"] for c in led.values())))
        rr = [f"{c['id']} ({c.get('reason')})" for c in led.values()
              if c["status"] == "generated" and c.get("verdict") == "reroll"]
        if rr:
            print("needs a re-roll:\n  " + "\n  ".join(rr))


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
    print(f"\n{len(fails)} failure(s)")
    return 1 if fails else 0


# ---------------------------------------------------------------------------------------------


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
          "selftest": cmd_selftest}[a.cmd]
    return fn(a) or 0


if __name__ == "__main__":
    sys.exit(main())
