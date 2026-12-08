extends TestCase
## Harness self-test (not a real test; run by tools/run_tests.sh, which expects it to PASS with exit 0):
## a clean run with an awaited helper and warnings (push_warning is not a failure) passes.


func run() -> bool:
	check(true, "selftest: a check")
	check_eq(await _helper(), 3, "selftest: the helper returns")
	push_warning("selftest: an expected warning")
	check_near(0.5, 0.5, 0.001, "selftest: check_near")
	return true


func _helper() -> int:
	await wait_frames(2)
	return 3
