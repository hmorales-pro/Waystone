class_name GreatField
extends Node3D
## Les grandes créatures chez un joueur : ce que le serveur en dit (receive_great), et où
## elles sont à l'instant, d'après leur itinéraire et leur horloge (GreatRoute). N'existe
## que si le serveur en a (world_info["great"]). Rien ne s'en dessine encore (étape G3).

var clock := GreatRoute.Clock.new()
## Clé -> {"activity", "route": GreatRoute, "passengers"}.
var beasts := {}


func setup(info: Dictionary) -> void:
	_set_clock(info.get("clock"))
	for state: Variant in info.get("beasts", []):
		if state is Dictionary:
			receive(state)


## Un message : une créature et l'heure, ou l'heure seule.
func receive(state: Dictionary) -> void:
	_set_clock(state.get("clock"))
	var key: Variant = state.get("key")
	if not key is String:
		return
	var route := GreatRoute.from_network(state.get("route"))
	if route == null:
		beasts.erase(key)
		return
	var on: Variant = state.get("passengers")
	beasts[key] = {"activity": GreatRoute.activity_of(state.get("activity")), "route": route, "passengers": on if on is Array else []}


func _set_clock(v: Variant) -> void:
	if v is float or v is int:
		clock.set_target(v)


func _process(delta: float) -> void:
	clock.step(delta)


## Où est `key` en ce moment ; null si elle n'est pas là.
func place(key: String) -> Variant:
	return (beasts[key]["route"] as GreatRoute).transform_at(clock.time) if beasts.has(key) else null
