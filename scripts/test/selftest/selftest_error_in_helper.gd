extends TestCase
## Harness self-test (not a real test; run by tools/run_tests.sh, which expects it to FAIL with exit 1):
## a script error inside an awaited helper, after the helper's first await. GDScript abandons the helper
## and run() carries on to its end, so only the log guard can see it.

var _missing: Node = null


func run() -> bool:
	check(true, "selftest: a check before the helper")
	await _helper()
	check(true, "selftest: a check after the helper")
	return true


func _helper() -> void:
	await wait_frames(2)
	_missing.get_name()  # deliberate script error: the helper is abandoned here
	check(true, "selftest: never reached")
