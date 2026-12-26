extends RefCounted
## Tests des passages, chez le joueur : l'aide, E, « Où aller ? », le sac, ce que le jeu en
## dit ; appelés par tests/run_tests.gd dont ils emploient les outils (`t`). "--only=passage :".

var t: Object


func _init(tests: Object) -> void:
	t = tests


func run() -> void:
	t._test("passage : le bloc a son nom", _test_name)


func _test_name() -> void:
	t.check(Blocks.get_display_name(Blocks.PASSAGE_STONE) == "Pierre de passage", "celui que lit le joueur")
