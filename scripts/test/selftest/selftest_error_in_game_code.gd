extends TestCase
## Harness self-test (not a real test; run by tools/run_tests.sh, which expects it to FAIL with exit 1):
## a script error in "game code" the test drives (a method of another node, called without await).
## The called method is abandoned, returns its default and the test goes on.


## Stands in for a game script with a bug.
class BrokenDoor:
	extends Node

	var _hinge: Node = null

	func open() -> bool:
		_hinge.get_name()  # deliberate script error
		return true


func run() -> bool:
	var door: BrokenDoor = BrokenDoor.new()
	add_child(door)
	await wait_frames(1)
	door.open()
	check(true, "selftest: a check after the call")
	return true
