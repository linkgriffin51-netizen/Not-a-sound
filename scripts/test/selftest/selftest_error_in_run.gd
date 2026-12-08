extends TestCase
## Harness self-test (not a real test; run by tools/run_tests.sh, which expects it to FAIL with exit 1):
## a script error in run() itself, after some passing checks. The old harness printed TEST PASS here.

var _missing: Node = null


func run() -> bool:
	check(true, "selftest: a check before the error")
	await wait_frames(2)
	_missing.get_name()  # deliberate script error: run() is abandoned here
	check(true, "selftest: never reached")
	return true
