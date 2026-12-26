class_name VeinTrial
extends Node
## Essai du filon : `tools/jouer.sh --essai-filon` ouvre, sans passer par le
## menu, un monde d'essai neuf (jamais un monde déjà là) où un filon commence
## près de l'arrivée, et tient un petit journal en clair dans LOG_FILE. Le journal
## reste sur cet ordinateur : rien ne l'envoie. Sans l'option, ce nœud n'existe
## pas et rien n'est écrit.
##
## - `--essai-filon` : arrivée ordinaire ; à chaque lancement, le monde suivant de
##   WS.VEIN_TRIAL_SEEDS (rejouer le même monde n'apprend rien) ;
## - `--essai-filon=marais` (REGIONS) : déposé près du filon d'une pierre de cette
##   contrée ;
## - `--essai-filon=1234` : cette graine.
##
## Solo seulement : le serveur est dans ce programme, et c'est lui qui révèle la
## pierre et pose le joueur.

const OPTION := "--essai-filon"
const LOG_FILE := "user://essai_filon.txt"
const WORLD_NAME := "Essai du filon %d"
const WORLD_PREFIX := "Essai du filon "
const NOTICE := "Monde d'essai. Tes recherches sont notées dans un fichier de cet ordinateur, et nulle part ailleurs."
const REGIONS := {
	"foret": Biomes.FOREST, "forêt": Biomes.FOREST, "plaine": Biomes.PLAINS, "marais": Biomes.MARSH,
	"montagne": Biomes.MOUNTAINS, "plage": Biomes.BEACH,
}
const FORM_NAMES: Array[String] = ["veine à sept brins", "veine à cinq brins", "veine à trois brins"]
## Un pas plus long (blocs) est un repositionnement, pas de la marche.
const STEP_MAX := 8.0

## Numéro de l'essai en cours, 0 sans essai ; contrée demandée (-1 : arrivée
## ordinaire).
static var number := 0
static var biome := -1
static var _launched := false

var game: Node
## Secondes depuis l'ouverture, à l'horloge de l'ordinateur (une image très lente
## ne fait pas perdre de temps au journal).
var _clock := 0.0
var _since := Time.get_ticks_msec()
var _walked := 0.0
var _last := Vector3.INF
## Pierre cherchée : clé -> {time, walked, rocks, helps} au début de sa recherche.
var _searches := {}


## Valeur de l'option dans `args` ; null si elle n'y est pas. L'essai des passages
## (PassageTrial) lit la sienne ici.
static func option_of(args: PackedStringArray, option := OPTION) -> Variant:
	for arg in args:
		if arg == option:
			return ""
		if arg.begins_with(option + "="):
			return arg.trim_prefix(option + "=").strip_edges().to_lower()
	return null


## Vrai si `world_name` est un monde d'essai : le menu ne le propose pas à la place
## du vrai monde du joueur.
static func is_trial(world_name: String, prefix := WORLD_PREFIX) -> bool:
	return world_name.begins_with(prefix) and world_name.trim_prefix(prefix).is_valid_int()


## Prépare l'essai demandé au lancement (une seule fois : revenu au menu, on y
## reste) dans `session`, l'autoload. Vrai si la partie est à ouvrir.
static func launch(session: Object, args := OS.get_cmdline_user_args()) -> bool:
	var asked: Variant = option_of(args)
	if asked == null or _launched:
		return false
	_launched = true
	number = 1 # le premier essai pas encore joué
	while WorldSave.exists(WORLD_NAME % number):
		number += 1
	biome = REGIONS.get(asked, -1)
	var seed_value: int = WS.VEIN_TRIAL_SEEDS[(number - 1) % WS.VEIN_TRIAL_SEEDS.size()]
	if str(asked).is_valid_int():
		seed_value = str(asked).to_int()
	elif asked != "" and biome < 0:
		push_warning("%s=%s : contrée inconnue, arrivée ordinaire" % [OPTION, asked])
	keep_nickname(session)
	return session.start_solo(WORLD_NAME % number, seed_value) == OK


## Écrit le pseudo dans le profil de `session`, comme le menu par où l'essai ne passe pas : tiré
## au hasard à chaque lancement, le monde d'essai rouvert ne serait plus à ce joueur.
static func keep_nickname(session: Object) -> void:
	session.set_nickname(session.get_nickname())


func _exit_tree() -> void:
	if number > 0:
		_write("Fin de l'essai : rochers lus : %d, blocs marchés : %d." % [_rocks_read(), roundi(_walked)])
	number = 0


## À la première apparition du joueur : le dépose si une contrée est demandée,
## et ouvre le journal.
func begin() -> void:
	var keeper: WaystoneKeeper = game.server.waystone_keeper
	var file_line := "\n=== %s — %s, graine %d ===" % [WORLD_NAME % number,
		Time.get_datetime_string_from_system(false, true), game.world.shape.world_seed]
	_append(file_line)
	if keeper == null or not keeper.is_active():
		_write("Ce monde n'a pas de pierre de chemin.")
		return
	if biome >= 0:
		_drop_near(keeper)
	for key: String in keeper.state.stones:
		if (keeper.state.stones[key] as Waystones.Stone).revealed:
			_open_search(key)
	game.waystone_received.connect(_on_waystone)
	game.hud.notify(NOTICE)


## Révèle la pierre de la contrée demandée la plus proche, et pose le joueur à
## WS.VEIN_TRIAL_DISTANCE blocs du début de son filon, du côté opposé à elle,
## tourné vers ce début (son cercle est sur la carte) : ailleurs, un autre filon
## peut se voir avant le sien.
func _drop_near(keeper: WaystoneKeeper) -> void:
	var p: ServerPlayer = game.server.players.get(multiplayer.get_unique_id())
	var region := WaystoneSites.biome_key(biome)
	var best: Waystones.Stone = null
	for key: String in keeper.state.stones:
		var s: Waystones.Stone = keeper.state.stones[key]
		if s.biome == region and not keeper.state.veins.get(key, []).is_empty() and (best == null
				or p.position.distance_to(Vector3(s.pos)) < p.position.distance_to(Vector3(best.pos))):
			best = s
	if p == null or best == null:
		_write("Aucune pierre dans la contrée demandée : arrivée ordinaire.")
		return
	keeper.reveal(best, Vector2i(floori(p.position.x), floori(p.position.z)))
	if best.lead == null:
		return
	game.server._move_player_to(p, drop_point(game.world.shape, best.lead, best.pos))
	game.receive_teleport.rpc_id(p.peer_id, p.position, 0, Vector3.ZERO)
	if game.local_player != null:
		game.local_player.rotation.y = atan2(p.position.x - best.lead.x - 0.5, p.position.z - best.lead.z - 0.5)
	_last = Vector3.INF


## Place à pied sec à WS.VEIN_TRIAL_DISTANCE blocs de `start`, le plus à l'opposé
## de `stone` possible ; de préférence une d'où ce rocher se voit, jusqu'à un quart
## de tour de là.
static func drop_point(shape: WorldShape, start: Vector3i, stone: Vector3i) -> Vector3:
	var best := Vector3.INF
	var away := Vector2(start.x - stone.x, start.z - stone.z).angle()
	for k in 32:
		var turn := (k + 1) / 2 * (1 if k % 2 == 1 else -1) * TAU / 32.0
		var at := Vector2(start.x, start.z) + Vector2.from_angle(away + turn) * WS.VEIN_TRIAL_DISTANCE
		var x := floori(at.x)
		var z := floori(at.y)
		var h := shape.surface_height(x, z)
		if WorldShape.is_inside(x, z) and h > WS.SEA_LEVEL + 1 \
				and WorldFeatures.tree_span(shape, x, z, h) == WorldFeatures.EMPTY_TREE:
			var place := Vector3(x + 0.5, h + 1.0, z + 0.5)
			if k <= 16 and in_sight(shape, place, start):
				return place
			if best == Vector3.INF:
				best = place
	return best if best != Vector3.INF else Vector3(start.x + 0.5, start.y + 4.0, start.z + 0.5)


## Vrai si, debout en `at`, rien du monde d'origine (relief, arbres) ne cache le
## rocher posé en `start`.
static func in_sight(shape: WorldShape, at: Vector3, start: Vector3i) -> bool:
	var eye := at + Vector3.UP * (WS.PLAYER_EYE_HEIGHT - 1.0)
	var goal := Vector3(start) + Vector3(0.5, 1.0, 0.5)
	var steps := ceili(eye.distance_to(goal))
	for i in range(1, steps - 2): # tout contre lui, son propre sol
		var p := eye.lerp(goal, float(i) / steps)
		var x := floori(p.x)
		var z := floori(p.z)
		var h := shape.surface_height(x, z)
		if p.y < h:
			return false
		var tree := WorldFeatures.tree_span(shape, x, z, h)
		if tree != WorldFeatures.EMPTY_TREE and (p.y >= tree.x and p.y < tree.y or p.y >= tree.z and p.y < tree.w):
			return false
	return true


func _process(_delta: float) -> void:
	_clock = (Time.get_ticks_msec() - _since) / 1000.0
	var player: Node3D = game.local_player
	if player == null:
		return
	var at := player.global_position
	if _last != Vector3.INF:
		var step := Vector2(at.x - _last.x, at.z - _last.z).length()
		if step < STEP_MAX:
			_walked += step
	_last = at


## Un filon à chercher : le moment, et les distances du départ.
func _open_search(key: String) -> void:
	var s: Waystones.Stone = game.server.waystone_keeper.state.stones[key]
	_searches[key] = {"time": _clock, "walked": _walked, "rocks": s.seen.size(), "helps": 0}
	var at: Vector3 = game.server.players[multiplayer.get_unique_id()].position
	var text := "À chercher : la pierre %s, à %d blocs" % [_region_words(s), _flat(at, s.pos)]
	if s.lead != null:
		text += " ; son filon commence à %d blocs" % _flat(at, s.lead)
	_write("%s ; %d rochers en tout." % [text, game.waystones.veins.get(key, []).size()])


func _on_waystone(key: String, event: String) -> void:
	var s: Waystones.Stone = game.server.waystone_keeper.state.stones.get(key)
	if s == null:
		return
	var at: Vector3 = game.server.players[multiplayer.get_unique_id()].position
	if not _searches.has(key):
		_open_search(key)
	var search: Dictionary = _searches[key]
	match event:
		"vein":
			var e: Array = s.seen[s.seen.size() - 1]
			_write("Rocher lu (%s) ; la pierre %s est à %d blocs. Rochers lus pour elle : %d." % [
				FORM_NAMES[clampi(e[3], 0, 2)], _region_words(s), _flat(at, s.pos), s.seen.size()])
		"help":
			search["helps"] += 1
			_write("Coup de pouce %d : %s. La pierre est à %d blocs." % [search["helps"],
				"la carte montre où dort la pierre" if search["helps"] == 1 else "le cercle de la pierre se resserre",
				_flat(at, s.pos)])
		"moved":
			_write("Le cercle de la pierre %s change de place : il entourait un rocher qui ne se montre plus." % _region_words(s))
		"found":
			_write("PIERRE TROUVÉE (%s) : %s de recherche, rochers lus : %d, coups de pouce : %d, blocs marchés : %d." % [
				_region_words(s), clock_text(_clock - search["time"]), s.seen.size() - search["rocks"],
				search["helps"], roundi(_walked - search["walked"])])
		"lit":
			_write("Pierre rallumée (%s)." % _region_words(s))


func _rocks_read() -> int:
	var n := 0
	for key: String in _searches:
		n += (game.waystones.stones[key] as Waystones.Stone).seen.size()
	return n


static func _region_words(s: Waystones.Stone) -> String:
	return Waystones.of_region(s.region)


static func _flat(from: Vector3, to: Vector3i) -> int:
	return roundi(Vector2(from.x - to.x, from.z - to.z).length())


## « 07:42 » : minutes et secondes de l'essai.
static func clock_text(seconds: float) -> String:
	var t := maxi(0, floori(seconds))
	return "%02d:%02d" % [t / 60, t % 60]


func _write(text: String) -> void:
	_append("%s  %s" % [clock_text(_clock), text])


static func _append(line: String) -> void:
	var f := FileAccess.open(LOG_FILE, FileAccess.READ_WRITE if FileAccess.file_exists(LOG_FILE) else FileAccess.WRITE)
	if f == null:
		push_warning("Journal de l'essai illisible (%s)" % LOG_FILE)
		return
	f.seek_end()
	f.store_line(line)
