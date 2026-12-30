extends "res://tests/great_tests.gd"
## Tests de ce que l'on vit sur le dos de la tortue-île (docs/plan_creatures.md §9, étape G6) :
## être porté, sauter, tomber, y revenir. "--only=tortue-île".


func run() -> void:
	t._test("tortue-île : sur son dos, un numéro à elle", _test_number)


## raft_id de qui est sur elle : jamais celui d'un radeau, ni personne à bord (0), ni -1.
func _test_number() -> void:
	var vehicles := VehicleManager.new(null)
	t.check(WS.ABOARD_TURTLE == -2 and vehicles.get_raft(WS.ABOARD_TURTLE) == null, "aucun radeau n'a ce numéro")
	t.check(vehicles._next_id > 0, "et les leurs commencent à un")
