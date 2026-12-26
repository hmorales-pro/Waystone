extends RefCounted
## Tests des passages (docs/plan_jalon11.md §4.2) : où l'on tient debout, d'où l'on part, où
## l'on arrive, les refus du serveur, ce qui se garde ; appelés par tests/run_tests.gd dont
## ils emploient les outils (`t`). "--only=passage :".

var t: Object


func _init(tests: Object) -> void:
	t = tests


func run() -> void:
	t._test("passage : une seconde entre deux déplacements", _test_rest)


func _test_rest() -> void:
	t.check(WS.MOVE_REST > 0.0 and WS.MOVE_REST < WS.BODY_TELEPORT_GRACE, "plus courte que l'attente du premier rapport")
