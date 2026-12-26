extends RefCounted
## Tests des passages, à l'image : la vasque, ses barques, le voile, la carte ; appelés par
## tests/run_tests.gd dont ils emploient les outils (`t`). "--only=passage :".

var t: Object


func _init(tests: Object) -> void:
	t = tests


func run() -> void:
	t._test("passage : jamais à bord d'un radeau", _test_ashore)


func _test_ashore() -> void:
	t.check(not Blocks.goes_aboard(Blocks.PASSAGE_STONE), "elle appartient à un lieu")
