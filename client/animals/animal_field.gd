class_name AnimalField
extends Node3D
## Les bêtes affichées chez ce joueur (jalon 10), l'hôte compris : créées,
## déplacées et effacées d'après les seuls instantanés du serveur
## (receive_animals_state, AnimalSnapshot). Le client ne calcule jamais les
## troupeaux et n'en décide rien.
##
## Une bête est désignée par son numéro et sa génération : un état d'une
## génération passée (le numéro a été repris) est ignoré ; plus récente, la
## bête d'avant s'efface et une autre apparaît. Aucun message n'annonce une
## arrivée ou un départ : sans état depuis WS.ANIMAL_STALE_SECONDS, elle
## s'efface.

## Une très longue image (chargement, machine lente) ne compte pas pour plus :
## les instantanés attendaient eux aussi, les bêtes ne clignotent pas.
const FRAME_MAX := 2.0 / WS.ANIMAL_SYNC_RATE
## Marge (blocs) entre l'apparition et l'effacement au loin : pas de va-et-vient
## au seuil.
const RANGE_MARGIN := 2.0
## Un sursaut reçu moins de PUFF_ECHO secondes après une bouffée est la réponse
## au même coup : pas de seconde bouffée.
const PUFF_ECHO := 1.5

var world: World
## Faux : pas de bêtes dans cette partie (world_info["animals"]), ou monde pas
## encore reçu : tout instantané est ignoré.
var enabled := false
## Espèces du monde (clés), dans l'ordre de leur rang.
var species: Array[String] = []
## Bêtes connues : numéro -> AnimalView.
var views := {}
## Ciel de ce joueur : la nuit règle la lueur des bêtes qui luisent. Null : jour.
var sky: SkyController
## Réglages de qualité (WS.QUALITY_KEYS, « animal_… ») : distance d'affichage ;
## distance et nombre des bêtes animées en détail ; distance de leurs ombres.
## Tout se mesure de la caméra, qui s'écarte du Passeur en mode photo.
var draw_distance := 0.0
var lod_distance := 0.0
var shadow_distance := 0.0
var near_max := 0
## Paquets lus, ignorés (format inconnu, en retard) et taille du plus grand
## (octets) : F3 et tests.
var packets_received := 0
var packets_ignored := 0
var largest_packet := 0

## Bouffées de poils ou de plumes en cours (AnimalPuff), et combien depuis le
## début (tests).
var puffs: Array[AnimalPuff] = []
var puffs_made := 0

## Bêtes remplacées, qui finissent de s'effacer.
var _leaving: Array[AnimalView] = []
## Bêtes au loin : clé d'espèce -> AnimalFar ; secondes depuis qu'on les a
## replacées.
var _far := {}
var _far_wait := 0.0
var _last_packet := -1
var _silence := 0.0


## Vrai si des bêtes vivent dans cette partie, d'après `info`
## (world_info["animals"] ; absent ou mal formé : non).
static func has_beasts(info: Variant) -> bool:
	return info is Dictionary and (info as Dictionary).get("enabled") == true \
		and (info as Dictionary).get("species") is Array


## `info` : world_info["animals"], vérifié (has_beasts).
func setup(info: Variant, p_world: World) -> void:
	clear()
	world = p_world
	species.clear()
	enabled = has_beasts(info)
	if not enabled:
		return
	for key: Variant in (info as Dictionary)["species"]:
		species.append(str(key))
	apply_quality(VisualSettings.quality())
	if world != null and not world.block_changed.is_connected(_on_block_changed):
		world.block_changed.connect(_on_block_changed)


## Prend les distances du réglage de qualité `level` (WS.QUALITY_LEVELS).
func apply_quality(level: String) -> void:
	var preset: Dictionary = WS.QUALITY_PRESETS[level]
	draw_distance = preset["animal_distance"]
	lod_distance = preset["animal_lod_distance"]
	shadow_distance = preset["animal_shadow_distance"]
	near_max = preset["animal_near_max"]


## Efface tout, tout de suite.
func clear() -> void:
	for id: int in views:
		(views[id] as AnimalView).queue_free()
	for v in _leaving:
		v.queue_free()
	for p in puffs:
		p.queue_free()
	for key: String in _far:
		(_far[key] as AnimalFar).queue_free()
	_far.clear()
	views.clear()
	_leaving.clear()
	puffs.clear()
	_last_packet = -1


## Instantané reçu du serveur.
func receive(data: PackedByteArray) -> void:
	if not enabled:
		return
	var read := AnimalSnapshot.decode(data)
	if read.is_empty() or (_last_packet >= 0 and not AnimalSnapshot.is_newer_packet(read["packet"], _last_packet)):
		packets_ignored += 1
		return
	_last_packet = read["packet"]
	_silence = 0.0
	packets_received += 1
	largest_packet = maxi(largest_packet, data.size())
	for s: AnimalSnapshot.State in read["states"]:
		_show(s)


func _show(s: AnimalSnapshot.State) -> void:
	var v: AnimalView = views.get(s.net_id)
	if v != null and v.generation != s.generation:
		if not AnimalSnapshot.is_newer_generation(s.generation, v.generation):
			return # la bête d'avant, qui dort déjà
		v.leaving = true
		_leaving.append(v)
		v = null
	if v == null:
		v = AnimalView.new()
		v.setup(s.net_id, s.generation, species_key(s.species), world)
		add_child(v)
		views[s.net_id] = v
	v.leaving = false
	var was := v.activity
	v.set_state(s)
	# Frappée par un autre joueur (chez soi, la bouffée part avec le clic).
	if v.activity == AnimalBrain.Activity.STARTLE and was != v.activity and v.since_puff > PUFF_ECHO:
		puff(v)


## Clé de l'espèce de rang `rank` ; hors de la table (pack absent, hôte plus
## récent) : la clé inconnue, dont la silhouette est neutre.
func species_key(rank: int) -> String:
	return species[rank] if rank >= 0 and rank < species.size() else WS.ANIMAL_UNKNOWN_KEY


func _process(delta: float) -> void:
	if not enabled:
		return
	AnimalMesh.set_night(1.0 - sky.daylight if sky != null else 0.0)
	advance(delta)


## Fait avancer l'affichage de `delta` secondes (tests : sans attendre).
func advance(delta: float) -> void:
	var dt := minf(delta, FRAME_MAX)
	_silence += dt
	if _silence > WS.ANIMAL_STALE_SECONDS:
		_last_packet = -1 # plus rien depuis longtemps : le prochain paquet compte
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	for id: int in views.keys():
		var v: AnimalView = views[id]
		v.age += dt
		if v.age > WS.ANIMAL_STALE_SECONDS:
			v.leaving = true
		if not v.advance(dt, _in_range(v, cam)):
			views.erase(id)
			v.queue_free()
	for i in range(_leaving.size() - 1, -1, -1):
		if not _leaving[i].advance(dt, true):
			_leaving[i].queue_free()
			_leaving.remove_at(i)
	_share_detail(dt, cam)
	for i in range(puffs.size() - 1, -1, -1):
		if not puffs[i].advance(dt):
			puffs[i].queue_free()
			puffs.remove_at(i)


## Qui est dessinée en détail : les `near_max` bêtes les plus proches de la
## caméra, à `lod_distance` au plus ; les autres vont ensemble dans AnimalFar.
## Une bête déjà en détail garde un peu d'avance (WS.ANIMAL_LOD_HYSTERESIS).
func _share_detail(delta: float, cam: Camera3D) -> void:
	var close := []
	var changed := false
	var all: Array = views.values()
	all.append_array(_leaving)
	for v: AnimalView in all:
		var d := cam.global_position.distance_to(v.position) if cam != null else 0.0
		var margin := WS.ANIMAL_LOD_HYSTERESIS if v.near else 0.0
		if v.visible and d <= lod_distance + margin:
			close.append([d - margin, v, d])
		elif v.near:
			v.set_near(false)
			changed = true
	if close.size() > near_max:
		close.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for i in close.size():
		var v: AnimalView = close[i][1]
		var near := i < near_max
		if near != v.near:
			v.set_near(near)
			changed = true
		var margin := WS.ANIMAL_LOD_HYSTERESIS if v.shadow else 0.0
		v.set_shadow(near and shadow_distance > 0.0 and close[i][2] <= shadow_distance + margin)
	# Une bête qui passe d'un dessin à l'autre ne manque à aucune image.
	_far_wait += delta
	if changed or _far_wait >= 1.0 / WS.ANIMAL_FAR_UPDATE_RATE:
		_far_wait = 0.0
		_draw_far(all)


func _draw_far(all: Array) -> void:
	var lists := {}
	for key: String in _far:
		lists[key] = []
	for v: AnimalView in all:
		if v.visible and not v.near:
			if not lists.has(v.species_key):
				lists[v.species_key] = []
			(lists[v.species_key] as Array).append(v)
	for key: String in lists:
		if not _far.has(key):
			var far := AnimalFar.new()
			far.setup(Animals.species(key))
			add_child(far)
			_far[key] = far
		(_far[key] as AnimalFar).show_beasts(lists[key])


## Assez près de la caméra pour être dessinée ? (Elle s'écarte du Passeur en
## troisième personne et en mode photo.) Sans caméra : oui.
func _in_range(v: AnimalView, cam: Camera3D) -> bool:
	if cam == null:
		return true
	return cam.global_position.distance_to(v.target) <= draw_distance + (RANGE_MARGIN if v.visible else 0.0)


## Bête affichée de numéro `net_id` et de génération `generation`, ou null.
func view_of(net_id: int, generation: int) -> AnimalView:
	var v: AnimalView = views.get(net_id)
	return v if v != null and v.generation == generation else null


## Bête la plus proche le long du rayon (`dir` unitaire), à `length` blocs au
## plus : {"view": AnimalView, "distance": blocs}, ou {}. Là où on la voit :
## le serveur, lui, mesure la portée jusqu'à sa vraie place.
func ray_hit(origin: Vector3, dir: Vector3, length: float) -> Dictionary:
	var best := {}
	var nearest := length
	for id: int in views:
		var v: AnimalView = views[id]
		if not v.can_be_aimed():
			continue
		var size: Vector3 = v.def["size"]
		# Trop loin pour être touchée, quel que soit son cap.
		if origin.distance_to(v.position) > nearest + size.length():
			continue
		var d := AnimalAim.ray_distance(origin, dir, v.position + Vector3.UP * Animals.body_lift(v.def), v.rotation.y, size)
		if d <= nearest:
			nearest = d
			best = {"view": v, "distance": d}
	return best


## Petite bouffée de poils ou de plumes, aux couleurs de son pelage, quand on
## la frappe : rien d'autre, ni rouge, ni secousse.
func puff(v: AnimalView) -> void:
	v.since_puff = 0.0
	if not v.visible:
		return
	var p := AnimalPuff.new()
	p.setup(v.def, puffs_made)
	add_child(p)
	p.position = v.position + Vector3.UP * Animals.body_lift(v.def)
	p.rotation.y = v.rotation.y
	puffs.append(p)
	puffs_made += 1


## Bêtes dessinées en ce moment (F3).
func drawn_count() -> int:
	var n := 0
	for id: int in views:
		n += int((views[id] as AnimalView).visible)
	return n


## Bêtes dessinées en détail, pièce par pièce.
func near_count() -> int:
	var n := 0
	for id: int in views:
		n += int((views[id] as AnimalView).near)
	return n


## Ligne de l'écran F3.
func debug_text() -> String:
	if not enabled:
		return "Bêtes : aucune dans cette partie"
	return "Bêtes : %d dessinées (%d en détail) sur %d reçues (%d paquets, au plus %d octets)" % [
		drawn_count(), near_count(), views.size(), packets_received, largest_packet]


func _on_block_changed(pos: Vector3i, _block_id: int) -> void:
	for id: int in views:
		var v: AnimalView = views[id]
		if absf(v.position.x - pos.x) <= WS.ANIMAL_FOOT_PROBE and absf(v.position.z - pos.z) <= WS.ANIMAL_FOOT_PROBE:
			v.forget_ground()
