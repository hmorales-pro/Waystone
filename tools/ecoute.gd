extends SceneTree
## Les sons à écouter, en .wav, sans haut-parleur :
##   godot --headless --path . -s tools/ecoute.gd -- --out=DOSSIER --un-par-un
## chaque son du catalogue, l'un après l'autre par famille, au niveau du jeu, et
## `<famille>.txt` : à quelle seconde commence chacun ;
##   godot --headless --path . -s tools/ecoute.gd -- --son=oui --out=DOSSIER --scene=matin
## (matin, feu, pierre, bois, geant) le vrai jeu, joué et enregistré à la sortie du mélange,
## en temps réel. `<scène>.txt` dit ce qu'on y entend, et quand.

const GRAINE := 183137
const NOM := "__ecoute"
const PIERRE := Vector3i(792, 71, 1072)
const FEU := Vector2i(774, 1113)
const RATE := 32000
## Entre deux sons ; durée d'écoute d'une boucle.
const BLANC := 0.55
const BOUCLE := 5.0
const FAMILLES := {
	"1_pas": ["step."], "2_blocs_et_arbres": ["break.", "place.", "tree."], "3_eau_gestes_radeau": ["water.", "body.", "raft."],
	"4_air_du_pays": ["bed.", "air."], "5_pierres": ["stone."], "6_betes_et_boutons": ["voice.", "rustle.", "giant.", "ui."]}

var out := ""
var game: Node
var player: Player
var server: GameServer
var world: World
var _record: AudioEffectRecord
var _debut := 0


func _initialize() -> void:
	var scene := ""
	var fiches := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
		elif a.begins_with("--scene="):
			scene = a.trim_prefix("--scene=")
		elif a == "--un-par-un":
			fiches = true
	if out.is_empty() or not fiches and not has_method("_scene_" + scene):
		push_error("--out=DOSSIER, puis --un-par-un ou --scene=matin|feu|pierre|bois|geant")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(out)
	if fiches:
		_un_par_un()
	else:
		_jouer.call_deferred(scene)


func _un_par_un() -> void:
	SoundSynth.prepare()
	for f: String in FAMILLES:
		var mix := PackedFloat32Array()
		var lignes: Array[String] = []
		mix.resize(RATE / 2)
		for debut: String in FAMILLES[f]:
			for key: String in SoundCatalog.shared().family(debut):
				var def: Dictionary = SoundCatalog.shared().sounds[key]
				lignes.append("%.2f\t%s\t%s" % [mix.size() / float(RATE), key.trim_prefix(SoundCatalog.PREFIX), def["title"]])
				if def["loop"] > 0.0:
					_verse(mix, SoundSynth.render(def, key, 0), def, BOUCLE)
				else:
					for v in mini(def["variants"], 3): # trois variantes : on juge aussi la répétition
						_verse(mix, SoundSynth.render(def, key, v), def, 0.0)
				mix.resize(mix.size() + int(RATE * BLANC))
		_ecrire(f, mix)
		_noter(f, lignes)
	quit()


## Ajoute un son à la suite, à son niveau du jeu ; une boucle, `duree` secondes en fondu.
func _verse(mix: PackedFloat32Array, s: PackedFloat32Array, def: Dictionary, duree: float) -> void:
	var gain: float = db_to_linear(def["peak"])
	var pas: float = def["rate"] / float(RATE)
	var n := int(duree * RATE) if duree > 0.0 else int(s.size() / pas)
	var from := mix.size()
	mix.resize(from + n + int(RATE * 0.12))
	for i in n:
		var x := i * pas
		var a := int(x)
		var y := lerpf(s[a % s.size()], s[(a + 1) % s.size()] if duree > 0.0 or a + 1 < s.size() else 0.0, x - a)
		var t := i / float(RATE)
		mix[from + i] = y * gain * (minf(minf(t, duree - t) / 0.5, 1.0) if duree > 0.0 else 1.0)


func _ecrire(nom: String, mix: PackedFloat32Array) -> void:
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = SoundSynth.to_bytes(mix)
	w.save_to_wav(out.path_join(nom + ".wav"))


func _noter(nom: String, lignes: Array[String]) -> void:
	var f := FileAccess.open(out.path_join(nom + ".txt"), FileAccess.WRITE)
	f.store_string("\n".join(lignes) + "\n")


# --- Le vrai jeu -------------------------------------------------------------------

func _jouer(scene: String) -> void:
	Engine.max_fps = 60
	seed(7)
	var session: Node = root.get_node("Session")
	session.profile = NOM
	session._nickname = "Écoute"
	_vider(ProjectSettings.globalize_path("user://saves/" + NOM + scene))
	session.start_solo(NOM + scene, GiantTrial.SEED if scene == "geant" else GRAINE, WS.RULES_DEFAULT, false, {WS.RULE_GREAT_BEASTS: scene == "geant"})
	game = load("res://scenes/game.tscn").instantiate()
	root.add_child(game)
	while game.local_player == null:
		await process_frame
	player = game.local_player
	server = game.server
	world = game.world
	while player.waiting_for_terrain or not SoundBank.is_ready():
		await process_frame
	print("BANQUE ", SoundBank.ready_ms, " ms, gardée : ", SoundBank.from_cache)
	player.camera_rig.set_preferred(CameraRig.Mode.FIRST)
	_record = AudioEffectRecord.new()
	_record.format = AudioStreamWAV.FORMAT_16_BITS
	AudioServer.add_bus_effect(0, _record)
	await call("_scene_" + scene)
	_record.set_recording_active(false)
	_record.get_recording().save_to_wav(out.path_join(scene + ".wav"))
	var lignes: Array[String] = []
	for h: Array in game.sounds.field.heard:
		if h[2] >= _debut:
			lignes.append("%.1f\t%s" % [(h[2] - _debut) / 1000.0, h[0]])
	for b: SoundField.Nappe in game.sounds.field.beds:
		lignes.append("fin\t%s %.2f" % [b.key, b.shown])
	_noter(scene, lignes)
	print("IMAGES/S ", Engine.get_frames_per_second(), " voix ", game.sounds.field.voices_in_use())
	game.free()
	_vider(ProjectSettings.globalize_path("user://saves/" + NOM + scene))
	quit()


func _sol(x: float, z: float) -> Vector3:
	var h := float(world.shape.surface_height(floori(x), floori(z)))
	var y := world.shown_floor(x, z, h + 1.5)
	return Vector3(x, maxf(h if is_nan(y) else y, WS.SEA_LEVEL - 1.0) + 0.1, z)


## Pose le Passeur là, à cette heure, et attend que le pays y soit.
func _poser(p: Vector3, heure: float) -> void:
	server.world_time = 1.0 + heure
	player.flying = true
	_placer(p)
	for i in 20:
		await physics_frame
	while not world.is_area_meshed(AABB(p - Vector3(20, 10, 20), Vector3(40, 24, 40))) or world.relief != null and not world.relief.is_idle():
		_placer(p)
		await process_frame
	_placer(p)
	player.flying = false


func _placer(p: Vector3) -> void:
	player.global_position = p
	player.velocity = Vector3.ZERO
	var sp: ServerPlayer = server.get_player(WS.SERVER_PEER_ID)
	sp.position = p
	sp.start_tracking(Time.get_ticks_msec())


func _enregistrer() -> void:
	await attendre(3.0) # les nappes ont fini de monter
	_record.set_recording_active(true)
	_debut = Time.get_ticks_msec()


func attendre(s: float) -> void:
	await create_timer(s).timeout


func _vers(p: Vector3) -> void:
	var d := p - player.global_position
	player.rotation.y = atan2(-d.x, -d.z)


## Marche jusqu'à (x, z), `most` secondes au plus.
func _aller(x: float, z: float, most := 12.0, court := false) -> void:
	var fin := Time.get_ticks_msec() + most * 1000.0
	Input.action_press("move_forward")
	if court:
		Input.action_press("sprint")
	while Time.get_ticks_msec() < fin and Vector2(player.global_position.x - x, player.global_position.z - z).length() > 0.7:
		_vers(Vector3(x, 0, z))
		await physics_frame
	Input.action_release("move_forward")
	Input.action_release("sprint")


## Une matinée au bord de l'eau : du pré à la grève, un bain, et l'on ressort.
func _scene_matin() -> void:
	await _poser(_sol(806.0, 1090.0), 0.29)
	await _enregistrer()
	await attendre(5.0)
	await _aller(822.0, 1095.0, 9.0)
	await attendre(6.0)
	await _aller(836.0, 1099.0, 9.0)
	await attendre(2.0)
	await _aller(822.0, 1095.0, 12.0)
	await attendre(9.0)


## Une nuit près du feu : on sort de la cabane, on s'assied, on remet une planche.
func _scene_feu() -> void:
	var o := Vector3i(766, 70, 1103)
	await _poser(Vector3(o) + Vector3(3.5, 3.0, 9.0), 0.95)
	for x in 7:
		for z in 7:
			for y in range(0, 5):
				world.apply_block_change(o + Vector3i(x, y, z), Blocks.AIR)
			world.apply_block_change(o + Vector3i(x, -1, z), Blocks.PLANKS)
			world.apply_block_change(o + Vector3i(x, 3, z), Blocks.PLANKS)
	var feu := Vector3i(FEU.x, world.shape.surface_height(FEU.x, FEU.y), FEU.y)
	world.apply_block_change(feu, Blocks.CAMPFIRE)
	await _poser(Vector3(o) + Vector3(2.0, 0.1, 2.0), 0.95)
	await _enregistrer()
	await attendre(3.0)
	await _aller(o.x + 4.5, o.z + 6.0, 4.0)
	await _aller(FEU.x - 1.5, FEU.y - 0.5, 7.0)
	_vers(Vector3(feu))
	player.emote("waystone:sit")
	await attendre(30.0)


## Une pierre endormie, l'offrande, et son chant.
func _scene_pierre() -> void:
	var s: Waystones.Stone = null
	for key: String in server.waystone_keeper.state.stones:
		var t: Waystones.Stone = server.waystone_keeper.state.stones[key]
		if s == null or t.pos.distance_squared_to(PIERRE) < s.pos.distance_squared_to(PIERRE):
			s = t
	var p := s.top()
	await _poser(_sol(p.x + 9.5, p.z + 4.5), 0.74)
	server.get_player(WS.SERVER_PEER_ID).inventory.add(Waystones.offering_id(s), s.amount)
	await _enregistrer()
	await attendre(3.0)
	await _aller(p.x + 2.8, p.z + 0.9, 7.0)
	_vers(Vector3(p) + Vector3(0.5, 0, 0.5))
	await attendre(3.0)
	print("OFFRANDE ", s.key, " ", s.biome, " « ", server.handle_offer(WS.SERVER_PEER_ID, p), " »")
	await attendre(26.0)


## Au travail : abattre un arbre, creuser, poser.
func _scene_bois() -> void:
	var arbre := Vector4i.ZERO
	for r in 14:
		for cx in range(-r, r + 1):
			for cz in range(-r, r + 1):
				var c := Vector2i(WorldFeatures.cell_of(790, WS.TREE_CELL) + cx, WorldFeatures.cell_of(1085, WS.TREE_CELL) + cz)
				var a := WorldFeatures.tree_cell(world.shape, c.x, c.y)
				if arbre.w == 0 and a.w - a.z >= 5:
					arbre = a
	await _poser(_sol(arbre.x + 2.2, arbre.y + 0.5), 0.45)
	_vers(Vector3(arbre.x + 0.5, 0, arbre.y + 0.5))
	await _enregistrer()
	await attendre(2.0)
	for i in 30:
		if game.sounds.field.keys_heard("tree.fall").size() > 0:
			break
		server.handle_break(WS.SERVER_PEER_ID, Vector3i(arbre.x, arbre.z + 1, arbre.y))
		await attendre(0.55)
	await attendre(4.5)
	var sp: ServerPlayer = server.get_player(WS.SERVER_PEER_ID)
	for id: int in [Blocks.PLANKS, Blocks.STONE, Blocks.GLASS]:
		sp.inventory.add(id, 9)
	var la := Vector3i(player.global_position.floor()) + Vector3i(2, 0, 0)
	for z in range(-1, 2):
		var y := world.shape.surface_height(la.x, la.z + z) - 1
		for d in 2:
			print("CREUSER « ", server.handle_break(WS.SERVER_PEER_ID, Vector3i(la.x, y - d, la.z + z)), " »")
			await attendre(0.5)
	await attendre(1.0)
	var base := world.shape.surface_height(la.x, la.z - 1)
	for i in 6:
		print("POSER « ", server.handle_place(WS.SERVER_PEER_ID, Vector3i(la.x, base - 2 + i % 4, la.z - 1 + i / 4), [Blocks.STONE, Blocks.STONE, Blocks.PLANKS, Blocks.GLASS][i % 4]), " »")
		await attendre(0.6)
	await attendre(3.0)


## Une nuit en forêt : le géant de mousse approche, s'arrête, se penche, et s'assied à l'aube.
func _scene_geant() -> void:
	var keeper := server.great_keeper
	while keeper.status == GreatKeeper.Status.SEARCHING:
		await process_frame
	await _poser(GiantNight.clearing(world.shape, server.spawn_point) + Vector3.UP * 0.3, WS.GREAT_GIANT_FROM + 0.01)
	while keeper.giant.walk == null:
		await process_frame
	await attendre(2.0)
	# Sur son chemin, un peu de côté, à trente blocs devant lui.
	var w := keeper.giant.walk
	var i := mini(w.moment(keeper.clock).step + 6, w.points.size() - 1)
	var ahead := (w.points[i] - w.points[i - 1]).slide(Vector3.UP).normalized()
	var la := w.points[i] + ahead.cross(Vector3.UP) * 4.0
	await _poser(_sol(la.x, la.z), WS.GREAT_GIANT_FROM + 0.02)
	_vers(w.points[i - 5])
	await _enregistrer()
	var fin := Time.get_ticks_msec() + 90000
	while keeper.giant.walk.moment(keeper.clock).waiting < 9.0 and Time.get_ticks_msec() < fin:
		print("GÉANT à %.0f blocs, au pas %d" % [w.body(w.moment(keeper.clock)).origin.distance_to(player.global_position), w.moment(keeper.clock).step])
		await attendre(3.0)
		w = keeper.giant.walk
	server.set_world_time(floorf(server.world_time) + 1.0 + WS.GREAT_GIANT_SIT)
	w.halts[w.moment(keeper.clock).step] = w.moment(keeper.clock).waiting + GiantWalk.BOW # il se redresse
	w.count()
	keeper.giant._show()
	fin = Time.get_ticks_msec() + 90000
	while not (keeper.giant.walk.moment(keeper.clock).over and keeper.giant.walk.moment(keeper.clock).waiting > 8.0) and Time.get_ticks_msec() < fin:
		await attendre(1.0)


func _vider(d: String) -> void:
	if not DirAccess.dir_exists_absolute(d):
		return
	for f in DirAccess.get_files_at(d):
		DirAccess.remove_absolute(d.path_join(f))
	for s in DirAccess.get_directories_at(d):
		_vider(d.path_join(s))
	DirAccess.remove_absolute(d)
