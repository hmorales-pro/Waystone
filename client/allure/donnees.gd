class_name AllureDonnees
extends Node
## Tient à jour ce que les shaders d'une allure reçoivent (voir
## commun.gdshaderinc) : vent, heure, soleil, joueur, pierres de chemin les plus
## proches et leur éveil. Affichage seulement.

const PIERRES := 4
## Secondes que met le pays à s'éveiller autour d'une pierre rallumée.
const EVEIL_SECONDES := 9.0
## Heure figée (outils de capture) : phase du vent imposée, ou -1.
var vent_fige := -1.0

var world: World
var sky: SkyController
var waystones: Waystones
var player: Node3D
var allure: Allure
## Éveil affiché par clé de pierre (0 à 1).
var _eveil := {}
var _phase := 0.0
var _sens := Vector2.ZERO # du vent, à l'image d'avant
var _lieu := Vector2.ZERO # allure_vent_lieu.xy
var _chemin := Vector2.ZERO # allure_vent_lieu.zw


func _process(delta: float) -> void:
	_vent(delta)
	if sky != null:
		var t := sky.time
		RenderingServer.global_shader_parameter_set("allure_heure", Vector4(fposmod(t, 1.0), sky.daylight,
			DayCycle.night_factor(t), DayCycle.dusk_weight(t)))
		var up := sky.sun == null or sky.sun.visible
		var d := DayCycle.sun_direction(t) if up else DayCycle.moon_direction(t)
		RenderingServer.global_shader_parameter_set("allure_soleil", Vector4(d.x, d.y, d.z, DayCycle.sun_energy(t)))
	var at := Vector3.ZERO
	if player != null and is_instance_valid(player):
		at = player.global_position
		RenderingServer.global_shader_parameter_set("allure_joueur", Vector4(at.x, at.y, at.z, 1.0))
	_pierres(at, delta)
	if allure != null:
		allure.chaque_image(delta)


## Le vent du monde (Wind.at), celui qui pousse aussi les voiles.
func _vent(delta: float) -> void:
	if allure == null:
		return
	if world != null and world.shape != null and sky != null:
		allure.vent = Wind.at(world.shape.world_seed, sky.time)
	var force := allure.force_vent() * allure.vent.length() / Wind.MEAN_FORCE
	var sens := allure.vent.normalized()
	var pas := delta * (0.6 + force)
	_phase += pas
	_chemin += sens * pas
	# Quand il tourne, ce qui traverse le pays tourne autour du joueur, pas autour de
	# l'origine du monde (al_long, al_travers).
	if _sens != Vector2.ZERO and player != null and is_instance_valid(player):
		var ici := Vector2(player.global_position.x, player.global_position.z)
		var tourne := sens - _sens
		_lieu -= Vector2(ici.dot(tourne), ici.dot(Vector2(-tourne.y, tourne.x)))
	_sens = sens
	var fige := vent_fige >= 0.0
	RenderingServer.global_shader_parameter_set("allure_vent", Vector4(sens.x, sens.y, force, vent_fige if fige else _phase))
	var chemin := sens * vent_fige if fige else _chemin
	var lieu := Vector2.ZERO if fige else _lieu
	RenderingServer.global_shader_parameter_set("allure_vent_lieu", Vector4(lieu.x, lieu.y, chemin.x, chemin.y))


func _pierres(at: Vector3, delta: float) -> void:
	var liste: Array[Vector4] = []
	if waystones != null:
		for key: String in waystones.stones:
			var s: Waystones.Stone = waystones.stones[key]
			var e := 1.0 if s.lit else 0.0
			if s.lit and _eveil.has(key):
				e = minf(1.0, float(_eveil[key]) + delta / EVEIL_SECONDES)
			_eveil[key] = e
			liste.append(Vector4(s.pos.x + 0.5, s.pos.y, s.pos.z + 0.5, e))
		if waystones.mother != null and waystones.mother.placed:
			var p := waystones.mother.pos
			liste.append(Vector4(p.x + 0.5, p.y, p.z + 0.5, 1.0 if waystones.mother.lit else 0.0))
	liste.sort_custom(func(a: Vector4, b: Vector4) -> bool:
		return Vector2(a.x - at.x, a.z - at.z).length_squared() < Vector2(b.x - at.x, b.z - at.z).length_squared())
	for i in PIERRES:
		RenderingServer.global_shader_parameter_set("allure_pierre_%d" % i,
			liste[i] if i < liste.size() else Vector4(0, 0, 0, -1))


## Éveille d'un coup toutes les pierres rallumées (captures).
func eveiller() -> void:
	for key: String in _eveil:
		_eveil[key] = 1.0
