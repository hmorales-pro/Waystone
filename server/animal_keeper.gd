class_name AnimalKeeper
extends Node
## Gardien des bêtes (jalon 10), côté serveur : nœud enfant de GameServer.
## La seed propose les troupeaux (HerdSites), le monde tel qu'il est dit où
## ils peuvent vivre (AnimalGround), chaque bête décide (AnimalBrain, pur) et
## avance de colonne en colonne : ni physique, ni voxel lu, ni recherche de
## chemin, ni aléa.
##
## - Une fois par seconde, liste des troupeaux à moins de WS.ANIMAL_WAKE_RADIUS
##   d'un joueur ; ils s'éveillent un par un, dans la limite de
##   WS.ANIMAL_AWAKE_MAX bêtes (les plus proches d'abord) ; ils s'endorment
##   au-delà de WS.ANIMAL_SLEEP_RADIUS.
## - À l'image physique : un dixième de seconde de chemin pour un sixième des
##   bêtes, les décisions dues (une toutes les WS.ANIMAL_THINK_INTERVAL
##   secondes et par bête, décalées), et au plus une cellule proposée et un
##   troupeau réveillé.
## - RIEN n'est sauvegardé : ni troupeau, ni position. Méfiance et chasse sont
##   gardées en mémoire par paire (bête ou troupeau, joueur), le joueur par sa
##   clé (ServerPlayer.key) : se reconnecter ne les efface pas, un
##   redémarrage si. Une bête nourrie suit un joueur un moment (étape 11) : le
##   dernier qui l'a nourrie, tant qu'il reste là ; en mémoire aussi.
## - Un bloc posé sur une bête, un trou, un radeau : elle s'écarte au pas
##   suivant (_recheck). Elle n'arrête ni un joueur, ni un radeau, ni un bloc.
## - WS.ANIMAL_SYNC_RATE fois par seconde, chaque joueur reçoit l'instantané
##   des bêtes autour de lui (broadcast, snapshot_for : AnimalSnapshot), et
##   rien que ce qu'elles pensent de lui.
##
## Inactif (aucun troupeau, aucun coût) si la règle « waystone:animals » est
## fausse, si le registre des bêtes est vide, ou si bases.json est illisible
## (zones des bases inconnues).


## Un joueur, tel que les bêtes le voient (relevé à chaque image).
class View:
	var key := ""
	var pos := Vector3.ZERO
	var speed := 0.0


class Herd:
	## Troupeau proposé (dictionnaire de HerdSites).
	var data := {}
	var key := ""
	var def := {}
	var anchor := Vector2i.ZERO
	## Centre de la colonne de l'ancre.
	var center := Vector2.ZERO
	var leash := 0.0
	## Jusqu'où ses bêtes peuvent aller (blocs, depuis l'ancre) : la laisse de
	## fuite, ou celle d'une bête qui suit dès que l'une d'elles a été nourrie.
	var reach := 0.0
	var beasts: Array[Beast] = []
	## Joueurs qui peuvent compter pour lui (relevés une fois par seconde).
	var near: Array[View] = []


class Beast:
	## Clé (« <troupeau>/<rang> »), son hachage, son rang.
	var key := ""
	var key_hash := 0
	var rank := 0
	var herd: Herd
	## Numéro pour le réseau, repris d'une bête endormie avec une autre
	## génération.
	var net_id := 0
	var generation := 0
	var moves := AnimalGround.Moves.WALK
	var body := 1
	## Pieds, et cap (comme un radeau : 0 vers -z).
	var pos := Vector3.ZERO
	var yaw := 0.0
	## Colonne où elle est (celle d'où elle part, en chemin) et hauteur de ses
	## pieds dessus ; colonne suivante, part du chemin faite (0 à 1).
	var column := Vector2i.ZERO
	var feet := 0
	var next := Vector2i.ZERO
	var next_feet := 0
	var moving := false
	var progress := 0.0
	var length := 1.0
	## D'où elle vient (jamais un pas en arrière pour le même but).
	var previous := Vector2i.ZERO
	## Dans une zone interdite (un totem vient d'y être posé) : elle en sort ;
	## heure limite, côté pris (rang dans _exits, -1 : aucun) et côtés déjà
	## essayés (un bit chacun).
	var in_zone := false
	var zone_until := 0.0
	var zone_side := -1
	var zone_tried := 0
	## Décision en cours, et activité montrée (« repos » si elle n'avance pas).
	var wanted := AnimalBrain.Activity.REST
	var activity := AnimalBrain.Activity.REST
	var goal := Vector2.ZERO
	var goal_column := Vector2i.ZERO
	var speed := 0.0
	var decisions := 0
	var tie := 0
	## Décisions de suite sans pouvoir avancer ; vrai si le dernier pas a été
	## refusé.
	var blocked_count := 0
	var blocked := false
	## Elle vient vers un joueur calme (curieuse, ou nourrie) : elle contourne
	## les bêtes arrêtées de son troupeau (_make_room, _crowds).
	var coming := false
	## Détour (WS.ANIMAL_DETOUR_MAX) : but visé quand il a commencé, carré de
	## la plus petite distance au but atteinte depuis, et pas faits depuis.
	var aim := Vector2i.ZERO
	var closest := 0
	var detour := 0
	## Heures (horloge du gardien, secondes) : prochaine décision, fin de
	## l'occupation, de l'alerte (-1 : aucune), du sursaut, de la fuite.
	var think_at := 0.0
	var hold_until := 0.0
	var alert_until := -1.0
	var startle_until := 0.0
	var flee_until := 0.0
	var threat := ""
	var threat_pos := AnimalBrain.NOWHERE
	var alarm := ""
	## Clé du joueur qu'elle suit ("" : personne), jusqu'à quand, et blocs
	## faits derrière lui. Longue laisse : depuis qu'elle a été nourrie, jusqu'à
	## ce qu'elle soit rentrée dans la sienne (elle contourne un obstacle en
	## revenant aussi).
	var follow_key := ""
	var follow_until := 0.0
	var followed := 0.0
	var long_leash := false
	## Chemin qu'elle suit (AnimalPath, sans la colonne où elle est), la colonne
	## qu'il visait, vrai tant qu'elle n'y a pas fait un pas, la recherche en
	## cours (null : aucune), et l'heure avant laquelle ne pas en commencer une.
	## Plus près de son ancre que `way_back` (blocs), le chemin du retour peut
	## faire un détour (_let_go).
	var path: Array[Vector2i] = []
	var path_goal := Vector2i.ZERO
	var path_new := false
	var search: AnimalPath = null
	var path_after := 0.0
	var way_back := 0.0
	var moved_at := 0.0
	## Événement (sursaut…) montré à la place de l'activité jusqu'à cette heure
	## (show_event).
	var event := AnimalBrain.Activity.REST
	var event_until := 0.0
	## AnimalGround.version lors de la dernière vérification de sa place.
	var ground_version := -1
	var slot := 0
	var grid := Vector2i.ZERO


## Ce qui a été envoyé à un joueur : numéro du dernier paquet, et, quand tout
## ne tient pas dans un paquet, celui où chaque bête (numéro) est passée.
class Feed:
	var packet := 0
	var last_sent := {}


## Réponses d'un pas (_passable, _choose_step).
enum Step { YES, NO, WAIT, ARRIVED }

## Un mouvement par bête et par dixième de seconde, réparti sur 6 images.
const SLOTS := 6
## Pas de mouvement rattrapés au plus en une fois (une longue image).
const CATCH_UP_MAX := 5
## Une décision due dans le demi-pas qui vient est prise maintenant (sinon
## elle attendrait un pas de plus).
const HALF_STEP := 0.5 / WS.ANIMAL_STEP_RATE
## Les 8 colonnes voisines, dans l'ordre des angles.
const NEIGHBOURS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(-1, 1),
	Vector2i(-1, 0), Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1)]
## Temps (secondes) qu'une bête a pour sortir d'une zone interdite avant que
## son troupeau se rendorme (chaque côté de la zone est essayé une fois).
const EXIT_SECONDS := 15.0

var server: GameServer
## Espèces (registre figé). Tests : un autre registre, posé avant setup.
var registry: Variant = null
## Faux : aucune bête dans cette partie (voir l'en-tête).
var enabled := false
## Vrai : les bêtes s'éveillent à leur place et n'en bougent plus (captures,
## tests).
var frozen := false
## Plafond de bêtes éveillées (tests, banc).
var awake_max := WS.ANIMAL_AWAKE_MAX
## Temps entre deux décisions d'une bête (banc).
var think_interval := WS.ANIMAL_THINK_INTERVAL
var ground: AnimalGround
## Troupeaux éveillés : clé -> Herd.
var herds := {}
## Décisions prises, troupeaux réveillés, colonnes dépliées par les recherches de
## chemin (banc, tests).
var decisions_made := 0
var wakes := 0
var path_nodes := 0

var _seed := 0
var _clock := 0.0
var _day := 0
var _phase := 0.0
var _next_survey := 0.0
var _slot_time := 0.0
var _slot := 0
var _slots: Array = [] # SLOTS listes de Beast
var _views := {} # clé du joueur -> View
var _grid := {} # Vector2i (cellule de WS.ANIMAL_GRID) -> Array de Beast
## Troupeau d'accueil (HerdSites.welcome_herd, dans le monde tel qu'il est), et
## tous ceux que la seed propose, du préféré au dernier : calculés une seule fois,
## à l'ouverture du monde (setup), car c'est long. En pleine partie, on ne fait
## que demander au monde lequel il permet.
var _welcome := {}
var _welcome_choices: Array[Dictionary] = []
## Proposition pure de chaque cellule déjà regardée (Vector2i -> troupeau, {}
## sans troupeau), et celle retenue à la place quand le monde l'a refusée,
## tant qu'un joueur reste près de la cellule. Les propositions restent gardées :
## une par cellule du monde au plus (HerdSites.cells_per_side() au carré, un
## millier de petits dictionnaires une fois tout le pays parcouru).
var _proposals := {}
var _replaced := {}
var _cell_queue: Array[Vector2i] = []
var _wake_queue: Array[Dictionary] = []
var _free_queue: Array = [] # [ancre, rayon] de troupeaux endormis
## Bêtes dont la recherche de chemin n'est pas finie, de la plus ancienne à la
## dernière, et ce qu'il reste à déplier dans cette image (WS.ANIMAL_PATH_PER_FRAME).
var _searching: Array[Beast] = []
var _path_left := 0
var _beasts_by_id := {} # numéro -> Beast
var _generations := {} # numéro -> dernière génération
var _free_ids: Array[int] = []
var _last_id := 0
## Méfiance : clé du troupeau -> {clé du joueur -> fin (secondes)} ; coups et
## chasse : clé de la bête -> {clé du joueur -> [heures des coups]} et ->
## {clé du joueur -> jour}.
var _wary := {}
var _hits := {}
var _chased := {}
## « Rien pour toi aujourd'hui », déjà dit : clé de la bête -> {clé du joueur
## -> heure où on peut le redire}.
var _empty_notes := {}
## Rang de chaque espèce dans la table envoyée avec le monde (network_info), et
## envois de chaque joueur (sa clé -> Feed).
var _species: Array[String] = []
var _ranks := {}
var _feeds := {}

## Carnet : depuis combien de secondes de suite chaque joueur (sa clé) regarde
## chaque espèce, calme et assez près : {clé: {espèce: secondes}}.
var _watched := {}

static var _unstick_offsets: Array[Vector2i] = []


## Prépare les bêtes du monde ouvert (après les bases et les pierres).
func setup(bases_unreadable := false) -> void:
	_slots.clear()
	for i in SLOTS:
		_slots.append([])
	if registry == null:
		registry = Animals.registry()
	_species = AnimalSnapshot.species_table(registry)
	if (registry as Dictionary).size() > _species.size():
		# Au-delà, une espèce n'a pas de rang : personne ne verrait ses bêtes.
		push_warning("%d espèces de bêtes : seules les %d premières (par clé) vivent sur l'île"
			% [(registry as Dictionary).size(), _species.size()])
		var kept := {}
		for key in _species:
			kept[key] = registry[key]
		registry = kept
	for i in _species.size():
		_ranks[_species[i]] = i
	enabled = server.rules().animals_enabled() and not (registry as Dictionary).is_empty() and not bases_unreadable
	var world := server.world
	_seed = HerdSites.salt_seed(world.shape.world_seed)
	ground = AnimalGround.new(world.shape, world.edits, server.spawn_point, server.bases, server.waystone_keeper)
	if bases_unreadable and server.rules().animals_enabled():
		push_warning("bases.json illisible : zones des bases inconnues, aucune bête dans cette partie")
	if not enabled:
		return
	world.block_changed.connect(ground.block_changed)
	ground.update_rafts(server.vehicles)
	_day = DayCycle.day_number(server.world_time)
	_welcome_choices = HerdSites.welcome_choices(world.shape, server.spawn_point, registry)
	_choose_welcome()


# --- Chaque image ----------------------------------------------------------------------

## Fait vivre les bêtes pendant `delta` secondes (après VehicleManager.step).
func step(delta: float, now_ms: int) -> void:
	if not enabled:
		return
	_clock += delta
	ground.begin_frame()
	ground.update_rafts(server.vehicles)
	_phase = DayCycle.phase(server.world_time)
	_look_at_players(now_ms)
	if _clock >= _next_survey:
		_next_survey = _clock + WS.ANIMAL_WAKE_INTERVAL
		_survey()
	if not _wake_queue.is_empty():
		_wake_one(_wake_queue.pop_front())
	elif not _cell_queue.is_empty():
		_propose(_cell_queue.pop_back())
		if _cell_queue.is_empty():
			_next_survey = _clock # tout est proposé : réveiller sans attendre
	elif not _free_queue.is_empty():
		var f: Array = _free_queue.pop_front()
		ground.free_around(f[0], f[1])
	if frozen:
		return
	_path_left = WS.ANIMAL_PATH_PER_FRAME
	_carry_on_searches()
	_slot_time = minf(_slot_time + delta * WS.ANIMAL_STEP_RATE * SLOTS, float(SLOTS * CATCH_UP_MAX))
	while _slot_time >= 1.0:
		_slot_time -= 1.0
		_slot = (_slot + 1) % SLOTS
		# Copie : une bête sans issue rendort tout son troupeau.
		for b: Beast in (_slots[_slot] as Array).duplicate():
			if _beasts_by_id.get(b.net_id) == b:
				_advance(b)


func _look_at_players(now_ms: int) -> void:
	for id: int in server.players:
		var p: ServerPlayer = server.players[id]
		var v: View = _views.get(p.key)
		if v == null:
			v = View.new()
			v.key = p.key
			_views[p.key] = v
		v.pos = p.position
		v.speed = p.ground_speed(now_ms)


## Un joueur quitte la partie : plus aucune bête ne le regarde ni ne le suit.
## Celles qui le fuient finissent leur fuite ; méfiance et chasse restent (par
## sa clé) jusqu'à leur terme.
func player_left(p: ServerPlayer) -> void:
	stop_following(p)
	_feeds.erase(p.key)
	_watched.erase(p.key)
	var v: Variant = _views.get(p.key)
	if v == null:
		return
	_views.erase(p.key)
	for k: String in herds:
		(herds[k] as Herd).near.erase(v)


## Une base est née ou a disparu (zone `rect`) : les interdictions sont à
## revoir, et les troupeaux endormis à replacer.
func zones_changed(rect: Rect2i) -> void:
	if not enabled:
		return
	ground.zones_changed(rect)
	for cell: Vector2i in _replaced.keys():
		if not herds.has(HerdSites.cell_key(cell)):
			_replaced.erase(cell)
	if not _welcome_awake():
		_choose_welcome()


# --- Réveil et sommeil -----------------------------------------------------------------

func awake_count() -> int:
	return _beasts_by_id.size()


## Bêtes éveillées, dans l'ordre de leur clé (tests, captures).
func all_beasts() -> Array[Beast]:
	var out: Array[Beast] = []
	var keys := herds.keys()
	keys.sort()
	for k: String in keys:
		out.append_array((herds[k] as Herd).beasts)
	return out


## Bête éveillée de numéro `net_id` et de génération `generation`, ou null.
func beast_of(net_id: int, generation: int) -> Beast:
	var b: Beast = _beasts_by_id.get(net_id)
	return b if b != null and b.generation == generation else null


## Bêtes éveillées à `radius` blocs ou moins de `pos` (à l'horizontale), par la
## grille, dans l'ordre des distances (égalité : par clé). En chemin, une bête
## est rangée par l'une de ses deux colonnes : la recherche s'étend d'un pas.
func beasts_near(pos: Vector3, radius: float) -> Array[Beast]:
	var found: Array = []
	var reach := radius + 1.0
	var lo := _grid_cell(Vector2i(floori(pos.x - reach), floori(pos.z - reach)))
	var hi := _grid_cell(Vector2i(floori(pos.x + reach), floori(pos.z + reach)))
	for gx in range(lo.x, hi.x + 1):
		for gz in range(lo.y, hi.y + 1):
			for b: Beast in _grid.get(Vector2i(gx, gz), []):
				var d := Vector2(b.pos.x - pos.x, b.pos.z - pos.z).length()
				if d <= radius:
					found.append([d, b.key, b])
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	var out: Array[Beast] = []
	for e: Array in found:
		out.append(e[2])
	return out


## Le monde tel qu'il est permet-il un troupeau à l'ancre `anchor` ? Hors des
## bases et des zones protégées, loin de toute construction (HerdSites.is_disturbed),
## dans un chunk qu'on sait lire, pas sous un radeau.
func accepts(anchor: Vector3i) -> bool:
	var world := server.world
	return server.bases.base_at(anchor.x, anchor.z) == null \
		and server.waystone_keeper.build_refusal(anchor).is_empty() \
		and not ground.under_raft(Vector2i(anchor.x, anchor.z)) \
		and not world.edits.is_locked_at(anchor) and not world.edits.is_locked_at(anchor + Vector3i.DOWN) \
		and not HerdSites.is_disturbed(world.shape, world.edits, anchor)


func _choose_welcome() -> void:
	_welcome = HerdSites.first_accepted(_welcome_choices, accepts)


func _welcome_awake() -> bool:
	return not _welcome.is_empty() and herds.has(_welcome["key"]) \
		and (herds[_welcome["key"]] as Herd).data["welcome"]


## Troupeau de la cellule pour l'instant : le troupeau d'accueil, celui retenu
## à la place d'une proposition refusée, ou la proposition ; null si la
## cellule n'a pas encore été regardée.
func _herd_of(cell: Vector2i) -> Variant:
	if not _welcome.is_empty() and _welcome["cell"] == cell:
		return _welcome
	if _replaced.has(cell):
		return _replaced[cell]
	return _proposals.get(cell)


## Troupeau que la cellule `cell` a, ou aurait si un joueur s'en approchait, dans le
## monde tel qu'il est ; {} sans (énigme du compagnon : WaystoneKeeper.deer_herd).
func herd_in(cell: Vector2i) -> Dictionary:
	var awake: Herd = herds.get(HerdSites.cell_key(cell))
	if awake != null:
		return awake.data
	if not _welcome.is_empty() and _welcome["cell"] == cell:
		return _welcome
	return HerdSites.ordinary_herd(server.world.shape, server.spawn_point, cell, registry, accepts)


func _propose(cell: Vector2i) -> void:
	_proposals[cell] = HerdSites.ordinary_herd(server.world.shape, server.spawn_point, cell, registry)


## Distance (à l'horizontale) du joueur le plus proche au point (x, z).
func _player_distance(x: float, z: float) -> float:
	var best := INF
	for k: String in _views:
		var p: Vector3 = (_views[k] as View).pos
		best = minf(best, (p.x - x) * (p.x - x) + (p.z - z) * (p.z - z))
	return sqrt(best)


## Relevé, une fois par seconde : quels troupeaux dorment, lesquels sont à
## réveiller (dans l'ordre des distances), quels joueurs comptent pour chacun.
func _survey() -> void:
	_forget_old()
	for k: String in _views.keys():
		if _player_of(k) == null:
			_views.erase(k)
	# Cellules à portée de réveil d'un joueur.
	var cells := {}
	var n := HerdSites.cells_per_side()
	var reach := WS.ANIMAL_WAKE_RADIUS
	for k: String in _views:
		var p: Vector3 = (_views[k] as View).pos
		var lo := HerdSites.cell_of(floori(p.x - reach), floori(p.z - reach))
		var hi := HerdSites.cell_of(floori(p.x + reach), floori(p.z + reach))
		for cx in range(maxi(lo.x, 0), mini(hi.x, n - 1) + 1):
			for cz in range(maxi(lo.y, 0), mini(hi.y, n - 1) + 1):
				cells[Vector2i(cx, cz)] = true
	_cell_queue.clear()
	# Candidats : [distance, clé, troupeau proposé], éveillés compris.
	var wanted: Array = []
	for k: String in herds:
		var h: Herd = herds[k]
		var d := _player_distance(h.center.x, h.center.y)
		# Un troupeau ordinaire dont la cellule est devenue celle du troupeau
		# d'accueil lui laisse la place.
		var usurped: bool = not _welcome.is_empty() and _welcome["key"] == k and not h.data["welcome"]
		if d <= WS.ANIMAL_SLEEP_RADIUS and not usurped:
			wanted.append([d, k, h.data])
	for cell: Vector2i in cells:
		if herds.has(HerdSites.cell_key(cell)):
			continue
		var data: Variant = _herd_of(cell)
		if data == null:
			_cell_queue.append(cell)
		elif not (data as Dictionary).is_empty():
			var a: Vector3i = data["anchor"]
			var d := _player_distance(a.x + 0.5, a.z + 0.5)
			if d <= WS.ANIMAL_WAKE_RADIUS:
				wanted.append([d, data["key"], data])
	wanted.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	var total := 0
	var kept := {}
	_wake_queue.clear()
	for e: Array in wanted:
		total += int(e[2]["size"])
		if total > awake_max:
			break
		kept[e[1]] = true
		if not herds.has(e[1]):
			_wake_queue.append(e[2])
	for k: String in herds.keys():
		if not kept.has(k):
			_sleep(herds[k])
	for k: String in herds:
		_find_near(herds[k])
	# Une cellule que tous ont quittée reprendra sa proposition d'origine.
	for cell: Vector2i in _replaced.keys():
		if not cells.has(cell) and not herds.has(HerdSites.cell_key(cell)):
			_replaced.erase(cell)


## Le joueur présent de clé `player_key`, ou null.
func _player_of(player_key: String) -> ServerPlayer:
	for id: int in server.players:
		if (server.players[id] as ServerPlayer).key == player_key:
			return server.players[id]
	return null


func _find_near(h: Herd) -> void:
	var reach := h.reach + WS.ANIMAL_SENSE_MAX + WS.ANIMAL_NEAR_MARGIN
	h.near.clear()
	for k: String in _views:
		var v: View = _views[k]
		if Vector2(v.pos.x, v.pos.z).distance_to(h.center) <= reach:
			h.near.append(v)


## Réveille le troupeau proposé `data`, si le monde tel qu'il est le permet ;
## sinon la candidate valable suivante de sa cellule (ou de l'anneau, pour le
## troupeau d'accueil), au prochain relevé si elle est à portée ; aucune : pas
## de troupeau tant qu'un joueur reste près d'ici.
func _wake_one(data: Dictionary) -> void:
	if herds.has(data["key"]):
		return
	if accepts(data["anchor"]):
		_wake(data)
	elif data["welcome"]:
		_choose_welcome()
	else:
		_replaced[data["cell"]] = HerdSites.ordinary_herd(server.world.shape, server.spawn_point, data["cell"],
			registry, accepts)


func _wake(data: Dictionary) -> void:
	var h := Herd.new()
	h.data = data
	h.key = data["key"]
	h.def = Animals.species(data["species"], registry)
	var a: Vector3i = data["anchor"]
	h.anchor = Vector2i(a.x, a.z)
	h.center = Vector2(a.x + 0.5, a.z + 0.5)
	h.leash = data["leash"]
	h.reach = h.leash * WS.ANIMAL_FLEE_LEASH_FACTOR
	herds[h.key] = h
	wakes += 1
	for rank in int(data["size"]):
		var b := Beast.new()
		b.key = HerdSites.beast_key(h.key, rank)
		b.key_hash = HerdSites.key_hash(b.key)
		b.rank = rank
		b.herd = h
		b.moves = AnimalGround.moves_of(h.def)
		b.body = Animals.body_blocks(h.def)
		h.beasts.append(b)
		_give_id(b)
		# Sa place du jour, ou l'ancre si elle est prise, ou trop près d'une
		# construction (le toit, le mur d'une maison sans totem).
		var c := h.anchor + HerdSites.scatter(server.world.shape.world_seed, h.key, rank, _day, int(data["leash"]))
		var feet := _free_feet(b, c)
		if feet < 0 or HerdSites.is_disturbed(server.world.shape, server.world.edits, Vector3i(c.x, feet, c.y)):
			c = h.anchor
			feet = a.y
		_put(b, c, feet)
		b.goal = Vector2(b.pos.x, b.pos.z)
		b.goal_column = c
		b.yaw = float(b.key_hash % 360) * TAU / 360.0
		b.moved_at = _clock
		# Décisions décalées d'une bête à l'autre.
		b.think_at = _clock + think_interval * float(b.key_hash % 100) / 100.0
	_find_near(h)


## Hauteur des pieds de la bête sur la colonne `c` si elle peut s'y tenir
## (ouverte, ni zone interdite, ni radeau), sinon AnimalGround.CLOSED.
func _free_feet(b: Beast, c: Vector2i) -> int:
	if ground.under_raft(c):
		return AnimalGround.CLOSED
	var v := ground.column(c, true)
	if _forbids(b, c, v):
		return AnimalGround.CLOSED
	return AnimalGround.feet_on(v, b.moves, b.body)


## La colonne `c` (lue : `v`) est-elle interdite à la bête ? Prise dans une
## base neuve, elle peut encore marcher dans cette base-là pour en sortir :
## jamais dans une autre zone, ni dans la garde du départ.
func _forbids(b: Beast, c: Vector2i, v: int) -> bool:
	if not AnimalGround.in_zone(v):
		return false
	if not b.in_zone or ground.near_spawn(c):
		return true
	var base := server.bases.base_at(c.x, c.y)
	return base == null or base != server.bases.base_at(b.column.x, b.column.y)


func _sleep(h: Herd) -> void:
	for b in h.beasts:
		_beasts_by_id.erase(b.net_id)
		_free_ids.append(b.net_id)
		(_slots[b.slot] as Array).erase(b)
		_leave_grid(b)
	h.beasts.clear()
	herds.erase(h.key)
	_free_queue.append([h.anchor, ceili(h.reach) + 1])


## Numéro de réseau (2 octets) : le plus anciennement rendu, ou un nouveau ;
## repris, sa génération (1 octet) augmente. Et la tranche d'images où la bête
## avance : la moins chargée.
func _give_id(b: Beast) -> void:
	if _free_ids.is_empty():
		_last_id += 1
		b.net_id = _last_id
	else:
		b.net_id = _free_ids.pop_front()
	b.generation = (int(_generations.get(b.net_id, -1)) + 1) & 0xFF
	_generations[b.net_id] = b.generation
	_beasts_by_id[b.net_id] = b
	for i in SLOTS:
		if (_slots[i] as Array).size() < (_slots[b.slot] as Array).size():
			b.slot = i
	(_slots[b.slot] as Array).append(b)


# --- Grille --------------------------------------------------------------------------

static func _grid_cell(c: Vector2i) -> Vector2i:
	return Vector2i(WorldFeatures.cell_of(c.x, WS.ANIMAL_GRID), WorldFeatures.cell_of(c.y, WS.ANIMAL_GRID))


func _enter_grid(b: Beast) -> void:
	b.grid = _grid_cell(b.column)
	if not _grid.has(b.grid):
		_grid[b.grid] = []
	(_grid[b.grid] as Array).append(b)


func _leave_grid(b: Beast) -> void:
	var list: Array = _grid.get(b.grid, [])
	list.erase(b)
	if list.is_empty():
		_grid.erase(b.grid)


## La bête est maintenant sur la colonne `c`, à l'arrêt en son centre.
func _put(b: Beast, c: Vector2i, feet: int) -> void:
	_leave_grid(b)
	b.column = c
	b.feet = feet
	b.next = c
	b.previous = c
	b.moving = false
	b.progress = 0.0
	b.pos = Vector3(c.x + 0.5, feet, c.y + 0.5)
	b.ground_version = ground.version
	_enter_grid(b)


# --- Ce que chaque joueur en voit ----------------------------------------------------

## Bêtes de cette partie, envoyées avec le monde : {"enabled", "species" (clés
## des espèces, dans l'ordre de leur rang)}. Sans bêtes : aucun instantané ne
## viendra.
func network_info() -> Dictionary:
	return {"enabled": enabled, "species": _species if enabled else ([] as Array[String])}


## Envoie à chaque joueur l'instantané des bêtes autour de lui (rien s'il n'y
## en a pas). Appelé WS.ANIMAL_SYNC_RATE fois par seconde par GameServer.
func broadcast() -> void:
	if not enabled or server.game == null:
		return
	for id: int in server.players:
		var data := snapshot_for(server.players[id])
		if not data.is_empty():
			server.game.receive_animals_state.rpc_id(id, data)


## Prochain instantané du joueur `p` : les bêtes éveillées à
## WS.ANIMAL_SEND_RADIUS blocs ou moins de lui, les plus proches d'abord, et
## seulement ce qu'elles pensent de lui ; vide s'il n'y en a pas.
func snapshot_for(p: ServerPlayer) -> PackedByteArray:
	var near := beasts_near(p.position, WS.ANIMAL_SEND_RADIUS)
	if near.is_empty():
		return PackedByteArray()
	var feed: Feed = _feeds.get(p.key)
	if feed == null:
		feed = Feed.new()
		_feeds[p.key] = feed
	feed.packet += 1
	if near.size() > WS.ANIMAL_SNAPSHOT_MAX:
		near = _take_turns(feed, near)
	else:
		feed.last_sent.clear()
	var states: Array[AnimalSnapshot.State] = []
	for b in near:
		var s := AnimalSnapshot.State.new()
		s.net_id = b.net_id
		s.generation = b.generation
		s.species = _ranks[b.herd.def["key"]]
		s.pos = b.pos
		s.yaw = b.yaw
		s.activity = shown_activity(b)
		s.flags = flags_for(b, p)
		states.append(s)
	return AnimalSnapshot.encode(states, feed.packet)


## Trop de bêtes pour un paquet : les WS.ANIMAL_SNAPSHOT_NEAR plus proches,
## puis celles qui attendent depuis le plus longtemps (égalité : la plus
## proche). `near` : dans l'ordre des distances.
static func _take_turns(feed: Feed, near: Array[Beast]) -> Array[Beast]:
	var out := near.slice(0, WS.ANIMAL_SNAPSHOT_NEAR)
	var waiting: Array = []
	for i in range(WS.ANIMAL_SNAPSHOT_NEAR, near.size()):
		waiting.append([int(feed.last_sent.get(near[i].net_id, 0)), i])
	waiting.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	for e: Array in waiting.slice(0, WS.ANIMAL_SNAPSHOT_MAX - WS.ANIMAL_SNAPSHOT_NEAR):
		out.append(near[e[1]])
	var sent := {}
	for b in near:
		if feed.last_sent.has(b.net_id):
			sent[b.net_id] = feed.last_sent[b.net_id]
	for b in out:
		sent[b.net_id] = feed.packet
	feed.last_sent = sent
	return out


## Ce que la bête est pour le joueur `p` (drapeaux de l'instantané) : méfiante
## envers lui, un présent prêt pour lui, elle le suit.
func flags_for(b: Beast, p: ServerPlayer) -> int:
	return (AnimalSnapshot.FLAG_WARY if is_wary(b, p.key) or is_chased(b, p.key) else 0) \
		| (AnimalSnapshot.FLAG_GIFT if has_gift_for(b, p) else 0) \
		| (AnimalSnapshot.FLAG_FOLLOWS if follows(b, p.key) else 0)


## Montre à tous l'événement `activity` (un sursaut) pendant `seconds` secondes,
## au moins WS.ANIMAL_EVENT_HOLD, le temps de trois paquets : aucun message à
## part, et un paquet perdu ne le cache pas. _cut_event l'abrège.
func show_event(b: Beast, activity: AnimalBrain.Activity, seconds := WS.ANIMAL_EVENT_HOLD) -> void:
	b.event = activity
	b.event_until = _clock + seconds


## Un danger la dérange, ou celui qui l'a nourrie s'en va : elle ne mange plus,
## n'est plus contente (le client garderait cette pose jusque dans sa fuite). Un
## sursaut va à son terme.
func _cut_event(b: Beast) -> void:
	if b.event != AnimalBrain.Activity.STARTLE:
		b.event_until = minf(b.event_until, _clock)


## Activité montrée aux joueurs : l'événement en cours, sinon ce qu'elle fait.
## Figée (frozen : captures), elle n'a rien décidé : l'attitude de l'heure.
func shown_activity(b: Beast) -> AnimalBrain.Activity:
	if _clock < b.event_until:
		return b.event
	if frozen and b.activity == AnimalBrain.Activity.REST:
		if b.moves == AnimalGround.Moves.SWIM:
			return AnimalBrain.Activity.SWIM
		if not AnimalBrain.awake_hours(b.herd.def, _phase):
			return AnimalBrain.Activity.LIE
	return b.activity


# --- À portée de main (étape 6) --------------------------------------------------------

## Raisons d'un refus de GameServer.handle_tend_animal et handle_hit_animal :
## les trois premières sont muettes (la bête a bougé, dormi, ou le joueur
## s'acharne), la dernière est dite au joueur.
const REFUSAL_GONE := "bête partie"
const REFUSAL_TOO_FAR := "trop loin"
const REFUSAL_TOO_SOON := "trop tôt"
const REFUSAL_WILD := "Trop farouche : approche-la au pas."
const BAG_FULL := "Ton sac est plein : le présent attendra."


## "" si le joueur `p` peut toucher la bête `b` (null : endormie, ou une autre
## a pris son numéro), sinon la raison. Portée : de son œil au point le plus
## proche de la boîte de la bête, sans ligne de vue (comme un bloc).
static func touch_refusal(p: ServerPlayer, b: Beast) -> String:
	if p == null or b == null:
		return REFUSAL_GONE
	var reach := WS.PLAYER_REACH + WS.REACH_TOLERANCE + WS.ANIMAL_REACH_TOLERANCE
	if AnimalAim.distance_to(p.eye_position(), b.pos + Vector3.UP * Animals.body_lift(b.herd.def), b.yaw, b.herd.def["size"]) > reach:
		return REFUSAL_TOO_FAR
	return ""


## Prend le tour du joueur s'il a attendu assez depuis le dernier, à la gigue
## du réseau près ; faux sinon (demande ignorée).
func takes_tend_turn(p: ServerPlayer) -> bool:
	if _clock - p.last_tend < WS.ANIMAL_TEND_INTERVAL - WS.ANIMAL_INTERVAL_TOLERANCE:
		return false
	p.last_tend = _clock
	return true


func takes_hit_turn(p: ServerPlayer) -> bool:
	if _clock - p.last_hit < WS.ANIMAL_HIT_INTERVAL - WS.ANIMAL_INTERVAL_TOLERANCE:
		return false
	p.last_hit = _clock
	return true


## Vrai si la bête ne laisse pas ce joueur approcher la main : elle fuit
## (n'importe qui), se méfie de lui ou il l'a chassée.
func is_wild(b: Beast, player_key: String) -> bool:
	return _clock < b.flee_until or is_wary(b, player_key) or is_chased(b, player_key)


## Vrai si la bête a un présent, prêt pour ce joueur-là.
func has_gift_for(b: Beast, p: ServerPlayer) -> bool:
	var gift: Dictionary = b.herd.def["gift"]
	return not gift.is_empty() and p.animal_gifts.is_ready(b.key, b.herd.def["key"], gift["days"],
		DayCycle.day_number(server.world_time))


## Le joueur `p` a approché la main de la bête. Dans l'ordre (le même que
## l'aide du HUD, Hud.beast_hint) : son présent, s'il est prêt pour lui (et
## tient dans son sac) ; sinon, s'il porte de quoi la nourrir et qu'elle ne le
## suit pas déjà, elle mange et le suit (_feed) ; sinon une caresse, elle est
## contente. Renvoie {"message": ce qu'on lui dit (ou ""), "item": l'objet
## reçu (ou ""), "fed": vrai si elle a mangé}.
func tend(p: ServerPlayer, b: Beast) -> Dictionary:
	var out := {"message": "", "item": "", "fed": false}
	var species: String = b.herd.def["key"]
	var gift: Dictionary = b.herd.def["gift"]
	if has_gift_for(b, p):
		show_event(b, AnimalBrain.Activity.HAPPY)
		if not p.inventory.can_add_item(gift["item"], gift["n"]):
			out["message"] = BAG_FULL
			return out
		p.inventory.add_item(gift["item"], gift["n"])
		p.animal_gifts.note(b.key, species, DayCycle.day_number(server.world_time))
		out["message"] = AnimalTexts.gift(species, gift["item"], gift["n"], registry)
		out["item"] = gift["item"]
		return out
	# À la barre, il ne peut pas être suivi.
	var treat: Variant = null
	if not follows(b, p.key) and server.vehicles.raft_driven_by(p.peer_id) == null:
		treat = Animals.treat_in(b.herd.def, p.inventory)
	if treat != null and p.inventory.remove_entry(treat):
		_feed(p, b)
		out["fed"] = true
		return out
	show_event(b, AnimalBrain.Activity.HAPPY)
	if gift.is_empty():
		return out
	var notes := _memory(_empty_notes, b.key)
	if _clock >= float(notes.get(p.key, -INF)):
		notes[p.key] = _clock + WS.ANIMAL_EMPTY_NOTE_SECONDS
		out["message"] = AnimalTexts.empty(species, registry)
	return out


# --- Suivre qui la nourrit (étape 11) ----------------------------------------------------

## Vrai si la bête suit le joueur de clé `player_key`.
static func follows(b: Beast, player_key: String) -> bool:
	return not b.follow_key.is_empty() and b.follow_key == player_key


## Le joueur `p` vient de nourrir la bête : elle mange sur place, tournée vers
## lui, puis le suit (elle lâche celui qu'elle suivait). Un danger passe avant
## son repas.
func _feed(p: ServerPlayer, b: Beast) -> void:
	show_event(b, AnimalBrain.Activity.EAT, WS.ANIMAL_EAT_SECONDS)
	b.follow_key = p.key
	b.follow_until = _clock + WS.ANIMAL_FOLLOW_SECONDS
	b.followed = 0.0
	b.long_leash = true
	b.way_back = 0.0
	b.herd.reach = maxf(b.herd.reach, _leash_of(b))
	_forget_path(b)
	if b.in_zone:
		return # prise dans une base neuve : elle en sort d'abord
	# Occupée jusqu'à la fin de son repas, même si elle décide avant.
	b.wanted = AnimalBrain.Activity.LOOK
	b.hold_until = _clock + WS.ANIMAL_EAT_SECONDS
	_head_for(b, Vector2(b.pos.x, b.pos.z), 0.0)
	if not b.moving:
		_turn(b, Vector2(p.position.x - b.pos.x, p.position.z - b.pos.z))
	# Elle guettait, ou l'alarme vient de la gagner : elle décide à son heure.
	if b.alert_until < 0.0 and b.alarm.is_empty():
		b.think_at = b.hold_until + HALF_STEP


## Un pas de plus derrière qui l'a nourrie : au bout de WS.ANIMAL_FOLLOW_NOTED
## blocs, ils ont fait un bout de chemin ensemble (étape de son carnet).
func _walked_behind(b: Beast) -> void:
	var before := b.followed
	b.followed += b.length
	if before < WS.ANIMAL_FOLLOW_NOTED and b.followed >= WS.ANIMAL_FOLLOW_NOTED:
		var p := _player_of(b.follow_key)
		if p != null:
			server.journal_keeper.note(p, Journal.ETAPES, Journal.ANIMAL_FOLLOWS)


## Le joueur `p` s'en va autrement qu'à pied (la barre d'un radeau, le retour à
## sa base, un évanouissement, la fin de sa partie) : la bête qui le suivait le
## lâche et rentre (_let_go).
func stop_following(p: ServerPlayer) -> void:
	for id: int in _beasts_by_id:
		var b: Beast = _beasts_by_id[id]
		if follows(b, p.key):
			_let_go(b)


## Le suit-elle encore ? Le temps a passé, il est trop loin ou plus là, ou elle
## (ou une autre du troupeau) vient d'être frappée par lui : non.
func _keeps_following(b: Beast) -> bool:
	var v: View = _views.get(b.follow_key)
	return v != null and _clock < b.follow_until and b.pos.distance_to(v.pos) <= WS.ANIMAL_FOLLOW_MAX \
		and not is_wary(b, v.key) and not is_chased(b, v.key)


## Elle ne suit plus personne : elle décide tout de suite (rentrer dans sa
## laisse, si elle en est sortie), en cherchant son chemin (_finds_way). Sans
## chemin, elle broute, flâne ou se couche où elle est, et réessaie, jusqu'au
## sommeil du troupeau.
func _let_go(b: Beast) -> void:
	b.follow_key = ""
	# Loin de chez elle : elle peut contourner ce qu'elle a contourné en venant.
	b.way_back = Vector2(b.pos.x, b.pos.z).distance_to(b.herd.center) + WS.ANIMAL_PATH_DETOUR
	b.herd.reach = maxf(b.herd.reach, b.way_back)
	_forget_path(b)
	_cut_event(b)
	b.hold_until = _clock
	b.blocked = false
	b.blocked_count = 0
	b.think_at = _clock


# --- Au carnet (étape 9) ---------------------------------------------------------------

## Le joueur `p` est relevé (JournalKeeper, une fois par seconde environ ;
## `elapsed` : depuis le relevé d'avant) : les espèces des bêtes éveillées
## proches entrent dans son carnet, et, s'il est calme, les faits « approchée »
## et « regardée » (WS.ANIMAL_SEEN_DISTANCE et suivantes). Un joueur est calme
## comme pour les bêtes ; à pied, sur un radeau ou à la barre. Du fond d'une
## mine (JournalKeeper.is_covered), on ne voit pas les bêtes de la surface.
func player_sampled(p: ServerPlayer, elapsed: float) -> void:
	if not enabled:
		return
	var view: View = _views.get(p.key)
	var calm := view != null and view.speed <= WS.ANIMAL_CALM_SPEED
	var before: Dictionary = _watched.get(p.key, {})
	var watching := {}
	var near := beasts_near(p.position, WS.ANIMAL_WATCH_DISTANCE)
	var covered := not near.is_empty() and JournalKeeper.is_covered(
		server.world.shape.surface_height(floori(p.position.x), floori(p.position.z)), p.position.y)
	for b in near:
		if not _is_within(b, p, WS.ANIMAL_WATCH_DISTANCE) or (covered and b.pos.y > p.position.y + WS.PLAYER_HEIGHT):
			continue
		var species: String = b.herd.def["key"]
		if _is_within(b, p, WS.ANIMAL_SEEN_DISTANCE):
			server.journal_keeper.note(p, Journal.BETES, species, sighting(b))
		if not calm or is_wild(b, p.key):
			continue
		if _is_within(b, p, WS.ANIMAL_CLOSE_DISTANCE):
			note_fact(p, b, Journal.FACT_CLOSE)
		if not watching.has(species) and not p.journal.has_fact(Journal.BETES, species, Journal.FACT_WATCHED):
			watching[species] = float(before.get(species, 0.0)) + elapsed
			if watching[species] >= WS.ANIMAL_WATCH_SECONDS:
				note_fact(p, b, Journal.FACT_WATCHED)
	_watched[p.key] = watching


## À `distance` blocs ou moins à l'horizontale, et pas plus loin en hauteur.
static func _is_within(b: Beast, p: ServerPlayer, distance: float) -> bool:
	return Vector2(b.pos.x - p.position.x, b.pos.z - p.position.z).length() <= distance \
		and absf(b.pos.y - p.position.y) <= distance


## Un fait du carnet de `p` sur l'espèce de `b` (Journal.FACT_CLOSE…).
func note_fact(p: ServerPlayer, b: Beast, fact: String) -> void:
	server.journal_keeper.note_fact(p, Journal.BETES, b.herd.def["key"], fact, sighting(b))


## Ce que le carnet garde de la première rencontre : où, et dans quelle
## contrée vit son troupeau.
static func sighting(b: Beast) -> Dictionary:
	return {Journal.ENTRY_AT: [floori(b.pos.x), floori(b.pos.z)], Journal.ENTRY_REGION: b.herd.data["region"]}


# --- Mémoire (par joueur) ------------------------------------------------------------

## Le joueur `p` frappe la bête (combat léger : rien ne meurt, rien n'est
## gagné) : elle sursaute puis fuit loin de lui, son troupeau se méfie de lui
## WS.ANIMAL_WARY_SECONDS. Vrai si ce coup la chasse (le
## WS.ANIMAL_HITS_TO_CHASE-ième en WS.ANIMAL_HIT_MEMORY secondes) : elle
## l'évitera jusqu'au lendemain. Les autres joueurs ne sont pas concernés.
func strike(p: ServerPlayer, b: Beast) -> bool:
	show_event(b, AnimalBrain.Activity.STARTLE)
	b.startle_until = _clock + WS.ANIMAL_EVENT_HOLD
	b.flee_until = b.startle_until + WS.ANIMAL_FLEE_SECONDS
	b.threat = p.key
	b.threat_pos = Vector2(p.position.x, p.position.z)
	_memory(_wary, b.herd.key)[p.key] = _clock + WS.ANIMAL_WARY_SECONDS
	var hits := _memory(_hits, b.key)
	var recent: Array = (hits.get(p.key, []) as Array).filter(func(t: float) -> bool:
		return _clock - t <= WS.ANIMAL_HIT_MEMORY)
	recent.append(_clock)
	hits[p.key] = recent
	var chased := false
	if recent.size() >= WS.ANIMAL_HITS_TO_CHASE:
		chased = not is_chased(b, p.key)
		_memory(_chased, b.key)[p.key] = _day
		hits.erase(p.key)
	_think(b)
	return chased


## Vrai si le troupeau de la bête se méfie du joueur de clé `player_key`.
func is_wary(b: Beast, player_key: String) -> bool:
	var m: Dictionary = _wary.get(b.herd.key, {})
	return m.has(player_key) and _clock < float(m[player_key])


## Vrai si ce joueur a chassé la bête aujourd'hui (un jour noté qui n'est pas
## aujourd'hui, passé ou à venir si l'heure a reculé, ne compte plus).
func is_chased(b: Beast, player_key: String) -> bool:
	var m: Dictionary = _chased.get(b.key, {})
	return m.has(player_key) and int(m[player_key]) == _day


static func _memory(of: Dictionary, key: String) -> Dictionary:
	if not of.has(key):
		of[key] = {}
	return of[key]


## Oublie ce qui est passé : méfiances finies, vieux coups, chasses d'un autre
## jour (joueurs absents et troupeaux endormis compris).
func _forget_old() -> void:
	_day = DayCycle.day_number(server.world_time)
	_prune(_wary, func(until: Variant) -> bool: return _clock < float(until))
	_prune(_hits, func(times: Variant) -> bool: return _clock - float((times as Array)[-1]) <= WS.ANIMAL_HIT_MEMORY)
	_prune(_chased, func(day: Variant) -> bool: return int(day) == _day)
	_prune(_empty_notes, func(until: Variant) -> bool: return _clock < float(until))


static func _prune(of: Dictionary, keep: Callable) -> void:
	for k: String in of.keys():
		var m: Dictionary = of[k]
		for p: String in m.keys():
			if not keep.call(m[p]):
				m.erase(p)
		if m.is_empty():
			of.erase(k)


# --- Décider ---------------------------------------------------------------------------

## Le tour de la bête (WS.ANIMAL_STEP_RATE fois par seconde).
func _advance(b: Beast) -> void:
	var dt := minf(_clock - b.moved_at, CATCH_UP_MAX / WS.ANIMAL_STEP_RATE)
	b.moved_at = _clock
	if (b.ground_version != ground.version or ground.under_raft(b.column) or (b.moving and ground.under_raft(b.next))) \
			and not _recheck(b):
		return
	if _clock + HALF_STEP >= b.think_at or _is_startled_by_player(b):
		_think(b)
		if not herds.has(b.herd.key):
			return # sans issue : rendormie
	_move(b, dt)


## Vrai si un joueur vient de la menacer : elle n'attend pas sa prochaine
## décision.
func _is_startled_by_player(b: Beast) -> bool:
	if b.herd.near.is_empty() or b.alert_until >= 0.0 or _clock < b.flee_until:
		return false
	for v in b.herd.near:
		var d := b.pos.distance_squared_to(v.pos)
		if d > WS.ANIMAL_SENSE_MAX * WS.ANIMAL_SENSE_MAX:
			continue
		var reach := AnimalBrain.threat_distance(b.herd.def, _opinion(b, v))
		if d <= reach * reach and reach > 0.0:
			return true
	return false


## Ce que la bête sait d'un joueur (AnimalBrain).
func _opinion(b: Beast, v: View) -> Dictionary:
	return {"key": v.key, "pos": v.pos, "speed": v.speed, "wary": is_wary(b, v.key), "chased": is_chased(b, v.key),
		"followed": follows(b, v.key)}


func _think(b: Beast) -> void:
	if not b.follow_key.is_empty() and not _keeps_following(b):
		_let_go(b)
	if b.long_leash and b.follow_key.is_empty() and Vector2(b.pos.x, b.pos.z).distance_to(b.herd.center) <= b.herd.leash:
		b.long_leash = false # rentrée
		b.way_back = 0.0
		_forget_path(b)
	b.think_at = _clock + think_interval
	b.coming = false
	b.decisions += 1
	decisions_made += 1
	var h := WorldFeatures.hash2(_seed, b.key_hash, b.decisions)
	b.tie = h & 7
	b.blocked_count = b.blocked_count + 1 if b.blocked else 0
	if b.in_zone:
		_cut_event(b)
		_leave_zone(b)
		return
	var near: Array = []
	for v in b.herd.near:
		near.append(_opinion(b, v))
	var fleeing := _clock < b.flee_until
	var d := AnimalBrain.decide({
		"pos": b.pos, "rank": b.rank, "activity": b.wanted, "goal": b.goal,
		"hold": b.hold_until - _clock,
		"alert": maxf(b.alert_until - _clock, 0.0) if b.alert_until >= 0.0 else AnimalBrain.ALERT_NONE,
		"startle": b.startle_until - _clock,
		"flee": b.flee_until - _clock,
		"threat": b.threat, "threat_pos": b.threat_pos, "alarm": b.alarm,
		"stuck": b.blocked_count >= WS.ANIMAL_BLOCKED_MAX,
		"lure": _lure_of(b),
	}, b.herd.def, near, b.herd.center, b.herd.leash, _phase, h)
	if b.blocked_count >= WS.ANIMAL_BLOCKED_MAX:
		b.blocked_count = 0
	_make_room(b, d)
	b.wanted = d["activity"]
	b.hold_until = _clock + float(d["hold"])
	var alert: float = d["alert"]
	if alert < 0.0:
		b.alarm = ""
	b.alert_until = _clock + alert if alert >= 0.0 else -1.0
	if b.startle_until <= _clock:
		b.flee_until = _clock + float(d["flee"])
	b.threat = d["threat"]
	b.threat_pos = d["threat_pos"]
	var takes_flight := not fleeing and _clock < b.flee_until
	if takes_flight or b.alert_until >= 0.0:
		_cut_event(b)
	_head_for(b, d["goal"], d["speed"])
	var face: Vector2 = d["face"]
	if face.is_finite() and not b.moving:
		_turn(b, face - Vector2(b.pos.x, b.pos.z))
	# Se figer ou sursauter se voit aussitôt ; le reste suit le mouvement.
	if b.speed <= 0.0 and (not b.moving or _freezes(b.wanted)):
		b.activity = b.wanted
	if alert > 0.0:
		b.think_at = minf(b.think_at, b.alert_until)
	elif b.startle_until > _clock:
		b.think_at = minf(b.think_at, b.startle_until)
	if takes_flight and b.herd.def["temper"] == AnimalBrain.SHY:
		_spread_alarm(b)


## L'alarme gagne les craintives du troupeau à WS.ANIMAL_ALARM_SPREAD blocs :
## elles fuiront ce joueur-là.
func _spread_alarm(from: Beast) -> void:
	if from.threat.is_empty():
		return
	for b in from.herd.beasts:
		if b != from and _clock >= b.flee_until and b.alert_until < 0.0 \
				and b.pos.distance_to(from.pos) <= WS.ANIMAL_ALARM_SPREAD:
			b.alarm = from.threat
			b.think_at = _clock


## Un totem vient d'être posé près d'elle : elle sort de la zone, en courant,
## par le côté le plus proche (bloquée : par un autre). Sans issue, son
## troupeau se rendort.
func _leave_zone(b: Beast) -> void:
	var base := server.bases.base_at(b.column.x, b.column.y)
	if base == null or _clock > b.zone_until:
		_give_up(b.herd)
		return
	if b.blocked_count >= WS.ANIMAL_BLOCKED_MAX:
		b.blocked_count = 0
		if b.zone_side >= 0:
			b.zone_tried |= 1 << b.zone_side
			b.zone_side = -1
	var exits := _exits(BaseZone.rect(base.totem), b.column)
	if b.zone_side < 0:
		var best := 0
		for i in exits.size():
			var d := _far(exits[i], b.column)
			# Un côté qui donne sur la garde du départ ou sur une autre zone
			# n'est pas une sortie.
			if b.zone_tried & (1 << i) == 0 and (b.zone_side < 0 or d < best) \
					and not AnimalGround.in_zone(ground.column(exits[i], true)):
				best = d
				b.zone_side = i
	if b.zone_side < 0:
		_give_up(b.herd)
		return
	b.wanted = AnimalBrain.Activity.SWIM if b.moves == AnimalGround.Moves.SWIM else AnimalBrain.Activity.RUN
	_head_for(b, Vector2(exits[b.zone_side]) + Vector2(0.5, 0.5), b.herd.def["speed"]["run"])


## Sorties de la zone `r` droit devant la colonne `c`, une par côté.
static func _exits(r: Rect2i, c: Vector2i) -> Array[Vector2i]:
	return [Vector2i(r.position.x - 1, c.y), Vector2i(r.end.x, c.y), Vector2i(c.x, r.position.y - 1), Vector2i(c.x, r.end.y)]


# --- Chacune sa place ------------------------------------------------------------------

## Vient-elle près d'un joueur calme (curieuse, ou nourrie : la décision `d` le
## regarde) ? Elle ne s'arrête pas dans une autre bête de son troupeau : si la
## place qu'elle veut est prise, elle va à la plus proche qui soit libre
## (_room_near). Si cette place lui est fermée (dans une base, sous un radeau),
## elle s'arrête au bord, au plus près ou de son côté (_nearest_open), au lieu
## d'aller et venir devant. Quand la sienne est libre et vaut l'autre, elle y
## reste et le regarde. Change `d`.
func _make_room(b: Beast, d: Dictionary) -> void:
	var at: Vector2 = d["face"]
	if not at.is_finite() or float(d["alert"]) >= 0.0 or float(d["flee"]) > 0.0 or _clock < b.startle_until \
			or _clock < b.event_until:
		return # un danger, ou elle mange, contente : pas maintenant
	var here := b.next if b.moving else b.column
	var stops: bool = d["speed"] <= 0.0 or (b.blocked and _is_taken(b, here))
	b.coming = true
	var goal := here if stops else Vector2i((d["goal"] as Vector2).floor())
	var wish := goal
	if not stops and _free_feet(b, goal) < 0:
		wish = _room_near(b, goal, at, here)
		if wish == goal:
			wish = _nearest_open(b, goal, here)
	var c := wish
	if _is_taken(b, wish, stops and b.wanted == AnimalBrain.Activity.LOOK and b.speed <= 0.0 and not b.moving):
		c = _room_near(b, wish, at, here)
	if c == goal:
		return
	if c == here or (not stops and not _is_taken(b, here)
			and _middle(here).distance_to(at) <= _middle(c).distance_to(at) + AnimalBrain.REACHED):
		d["activity"] = AnimalBrain.Activity.LOOK
		d["goal"] = _middle(here)
		d["speed"] = 0.0
	elif stops:
		AnimalBrain.go(d, b.herd.def, _middle(c), AnimalBrain.Activity.WALK)
		d["hold"] = 0.0
	else:
		d["goal"] = _middle(c)


## Première colonne où la bête peut se tenir, de `goal` vers la sienne (`here`).
func _nearest_open(b: Beast, goal: Vector2i, here: Vector2i) -> Vector2i:
	var n := maxi(absi(goal.x - here.x), absi(goal.y - here.y))
	for i in n:
		var c := Vector2i(_middle(goal).lerp(_middle(here), float(i) / n).floor())
		if _free_feet(b, c) >= 0:
			return c
	return here


## Une bête arrêtée de son troupeau tient-elle déjà la colonne `c`, ou une si
## proche que leurs corps se toucheraient ? `settled` : elle y regarde déjà le
## joueur, et de deux bêtes qui le regardent, celle du plus petit rang reste.
func _is_taken(b: Beast, c: Vector2i, settled := false) -> bool:
	var room := _elbow_room(b.herd.def)
	for o in b.herd.beasts:
		if o == b or o.moving or (settled and o.rank > b.rank and o.wanted == AnimalBrain.Activity.LOOK):
			continue
		if _far(c, o.column) < room:
			return true
	return false


## En venant, un pas sur la colonne `c` la ferait-il entrer dans une bête
## arrêtée de son troupeau ? S'en écarter est toujours permis.
func _crowds(b: Beast, c: Vector2i) -> bool:
	var room := _elbow_room(b.herd.def)
	for o in b.herd.beasts:
		if o != b and not o.moving and _far(c, o.column) < room and _far(c, o.column) <= _far(b.column, o.column):
			return true
	return false


## Carré de l'écart (blocs) entre deux bêtes arrêtées de l'espèce : une colonne
## chacune, plus pour un long corps.
static func _elbow_room(def: Dictionary) -> float:
	var size: Vector3 = def["size"]
	var gap := maxf(maxf(size.x, size.z), 1.0)
	return gap * gap


## Colonne libre la plus proche de `wish`, à WS.ANIMAL_UNSTICK_RADIUS blocs au
## plus, où la bête peut se tenir et arriver pas à pas, dans sa laisse, et pas
## plus près du joueur en `at` que `wish` ; à égalité la sienne (`here`), sinon
## selon son rang (mêmes entrées, même place). `wish` s'il n'y en a pas.
func _room_near(b: Beast, wish: Vector2i, at: Vector2, here: Vector2i) -> Vector2i:
	var gap := _middle(wish).distance_to(at) - 0.5
	var leash := _leash_of(b)
	var found: Array[Vector2i] = []
	var best := 0
	for o in _near_offsets():
		if not found.is_empty() and o.length_squared() > best:
			break
		var c := wish + o
		var d := _far(c, b.herd.anchor)
		if _middle(c).distance_to(at) < gap or _is_taken(b, c) or (d > leash * leash and d >= _far(b.column, b.herd.anchor)):
			continue
		var feet := _free_feet(b, c)
		var steps := maxi(absi(c.x - b.column.x), absi(c.y - b.column.y))
		if feet < 0 or feet - b.feet > steps * WS.ANIMAL_MAX_STEP_UP or b.feet - feet > steps * WS.ANIMAL_MAX_DROP:
			continue
		best = o.length_squared()
		found.append(c)
	if found.is_empty():
		return wish
	return here if found.has(here) else found[b.rank % found.size()]


static func _middle(c: Vector2i) -> Vector2:
	return Vector2(c) + Vector2(0.5, 0.5)


func _head_for(b: Beast, goal: Vector2, speed: float) -> void:
	b.speed = speed
	b.goal = goal
	var c := Vector2i(goal.floor())
	if speed <= 0.0 or _far(c, b.aim) > WS.ANIMAL_SAME_GOAL * WS.ANIMAL_SAME_GOAL:
		b.aim = c
		b.closest = _far(b.column, c)
		b.detour = 0
	if c == b.goal_column:
		return
	b.goal_column = c
	b.previous = b.column
	b.blocked = false
	# En chemin vers une colonne qui l'éloigne de son nouveau but : demi-tour,
	# si le retour est permis (deux blocs descendus ne se remontent pas) ;
	# sinon elle finit son pas.
	# Sur un chemin, elle peut d'abord s'éloigner : pas de demi-tour.
	if b.moving and speed > 0.0 and not _finds_way(b) and _far(b.next, c) > _far(b.column, c) and _can_turn_back(b):
		_turn_back(b)


static func _far(a: Vector2i, b: Vector2i) -> int:
	return (a - b).length_squared()


## Un pas entre deux colonnes, des pieds en `from` aux pieds en `to`, est-il
## permis ?
static func _step_ok(from: int, to: int) -> bool:
	return to - from <= WS.ANIMAL_MAX_STEP_UP and from - to <= WS.ANIMAL_MAX_DROP


## En chemin, peut-elle revenir à la colonne d'où elle part ?
func _can_turn_back(b: Beast) -> bool:
	return _step_ok(b.next_feet, b.feet) and not _forbids(b, b.column, ground.column(b.column, true))


func _turn_back(b: Beast) -> void:
	var c := b.column
	var f := b.feet
	b.column = b.next
	b.feet = b.next_feet
	b.next = c
	b.next_feet = f
	b.progress = 1.0 - b.progress
	_turn(b, Vector2(b.next - b.column))


static func _turn(b: Beast, dir: Vector2) -> void:
	if dir != Vector2.ZERO:
		b.yaw = atan2(-dir.x, -dir.y)


# --- Avancer -----------------------------------------------------------------------------

func _move(b: Beast, dt: float) -> void:
	var speed := b.speed
	if speed <= 0.0:
		if not b.moving:
			b.activity = b.wanted
			return
		if _freezes(b.wanted):
			b.activity = b.wanted
			return # figée où elle est
		speed = b.herd.def["speed"]["walk"] # elle finit son pas
	if b.moving and _freezes(b.activity):
		# Figée entre deux colonnes, elle repart : cela se voit aussitôt.
		b.activity = b.wanted if b.speed > 0.0 else AnimalBrain.Activity.WALK
		if b.moves == AnimalGround.Moves.SWIM:
			b.activity = AnimalBrain.Activity.SWIM
	var left := dt
	while left > 0.0:
		if not b.moving:
			if b.speed <= 0.0:
				b.activity = b.wanted
				break
			var s := _choose_step(b)
			b.blocked = s == Step.NO
			if s != Step.YES:
				# Arrivée, bloquée, ou colonne pas encore calculée : elle attend.
				b.activity = AnimalBrain.Activity.REST
				if b.moves == AnimalGround.Moves.SWIM:
					b.activity = AnimalBrain.Activity.SWIM
				elif s == Step.NO and _clock < b.flee_until:
					b.activity = AnimalBrain.Activity.ALERT # acculée
				break
			b.moving = true
			b.progress = 0.0
			b.length = Vector2(b.next - b.column).length()
			b.activity = b.wanted
			_turn(b, Vector2(b.next - b.column))
		var need := (1.0 - b.progress) * b.length / speed
		if need > left:
			b.progress += left * speed / b.length
			left = 0.0
		else:
			left -= need
			_arrive(b)
	if b.moving:
		_place(b)


## Place la bête entre ses deux colonnes, selon la part du chemin faite.
static func _place(b: Beast) -> void:
	var t := b.progress
	b.pos = Vector3(lerpf(b.column.x, b.next.x, t) + 0.5, lerpf(b.feet, b.next_feet, t),
		lerpf(b.column.y, b.next.y, t) + 0.5)


## Activités qui figent la bête même entre deux colonnes (les autres la
## laissent finir son pas).
static func _freezes(activity: AnimalBrain.Activity) -> bool:
	return activity == AnimalBrain.Activity.ALERT or activity == AnimalBrain.Activity.STARTLE


func _arrive(b: Beast) -> void:
	b.previous = b.column
	b.column = b.next
	b.feet = b.next_feet
	b.moving = false
	b.progress = 0.0
	b.pos = Vector3(b.column.x + 0.5, b.feet, b.column.y + 0.5)
	b.detour += 1
	var d := _far(b.column, b.goal_column)
	if d < b.closest:
		b.closest = d
		b.detour = 0
	if _grid_cell(b.column) != b.grid:
		_leave_grid(b)
		_enter_grid(b)
	if b.in_zone:
		_look_at_zone(b)
	elif not b.follow_key.is_empty() and _clock >= b.flee_until:
		_walked_behind(b)


## Pas glouton : la voisine permise qui rapproche le plus du but (égalité :
## départagée par le hachage de la décision), ou un pas de côté
## (WS.ANIMAL_SIDESTEP), WS.ANIMAL_DETOUR_MAX de suite au plus. La meilleure
## est essayée d'abord : seules les colonnes utiles sont calculées.
func _choose_step(b: Beast) -> Step:
	var g := b.goal_column
	if b.column == g:
		return Step.ARRIVED
	if _finds_way(b):
		return _path_step(b)
	var limit := sqrt(_far(b.column, g)) + WS.ANIMAL_SIDESTEP
	var refused := 0
	for attempt in NEIGHBOURS.size():
		var best := INF
		var pick := -1
		for i in NEIGHBOURS.size():
			var k := (i + b.tie) & 7
			if refused & (1 << k) != 0:
				continue
			var d := float(_far(b.column + NEIGHBOURS[k], g))
			if d < best:
				best = d
				pick = k
		if pick < 0 or sqrt(best) > limit or (b.detour >= WS.ANIMAL_DETOUR_MAX and best >= b.closest):
			return Step.NO
		var c := b.column + NEIGHBOURS[pick]
		if c == b.previous:
			refused |= 1 << pick
			continue
		var s := Step.NO if b.coming and _crowds(b, c) else _passable(b, c)
		if s == Step.YES and pick % 2 == 1:
			# En diagonale : jamais en coupant un coin.
			var feet := b.next_feet
			for side: int in [(pick + 7) & 7, (pick + 1) & 7]:
				s = _passable(b, b.column + NEIGHBOURS[side])
				if s != Step.YES:
					break
			b.next_feet = feet
		if s == Step.WAIT:
			return Step.WAIT
		if s == Step.YES:
			b.next = c
			return Step.YES
		refused |= 1 << pick
	return Step.NO


## Nourrie (elle suit, ou rentre), et pas en fuite : elle cherche son chemin au
## lieu d'aller au plus près du but.
func _finds_way(b: Beast) -> bool:
	return b.long_leash and not b.in_zone and _clock >= b.flee_until


## Le pas suivant du chemin vers b.goal_column, cherché à nouveau quand le but
## s'est écarté (WS.ANIMAL_PATH_STALE), jamais avant un premier pas : derrière un
## joueur qui marche, elle ne ferait que chercher. Aussi quand le chemin s'est
## fermé, ou qu'une bête de son troupeau s'y est arrêtée.
func _path_step(b: Beast) -> Step:
	var stale := WS.ANIMAL_PATH_STALE * WS.ANIMAL_PATH_STALE
	if b.path.is_empty() or (not b.path_new and _far(b.path_goal, b.goal_column) > stale) or _far(b.column, b.path[0]) > 2:
		b.path.clear()
		if b.search != null and b.search.start != b.column:
			_forget_path(b)
		if b.search == null:
			if _clock < b.path_after:
				return Step.NO
			b.search = AnimalPath.new(b.column, b.feet, b.goal_column, _path_probe.bind(b, _leash_of(b)), WS.ANIMAL_PATH_NODES)
			_searching.append(b)
			_go_on_searching(b)
		if not b.search.finished:
			return Step.WAIT
		b.path = b.search.path
		b.path_goal = b.search.goal
		b.path_new = true
		_forget_search(b)
		if b.path.is_empty():
			b.path_after = _clock + WS.ANIMAL_PATH_REST
			return Step.NO
	var c: Vector2i = b.path[0]
	if b.coming and _crowds(b, c):
		b.path.clear()
		return Step.NO
	var d := c - b.column
	var s := _passable(b, c)
	if s == Step.YES and d.x != 0 and d.y != 0:
		var feet := b.next_feet
		for side: Vector2i in [Vector2i(d.x, 0), Vector2i(0, d.y)]:
			s = _passable(b, b.column + side)
			if s != Step.YES:
				break
		b.next_feet = feet
	if s == Step.YES:
		b.next = c
		b.path.pop_front()
		b.path_new = false
	elif s == Step.NO:
		b.path.clear()
	return s


## Ce que la colonne `c` offre au chemin de `b`, dans sa laisse du moment : les
## refus de `_passable` et `_crowds`, sauf la hauteur du pas.
func _path_probe(c: Vector2i, b: Beast, leash: float) -> int:
	if ground.under_raft(c):
		return AnimalGround.CLOSED
	var d := _far(c, b.herd.anchor)
	if d > leash * leash and d >= _far(b.column, b.herd.anchor):
		return AnimalGround.CLOSED
	var v := ground.column(c)
	if v < 0:
		return AnimalGround.PENDING
	if _forbids(b, c, v) or (b.coming and _crowds(b, c)):
		return AnimalGround.CLOSED
	return AnimalGround.feet_on(v, b.moves, b.body)


## Les recherches laissées en plan par l'image d'avant : les plus anciennes
## d'abord, dans ce que cette image permet (_path_left), colonnes nouvelles
## comprises (WS.ANIMAL_GROUND_NEW_PER_FRAME).
func _carry_on_searches() -> void:
	for b: Beast in _searching.duplicate():
		if _beasts_by_id.get(b.net_id) != b or not _finds_way(b) or b.search.start != b.column:
			_forget_search(b)
		elif _path_left > 0:
			_go_on_searching(b)


func _go_on_searching(b: Beast) -> void:
	var n := b.search.advance(_path_left)
	_path_left -= n
	path_nodes += n
	if b.search.finished:
		_searching.erase(b)


func _forget_search(b: Beast) -> void:
	b.search = null
	_searching.erase(b)


func _forget_path(b: Beast) -> void:
	b.path.clear()
	b.path_after = 0.0
	_forget_search(b)


## Jusqu'où une pierre à énigme l'attire (WaystoneKeeper.lure_reach).
func _lure_of(b: Beast) -> float:
	return server.waystone_keeper.lure_reach(b.herd.center, b.herd.def["key"])


## Laisse de la bête en ce moment : longue si elle a été nourrie, plus longue
## qu'en temps ordinaire si elle fuit.
func _leash_of(b: Beast) -> float:
	if b.long_leash:
		return maxf(maxf(b.herd.leash * WS.ANIMAL_FOLLOW_LEASH_FACTOR, b.way_back), _lure_of(b))
	return b.herd.leash * (WS.ANIMAL_FLEE_LEASH_FACTOR if _clock < b.flee_until else 1.0)


## La bête peut-elle passer de sa colonne à la voisine `c` ? Hauteur des pieds
## là-bas dans b.next_feet.
func _passable(b: Beast, c: Vector2i) -> Step:
	if ground.under_raft(c):
		return Step.NO
	if not b.in_zone:
		var leash := _leash_of(b)
		var d := _far(c, b.herd.anchor)
		if d > leash * leash and d >= _far(b.column, b.herd.anchor):
			return Step.NO
	var v := ground.column(c)
	if v < 0:
		return Step.WAIT
	if _forbids(b, c, v):
		return Step.NO
	var feet := AnimalGround.feet_on(v, b.moves, b.body)
	if feet < 0 or not _step_ok(b.feet, feet):
		return Step.NO
	b.next_feet = feet
	return Step.YES


# --- Le monde change sous elle -----------------------------------------------------------

## Le sol a changé quelque part (ou un radeau est sur elle) : la bête a-t-elle
## encore sa place ? Un sol monté d'un bloc ou descendu de deux au plus : elle
## suit. Prise dans un bloc, au-dessus d'un trou, sous un radeau : elle passe à
## côté. En chemin, si l'une de ses deux colonnes s'est fermée, ou si la marche
## de l'une à l'autre n'est plus permise, elle est tout de suite sur celle qui
## lui reste (la plus proche des deux). Faux si son troupeau s'est rendormi.
func _recheck(b: Beast) -> bool:
	var here := _still_here(b, b.column, b.feet)
	var there := _still_here(b, b.next, b.next_feet) if b.moving else AnimalGround.CLOSED
	if here == AnimalGround.PENDING or there == AnimalGround.PENDING:
		return true # on regardera au prochain tour
	b.ground_version = ground.version
	if here < 0 and there < 0:
		return _unstick(b)
	if not b.moving:
		b.feet = here
		b.pos.y = here
	elif here >= 0 and there >= 0 and _step_ok(here, there):
		b.feet = here
		b.next_feet = there
		_place(b)
	elif here >= 0 and (there < 0 or b.progress < 0.5):
		_put(b, b.column, here)
	else:
		_put(b, b.next, there)
	_look_at_zone(b)
	if b.moving and _forbids(b, b.next, ground.column(b.next, true)):
		# Elle allait entrer dans une zone qui vient de naître.
		if _can_turn_back(b):
			_turn_back(b)
		else:
			_put(b, b.column, b.feet)
	return true


## La bête est-elle dans une zone interdite ? Si elle vient d'y être prise ou
## d'en sortir, elle décide tout de suite.
func _look_at_zone(b: Beast) -> void:
	var was := b.in_zone
	b.in_zone = AnimalGround.in_zone(ground.column(b.column, true))
	if b.in_zone == was:
		return
	b.think_at = _clock
	b.zone_until = _clock + EXIT_SECONDS
	b.zone_side = -1
	b.zone_tried = 0


## Hauteur des pieds d'une bête qui est (ou va) sur la colonne `c`, en `feet`,
## après un changement : la même, celle du sol s'il a bougé d'un pas permis,
## AnimalGround.CLOSED si elle ne peut plus y être, PENDING.
func _still_here(b: Beast, c: Vector2i, feet: int) -> int:
	if ground.under_raft(c):
		return AnimalGround.CLOSED
	var v := ground.column(c)
	if v < 0:
		return AnimalGround.PENDING
	var y := AnimalGround.feet_on(v, b.moves, b.body)
	if y == feet or ground.holds(c, feet, b.moves, b.body):
		return feet
	if y >= 0 and _step_ok(feet, y):
		return y
	return AnimalGround.CLOSED


## Colonnes à WS.ANIMAL_UNSTICK_RADIUS blocs au plus, sauf celle du milieu : la
## plus proche d'abord, dans un ordre fixe.
static func _near_offsets() -> Array[Vector2i]:
	if _unstick_offsets.is_empty():
		var r := WS.ANIMAL_UNSTICK_RADIUS
		for x in range(-r, r + 1):
			for z in range(-r, r + 1):
				var o := Vector2i(x, z)
				if o != Vector2i.ZERO and o.length_squared() <= r * r:
					_unstick_offsets.append(o)
		_unstick_offsets.sort_custom(func(p: Vector2i, q: Vector2i) -> bool:
			return p.length_squared() < q.length_squared() or (p.length_squared() == q.length_squared() and p < q))
	return _unstick_offsets


## Passe la bête sur la colonne permise la plus proche, à
## WS.ANIMAL_UNSTICK_RADIUS blocs au plus (à l'horizontale comme en hauteur) ;
## aucune : son troupeau se rendort. Faux dans ce cas.
func _unstick(b: Beast) -> bool:
	var from := Vector2i(floori(b.pos.x), floori(b.pos.z))
	for o in _near_offsets():
		var feet := _free_feet(b, from + o)
		if feet >= 0 and absf(feet - b.pos.y) <= WS.ANIMAL_UNSTICK_RADIUS:
			_put(b, from + o, feet)
			_look_at_zone(b)
			b.think_at = _clock
			return true
	_give_up(b.herd)
	return false


## Aucune place pour une de ses bêtes : le troupeau se rendort ; le prochain
## relevé le réveille à ses places, ou à la candidate suivante.
func _give_up(h: Herd) -> void:
	_replaced.erase(h.data["cell"])
	_sleep(h)
