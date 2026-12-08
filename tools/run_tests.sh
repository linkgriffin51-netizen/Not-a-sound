#!/usr/bin/env bash
# Not a Sound - the one command that runs every headless test (tech.md 3.11, 10, 11).
#
#   projects/not-a-sound/tools/run_tests.sh OUT_DIR [NAME]      (run from the repo root, or anywhere)
#
# Runs `--import`, the harness self-test (scenes/test/selftest/: three deliberately broken tests must
# FAIL, a clean one must PASS), then the nine package tests, test_integration, and the playthrough bot
# (test_playthrough_route, test_playthrough_encounters). Each Godot run is wrapped in the shared lock
# and a timeout and gets --fixed-fps 60; test_level also gets `-- --strict` (tech.md 11 step 7) and
# the playthroughs `-- --log-dir=OUT_DIR/playthrough_route` / `OUT_DIR/playthrough_encounters` (their
# sounds.tsv and events.tsv; the encounters one subfolder per case). Each output is saved as
# OUT_DIR/<name>.txt.
# A test passes only if it exits 0, prints "TEST PASS", and its whole output contains none of
# "SCRIPT ERROR", "ERROR:", "Parse Error", "SHADER ERROR", "TEST FAIL" (exit-time leak errors included).
# NAME runs one step only: import, selftest, a test id (foundation, level, integration, ...) or
# test_<id>. Prints one line per step and a final verdict; exits 0 only if every step passed.
# Environment: GODOT (default godot), GODOT_LOCK (the shared lock file), TEST_TIMEOUT (s, default 600).

set -u

usage() {
	echo "usage: $0 OUT_DIR [import|selftest|<test id>]" >&2
	exit 2
}

[ $# -ge 1 ] || usage
OUT_DIR="$1"
ONLY="${2:-}"
ONLY="${ONLY#test_}"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT="$(cd "$SCRIPT_DIR/.." && pwd)"
GODOT="${GODOT:-godot}"
TEST_TIMEOUT="${TEST_TIMEOUT:-600}"
SHARED_LOCK="/tmp/claude-0/s/197205128542/scratchpad/godot.lock"
if [ -z "${GODOT_LOCK:-}" ]; then
	if [ -d "$(dirname "$SHARED_LOCK")" ]; then
		GODOT_LOCK="$SHARED_LOCK"
	else
		GODOT_LOCK="${TMPDIR:-/tmp}/not-a-sound-godot.lock"
	fi
fi

# Package tests in build order, test_integration last (tech.md 11 steps 7-8).
TESTS=(foundation look audio_runtime interactables player gun stalker level ui integration playthrough_route playthrough_encounters)
# Harness self-test: scene name and the outcome it must have.
SELFTESTS=(error_in_run:fail error_in_helper:fail error_in_game_code:fail clean:pass)
FAILURE_PATTERN='SCRIPT ERROR|ERROR:|Parse Error|SHADER ERROR|TEST FAIL'

mkdir -p "$OUT_DIR" || exit 2
OUT_DIR="$(cd "$OUT_DIR" && pwd)"

failed=0
ran=0

# godot_run OUTFILE ARGS... : one Godot run in the shared lock with a timeout; returns its exit code.
godot_run() {
	local out="$1"
	shift
	flock "$GODOT_LOCK" timeout "$TEST_TIMEOUT" "$GODOT" --headless --path "$PROJECT" "$@" >"$out" 2>&1
}

# first_failure OUTFILE : the first line holding a failure string, or nothing.
first_failure() {
	grep -m1 -E "$FAILURE_PATTERN" "$1" | cut -c1-160
}

report() {  # report PASS|FAIL NAME DETAIL
	printf '%-4s  %-28s %s\n' "$1" "$2" "$3"
	ran=$((ran + 1))
	if [ "$1" != "PASS" ]; then
		failed=$((failed + 1))
	fi
}

# judge NAME OUTFILE EXIT SECONDS : the full pass rule.
judge() {
	local name="$1" out="$2" code="$3" secs="$4"
	local why=""
	[ "$code" -eq 0 ] || why="exit $code"
	[ "$code" -eq 124 ] && why="timed out after ${TEST_TIMEOUT}s"
	grep -q "TEST PASS" "$out" || why="${why:+$why; }no TEST PASS"
	local bad
	bad="$(grep -c -E "$FAILURE_PATTERN" "$out")"
	if [ "$bad" -gt 0 ]; then
		why="${why:+$why; }$bad failure line(s), first: $(first_failure "$out")"
	fi
	if [ -z "$why" ]; then
		report PASS "$name" "$(grep -m1 -o 'TEST PASS: .*' "$out" | sed 's/^TEST PASS: //')${secs:+ ${secs}s}"
	else
		report FAIL "$name" "$why  [$out]"
	fi
}

run_import() {
	local out="$OUT_DIR/import.txt"
	godot_run "$out" --import
	local code=$?
	local why=""
	[ "$code" -eq 0 ] || why="exit $code"
	if grep -q -E "$FAILURE_PATTERN" "$out"; then
		why="${why:+$why; }$(first_failure "$out")"
	fi
	if [ -z "$why" ]; then report PASS import "--import"; else report FAIL import "$why  [$out]"; fi
}

run_selftest() {
	local entry name expect out code got
	for entry in "${SELFTESTS[@]}"; do
		name="${entry%%:*}"
		expect="${entry##*:}"
		out="$OUT_DIR/selftest_$name.txt"
		godot_run "$out" --fixed-fps 60 "res://scenes/test/selftest/selftest_$name.tscn"
		code=$?
		if [ "$expect" = "pass" ]; then
			judge "selftest_$name" "$out" "$code" ""
			continue
		fi
		got=""
		[ "$code" -eq 1 ] || got="exit $code (expected 1)"
		grep -q "TEST FAIL" "$out" || got="${got:+$got; }no TEST FAIL line"
		grep -q "TEST PASS" "$out" && got="${got:+$got; }printed TEST PASS"
		if [ -z "$got" ]; then
			report PASS "selftest_$name" "fails as it must: $(grep -m1 'TEST FAIL' "$out" | cut -c1-90)"
		else
			report FAIL "selftest_$name" "the harness let a broken test through: $got  [$out]"
		fi
	done
}

run_test() {
	local id="$1"
	local out="$OUT_DIR/$id.txt"
	local extra=()
	[ "$id" = "level" ] && extra=(-- --strict)
	[ "$id" = "playthrough_route" ] && extra=(-- "--log-dir=$OUT_DIR/playthrough_route")
	[ "$id" = "playthrough_encounters" ] && extra=(-- "--log-dir=$OUT_DIR/playthrough_encounters")
	local start=$SECONDS
	godot_run "$out" --fixed-fps 60 "res://scenes/test/test_$id.tscn" "${extra[@]}"
	local code=$?
	judge "$id" "$out" "$code" "$((SECONDS - start))"
}

known=0
if [ -z "$ONLY" ] || [ "$ONLY" = "import" ]; then
	known=1
	run_import
fi
if [ -n "$ONLY" ] && [ "$ONLY" != "import" ] && [ "$ONLY" != "selftest" ]; then
	# A single test still needs an up-to-date import (new scripts, scenes or assets).
	godot_run "$OUT_DIR/import.txt" --import || report FAIL import "exit $?  [$OUT_DIR/import.txt]"
fi
if [ -z "$ONLY" ] || [ "$ONLY" = "selftest" ]; then
	known=1
	run_selftest
fi
for id in "${TESTS[@]}"; do
	if [ -z "$ONLY" ] || [ "$ONLY" = "$id" ]; then
		known=1
		run_test "$id"
	fi
done
[ "$known" -eq 1 ] || usage

if [ "$failed" -eq 0 ]; then
	echo "VERDICT: PASS ($ran of $ran)"
	exit 0
fi
echo "VERDICT: FAIL ($failed of $ran failed; outputs in $OUT_DIR)"
exit 1
