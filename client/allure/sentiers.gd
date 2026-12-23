class_name SentiersView
extends Node3D
## « Fil » discret qui mène du rivage le plus proche à chaque pierre de chemin
## voisine : un ruban posé sur le sol montré. Fonction de la seed et de la place
## des pierres ; ni règle, ni collision. Créé seulement si l'allure a une
## matière de sentier (Allure.matiere_sentier). Calcul dans un thread.

const PORTEE := 150.0 # distance joueur-pierre où le sentier existe (blocs)
const RIVAGE_MAX := 72 # rayon de recherche du rivage autour de la pierre
const DEPART_RECUL := 2.0 # s'arrête avant le socle

var allure: Allure
var world: World
var player: Node3D
var waystones: Waystones
var _jobs := {} # clé de pierre -> [tâche, travail]
var _faits := {} # clé de pierre -> MeshInstance3D ou null


class Travail:
	var points: PackedVector3Array
	var maillage: ArrayMesh


func _exit_tree() -> void:
	for k: String in _jobs:
		WorkerThreadPool.wait_for_task_completion(_jobs[k][0])
	_jobs.clear()


func is_idle() -> bool:
	return _jobs.is_empty()


func _process(_delta: float) -> void:
	if waystones == null or player == null or not is_instance_valid(player) or not world.is_ready_for_play():
		return
	for k: String in _jobs.keys():
		if WorkerThreadPool.is_task_completed(_jobs[k][0]):
			WorkerThreadPool.wait_for_task_completion(_jobs[k][0])
			var t: Travail = _jobs[k][1]
			_jobs.erase(k)
			_faits[k] = null
			if t.maillage != null:
				var mi := MeshInstance3D.new()
				mi.mesh = t.maillage
				mi.material_override = allure.matiere_sentier()
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				add_child(mi)
				_faits[k] = mi
	for k: String in waystones.stones:
		var s: Waystones.Stone = waystones.stones[k]
		var d := Vector2(s.pos.x - player.global_position.x, s.pos.z - player.global_position.z).length()
		if d < PORTEE and not _faits.has(k) and not _jobs.has(k):
			var t := Travail.new()
			var shape := world.shape
			var large := allure.largeur_sentier()
			var p := Vector3(s.pos) + Vector3(0.5, 0, 0.5)
			_jobs[k] = [WorkerThreadPool.add_task(func() -> void: _calculer(t, shape, p, large)), t]
		elif d > PORTEE * 1.3 and _faits.has(k):
			if _faits[k] != null:
				(_faits[k] as Node).queue_free()
			_faits.erase(k)


static func _calculer(t: Travail, shape: WorldShape, pierre: Vector3, large: float) -> void:
	var depart := AllureOutils.rivage(shape, pierre, RIVAGE_MAX)
	if is_nan(depart.x):
		return
	t.points = AllureOutils.sentier(shape, depart, pierre)
	while t.points.size() > 2 and t.points[-1].distance_to(pierre) < DEPART_RECUL:
		t.points.remove_at(t.points.size() - 1)
	if t.points.size() > 3:
		t.maillage = AllureOutils.ruban(shape, t.points, large)
