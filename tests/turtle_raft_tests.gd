extends "res://tests/great_tests.gd"
## Tests des radeaux près de la tortue-île (docs/plan_creatures.md §9, étape G6) : s'arrêter
## contre elle, être poussé, mouiller, l'appeler de son dos. "--only=tortue-île".


func run() -> void:
	t._test("tortue-île : les radeaux sans elle", _test_without)


func _test_without() -> void:
	var vehicles := VehicleManager.new(null)
	t.check(vehicles.island.is_empty() and vehicles.stuck.is_empty() and vehicles.pushed.is_empty() and vehicles.island_is_clear(), "personne à éviter, personne à écarter")
