class_name WaystoneKeeper
extends Node
## Les pierres de chemin côté serveur (jalon 9) : nœud enfant de GameServer,
## comme JournalKeeper. Logique pure dans core/waystones.gd ; emplacements
## proposés par la seed dans world/waystone_sites.gd.
##
## La seed propose, le serveur décide une fois, la sauvegarde fait foi
## (waystones.json, à part comme bases.json) :
## - monde sans waystones.json : les pierres et la Pierre-Mère sont posées
##   au démarrage (avant toute arrivée), hors des bases, des constructions,
##   des joueurs sauvegardés, des radeaux et des chunks verrouillés ; les
##   pierres déjà présentes dans les modifications (fichier perdu) sont
##   adoptées, jamais reposées (même règle « pierres » fausse : rien n'est
##   alors posé, mais celles qui sont là restent protégées) ;
## - waystones.json présent : rien n'est déplacé ; les blocs qui manquent
##   (arrêt brutal entre le fichier et les chunks) sont reposés, sans jamais
##   écraser un bloc posé ;
## - waystones.json illisible : rien n'est posé ni réécrit de la partie.
## Une zone protégée (3 × 3, 5 × 5 pour la Mère) entoure chaque pierre : on
## n'y casse ni n'y pose rien, et aucune base ne la touche.
##
## Les filons (rochers veinés autour de chaque pierre) sont tirés de la seed et
## des pierres sauvegardées (world/vein_sites.gd), calculés à l'ouverture et
## envoyés avec le monde : aucun bloc, rien de sauvegardé que ce que les
## joueurs en ont lu. Au même relevé que les pierres trouvées, le serveur note
## les rochers approchés et précise la carte de qui piétine (_read_veins, _search).

enum Status {
	## État lu ou posé : tenu, sauvegardé.
	ACTIVE,
	## waystones.json illisible : rien posé, rien réécrit (à réparer à la main).
	UNREADABLE,
	## Pose reportée (bases.json illisible) : rien d'écrit.
	DEFERRED,
	## Règle « waystone:waystones » fausse avant la pose : rien d'écrit.
	DISABLED,
}

## Refus d'une action dans une zone protégée (préfixe expliqué au joueur,
## GameServer._EXPLAINED_PREFIXES).
const GUARD_REFUSAL := "autour d'une pierre de chemin, le sol reste libre"
## Réponses à une offrande (receive_message, sans « Refusé : » : le ton
## reste doux). Celle qui manque de blocs est calculée (Waystones.need_text).
## Pierres sans état (waystones.json illisible, pose reportée).
const OFFER_ASLEEP := "Les pierres de chemin dorment pour cette partie."
const OFFER_LIT := "Cette pierre brûle déjà."
const OFFER_UNKNOWN := Waystones.OFFERING_UNKNOWN_TEXT
const OFFER_TOO_FAR := "Approche-toi de la pierre pour lui faire ton offrande."
const RIDDLE_TOO_FAR := "Approche-toi de la pierre pour lire sa gravure."
const OFFER_LOCKED := "Cette pierre est dans un morceau de monde d'une version plus récente : gardée telle quelle."
const OFFER_NEED := "Il faut %s."
## Le haut de la pierre porte un autre bloc posé (case en conflit au
## démarrage, voir _restore) : il n'est jamais remplacé, même inconnu.
const OFFER_CONFLICT := "Un autre bloc a pris la place de cette pierre : elle reste telle quelle."
## Un bloc de pierre qui n'est la colonne d'aucune pierre de ce jeu (pierre
## d'un pack absent : gardée et protégée, mais pas envoyée aux joueurs).
const OFFER_FOREIGN := "Cette pierre vient d'une autre version du jeu : elle reste telle quelle."
## Refus sans message : ce qui est visé n'est pas une pierre de chemin, ou
## c'est la Pierre-Mère (on l'écoute chez soi, le serveur n'en sait rien).
const OFFER_NOT_A_STONE := "pas une pierre de chemin"
## Son énigme ne peut plus se faire ici (_review_riddle) : dit une fois, sans rien
## prendre.
const RIDDLE_FADED := "Sa gravure s'est effacée. Cette pierre attend maintenant une offrande."
## Réponses à l'offrande acceptée : pour le donneur, pour les autres.
const LIT_SELF := "Pierre de chemin rallumée."
const LIT_OTHERS := "%s a rallumé la %s."
## Filons : à qui note un rocher, avec la contrée de sa pierre (le carnet la dit
## aussi) ; la même, quand le cercle de ce filon s'efface de la carte ; à qui
## cherche une pierre quand sa carte se précise.
const VEIN_NOTED := "Le filon de la pierre %s affleure ici. C'est noté sur ta carte."
const VEIN_NOTED_CIRCLE := "Le filon de la pierre %s affleure ici. C'est noté sur ta carte, à la place du cercle."
const MAP_CLEARER := "Ta carte s'est précisée : une pierre dort par ici."
## Suffixe de la clé qui tire le décalage du cercle d'une pierre quand son
## filon en a eu un autre : le même décalage pour les deux trahirait la pierre.
const STONE_CIRCLE_SUFFIX := ".pierre"

var server: GameServer
## État des pierres (null sauf en ACTIVE).
var state: Waystones
var status := Status.DISABLED
## Ce que le démarrage a fait (journal du serveur, tests) : pierres posées,
## adoptées (reconstruites depuis les blocs), blocs reposés, cases qui
## portaient un autre bloc posé (rien d'écrasé).
var placed_keys: Array[String] = []
var adopted_keys: Array[String] = []
var restored_cells: Array[Vector3i] = []
var conflict_cells: Array[Vector3i] = []
## Matières proches des pierres, le temps de la pose ; null dans un monde d'avant
## (WorldSave.near_offerings) : l'ancien tour de rôle.
var _sources: OfferingSources
## Positions sauvegardées des joueurs (pose dans un monde existant).
var _player_positions: Array[Vector3] = []
## Relevés « pierres trouvées » faits (au plus un par seconde et par joueur,
## avec la contrée : tests).
var proximity_checks := 0
## Pierre que cherche chaque joueur (sa clé -> celle de la pierre) : celle du
## dernier cercle où il est entré, à défaut du dernier filon qu'il a lu. En
## mémoire seulement.
var _searching := {}
## Marche récente de chaque joueur (sa clé -> [repère à plat (Vector2), secondes
## passées sans s'en éloigner de WS.VEIN_SEARCH_STEP blocs]). En mémoire seulement.
var _strolls := {}
## Quand une gravure a été lue pour la dernière fois ; AWAY : le joueur s'est éloigné depuis.
enum Reading { AWAY, DAY, NIGHT }

## Ce que chaque joueur a lu d'une énigme (sa clé et celle de l'énigme -> [fois où il y est
## revenu, Reading de la dernière lecture]) : ses indices s'éclaircissent. En mémoire seulement.
var _riddle_reads := {}
## Pierres dont le chemin de mousse a été cherché en vain (clé -> vrai), jusqu'à ce
## qu'un bloc change autour d'elles (_on_block_changed) : rien à relire d'ici là.
var _no_path := {}

## Émis à chaque pierre rallumée (tests) : sa clé, le pseudo du donneur.
signal relit(key: String, by: String)
## Émis quand la Pierre-Mère s'embrase (une fois par monde ; tests).
signal mother_lit


func _world() -> World:
	return server.world


func _day() -> int:
	return DayCycle.day_number(server.world_time)


func is_active() -> bool:
	return status == Status.ACTIVE


# --- Démarrage ----------------------------------------------------------------------

## Au démarrage du serveur, après les radeaux et les bases, avant le carnet
## et toute arrivée de joueur (docs/plan_jalon9.md §4.2).
func setup() -> void:
	var save := server.save
	var data: Variant = save.load_waystones()
	if data is Dictionary:
		state = Waystones.from_save(data)
		status = Status.ACTIVE
		_compute_veins()
		var changed := _review_starts()
		_compute_zones()
		if state.layout_version > WS.WAYSTONE_LAYOUT_VERSION:
			push_warning("waystones.json d'une version plus récente de la pose (%d) : rien n'est reposé" % state.layout_version)
		else:
			_reconcile()
			changed = changed or not restored_cells.is_empty()
		changed = _reconcile_discoveries() or changed
		if changed:
			store_now()
		# Toutes les contrées brûlent mais la Mère dort (arrêt brutal entre
		# deux écritures) : elle s'embrase maintenant, et chacun l'apprendra à
		# son retour. Pas dans un monde d'une version plus récente de la pose.
		if state.layout_version <= WS.WAYSTONE_LAYOUT_VERSION:
			check_mother(true)
	elif data != null or save.has_file(WorldSave.WAYSTONES_FILE):
		status = Status.UNREADABLE
		if data != null:
			# Du JSON valide, mais pas un dictionnaire : gardé pour être réparé.
			save.keep_hurt(WorldSave.WAYSTONES_FILE)
		push_warning("waystones.json illisible : les pierres de chemin ne seront ni posées ni réécrites dans cette partie"
			+ " (réparer le fichier, une copie est en waystones.json.corrompu)")
	elif server._bases_unreadable:
		status = Status.DEFERRED
		push_warning("bases.json illisible : les pierres de chemin seront posées à une prochaine ouverture"
			+ " (une pierre ne doit pas tomber dans une base inconnue)")
	elif not server.rules().waystones_enabled() and not _has_stone_blocks():
		status = Status.DISABLED
		print("[Serveur] Pas de pierres de chemin dans ce monde (règle %s)" % WS.RULE_WAYSTONES)
	else:
		# Règle fausse mais des pierres déjà là (fichier perdu) : l'état est
		# reconstruit depuis leurs blocs (elles restent protégées), rien n'est
		# posé (docs/plan_jalon9.md §4.2-4 et 5).
		state = Waystones.new()
		status = Status.ACTIVE
		_lay_out(server.rules().waystones_enabled())
	var rects: Array[Rect2i] = []
	if state != null:
		rects = state.guard_rects()
		_world().block_changed.connect(_on_block_changed)
	server.bases.set_waystone_guards(rects)


## Monde sans waystones.json : adopte les pierres déjà dans les
## modifications, pose (si `place`, règle vraie) celles du plan qui manquent
## et la Mère, révèle les zones du départ, puis écrit waystones.json et les
## chunks (dans cet ordre).
func _lay_out(place := true) -> void:
	var t0 := Time.get_ticks_msec()
	var shape := _world().shape
	var spawn := server.spawn_point
	state.placed_day = _day()
	var plan := WaystoneSites.plan(shape, spawn)
	_sources = OfferingSources.new(shape) if server.save.near_offerings else null
	_load_player_positions()
	_adopt(plan)
	if place:
		_place_plan(plan)
		if not state.mother.placed:
			_place_mother(WaystoneSites.mother_candidates(shape, spawn))
	_compute_veins()
	for key in state.reveal_initial(spawn):
		_start_vein(state.stones[key], WaystoneSites.spawn_column(spawn))
	_compute_zones()
	_sources = null
	store_now()
	check_mother(true)
	print("[Serveur] Pierres de chemin : %d posée(s), %d adoptée(s), %d sans place, Pierre-Mère %s (%d ms)"
		% [placed_keys.size(), adopted_keys.size(), state.skipped.size(),
			str(state.mother.pos) if state.mother.placed else "sans bloc", Time.get_ticks_msec() - t0])


func _load_player_positions() -> void:
	_player_positions.clear()
	var save := server.save
	for key in save.player_keys():
		var data := save.load_player(key)
		var p: Variant = null
		var pos: Variant = data.get("position")
		if pos is Array and (pos as Array).size() == 3:
			p = Vector3(float(pos[0]), float(pos[1]), float(pos[2]))
		if p == null:
			push_warning("Pierres de chemin : position du joueur « %s » inconnue (sauvegarde illisible ?)" % key)
			continue
		_player_positions.append(p)


## Rochers des filons de toutes les pierres (VeinSites), gardés en mémoire ;
## aucun si la règle « pierres » est fausse. Une pierre d'un autre espace de
## noms n'en a pas.
func _compute_veins() -> void:
	state.veins = {}
	for key: String in state.stones:
		(state.stones[key] as Waystones.Stone).veined = false
	if not server.rules().waystones_enabled():
		return
	var keys := state.stones.keys()
	keys.sort()
	var stones: Array[Vector3i] = []
	for key: String in keys:
		stones.append((state.stones[key] as Waystones.Stone).pos)
	var all := VeinSites.all_rocks(_world().shape, stones, WaystoneSites.spawn_column(server.spawn_point))
	var veins := {}
	for k in keys.size():
		if not (all[k] as Array).is_empty():
			veins[keys[k]] = all[k]
			(state.stones[keys[k]] as Waystones.Stone).veined = true
	state.veins = veins


## Vrai si le rocher `r` (de state.veins) se montre (VeinRocks.shows : la même
## réponse que chez les joueurs).
func shows_rock(r: Dictionary) -> bool:
	return VeinRocks.shows(_world().edits, _totems(), r)


func _totems() -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	for id: int in server.bases.bases:
		out.append((server.bases.bases[id] as BaseManager.BaseData).totem)
	return out


## Choisit le début du filon de `s` (révélée à l'instant), vu de la colonne
## `from`, parmi ses rochers qui se montrent et que personne n'a notés ; aucun :
## le cercle est autour de la pierre.
func _start_vein(s: Waystones.Stone, from: Vector2i) -> void:
	var shown: Array[Dictionary] = []
	for r: Dictionary in state.veins.get(s.key, []):
		var pos: Vector3i = r["pos"]
		if not s.has_seen(pos.x, pos.z) and shows_rock(r):
			shown.append(r)
	var start := VeinSites.lead(shown, from)
	s.start_at(start.get("pos"))


## Une base est née ou a disparu : aucun cercle n'entoure un rocher caché.
func bases_changed() -> void:
	if is_active() and _review_starts():
		store_file()
	if is_active() and server.animal_keeper != null: # pas encore à l'ouverture
		_review_riddles()


func _on_block_changed(cell: Vector3i, _id: int) -> void:
	for key: String in _no_path.keys():
		if Waystones.horizontal_distance(Vector3(cell), (state.stones[key] as Waystones.Stone).pos) <= 2.0 * WS.RIDDLE_REACH:
			_no_path.erase(key)
	if not state.is_by_vein(cell): # presque toujours ; un arbre rendu change cinquante blocs
		return
	for key: String in state.veins:
		var s: Waystones.Stone = state.stones[key]
		if Waystones.hint_of(s) != Waystones.Hint.VEIN:
			continue
		var start := start_rock(s)
		if (start.is_empty() or VeinRocks.depends_on(start, cell)) and _review_start(s):
			store_file()


## Vrai si un cercle a changé de place (_review_start).
func _review_starts() -> bool:
	var changed := false
	for key: String in state.veins:
		changed = _review_start(state.stones[key]) or changed
	return changed


## « Un filon commence par ici » doit rester vrai : si le rocher qu'entoure le
## cercle de `s` ne se montre plus (une base, un bloc posé, son sol creusé), le
## cercle passe au début de filon le plus proche de lui ; sans rocher à montrer,
## il passe à la pierre, comme au premier coup de pouce. Sans phrase : personne
## n'a rien trouvé. Vrai si le cercle a changé.
func _review_start(s: Waystones.Stone) -> bool:
	if Waystones.hint_of(s) != Waystones.Hint.VEIN:
		return false
	var start := start_rock(s)
	if not start.is_empty() and shows_rock(start):
		return false
	var old: Vector3i = s.lead
	_start_vein(s, Vector2i(old.x, old.z))
	if s.lead == null:
		s.start_at(old)
		s.restart_search(1)
	else:
		s.restart_search()
	_compute_zone(s)
	broadcast(s.key, "moved")
	return true


## Rocher par où commence le filon de `s` ; {} s'il n'est plus de son filon.
func start_rock(s: Waystones.Stone) -> Dictionary:
	for r: Dictionary in state.veins.get(s.key, []):
		if r["pos"] == s.lead:
			return r
	return {}


## Montre sur la carte où commence le filon de `s`, vu de la colonne `from`.
func _reveal(s: Waystones.Stone, from: Vector2i) -> void:
	s.revealed = true
	_start_vein(s, from)
	_compute_zone(s)


## Révèle une pierre hors du fil du jeu (essai du filon : VeinTrial) : écrite et
## annoncée comme la voisine d'une pierre rallumée.
func reveal(s: Waystones.Stone, from: Vector2i) -> void:
	_reveal(s, from)
	store_file()
	broadcast(s.key, "revealed")


## Cercles de la carte (affichage, recalculés : jamais sauvegardés).
func _compute_zones() -> void:
	for key: String in state.stones:
		_compute_zone(state.stones[key])


## Cercle de la pierre `s` selon son signe : autour du début de son filon, ou
## d'elle ; resserré, il garde la pierre dedans. Un cercle révélé avant les
## filons (sans « lead ») reste où il était. Avec un début de filon connu, celui
## de la pierre se tire d'une autre clé, même s'il n'a jamais été montré.
func _compute_zone(s: Waystones.Stone) -> void:
	var seed_value := server.save.world_seed
	s.radius = WS.WAYSTONE_HINT_RADIUS
	if s.lead == null:
		s.zone = WaystoneSites.hint_center(seed_value, s.key, s.pos)
	elif s.help == 0 and s.has_start():
		s.zone = WaystoneSites.hint_center(seed_value, s.key, s.lead)
	else:
		s.zone = WaystoneSites.hint_center(seed_value, s.key + STONE_CIRCLE_SUFFIX, s.pos)
	if Waystones.hint_of(s) == Waystones.Hint.STONE_TIGHT:
		var stone := Vector2(s.pos.x + 0.5, s.pos.z + 0.5)
		s.radius *= WS.VEIN_TIGHT
		s.zone = stone + (s.zone - stone) * WS.VEIN_TIGHT


# --- Adoption : waystones.json perdu, blocs présents ---------------------------------

const _STONE_IDS: Array[int] = [Blocks.WAYSTONE_DORMANT, Blocks.WAYSTONE_LIT, Blocks.MOTHER_DORMANT, Blocks.MOTHER_LIT]


## Vrai si des hauts de pierres ou des cœurs de Mère sont dans les modifications.
func _has_stone_blocks() -> bool:
	return not _world().edits.find_blocks_of(_STONE_IDS).is_empty()


## Reconstruit l'état depuis les blocs des pierres déjà posés (fichier
## supprimé, ou arrêt brutal avant sa première écriture), sans rien reposer.
func _adopt(plan: Array[Dictionary]) -> void:
	var edits := _world().edits
	var cells := edits.find_blocks_of(_STONE_IDS)
	if cells.is_empty():
		return
	var shape := _world().shape
	var seed_value := server.save.world_seed
	var amounts := server.rules().offering_range()
	# Place du plan -> pierre du plan (même clé, même offrande qu'à la pose).
	var planned := {}
	for st: Dictionary in plan:
		for site: Dictionary in st["sites"]:
			planned[site["pos"]] = st
	var rank := {}
	var lit_count := 0
	var heart_dy: int = WS.MOTHER_SHAPE[WS.MOTHER_SHAPE.size() - 1].y
	for cell in cells:
		var raw := edits.get_raw_block(cell)
		if raw == Blocks.MOTHER_DORMANT or raw == Blocks.MOTHER_LIT:
			if state.mother.placed:
				push_warning("Pierres de chemin : second cœur de Pierre-Mère en %s, ignoré" % cell)
				continue
			var m := state.mother
			m.placed = true
			m.pos = cell - Vector3i(0, heart_dy, 0)
			m.ground = _mother_ground(m.pos)
			m.lit = raw == Blocks.MOTHER_LIT
			continue
		var pos := cell - Vector3i(0, WS.WAYSTONE_HEIGHT - 1, 0)
		var st: Dictionary = planned.get(pos, {})
		var key: String = st.get("key", WaystoneSites.cell_key(
			Vector2i(WorldFeatures.cell_of(pos.x, WS.WAYSTONE_CELL), WorldFeatures.cell_of(pos.z, WS.WAYSTONE_CELL))))
		if state.stones.has(key):
			var n := 1
			while state.stones.has("%s%s%d" % [key, WS.WAYSTONE_RESCUE_SUFFIX, n]):
				n += 1
			key = "%s%s%d" % [key, WS.WAYSTONE_RESCUE_SUFFIX, n]
		var col := shape.column(pos.x, pos.z)
		var b := col.y
		var s := Waystones.Stone.new()
		s.key = key
		s.pos = pos
		s.biome = WaystoneSites.biome_key(b)
		s.region = WaystoneSites.region_at(shape, pos.x, pos.z, b, pos.y) if Biomes.is_valid(b) else ""
		if not st.is_empty():
			s.offering = _offering(st["biome"], st["rank"], pos)
		else:
			s.offering = _offering(b, int(rank.get(b, 0)), pos)
			rank[b] = int(rank.get(b, 0)) + 1
		s.amount = WaystoneSites.amount_of(seed_value, key, s.offering, amounts)
		s.lit = raw == Blocks.WAYSTONE_LIT
		if s.lit:
			lit_count += 1
		state.stones[key] = s
		adopted_keys.append(key)
	# Le fil des fragments continue sans trou ni doublon.
	state.next_fragment_index = 1 + lit_count
	print("[Serveur] Pierres de chemin reconstruites depuis les blocs : %d pierre(s)%s"
		% [adopted_keys.size(), ", Pierre-Mère" if state.mother.placed else ""])


# --- Pose ---------------------------------------------------------------------------

## Pose les pierres du plan qui ne sont pas déjà là : la première place libre
## de chacune (premier site, puis repli) ; ensuite, pour celles qui n'en ont
## pas, un autre biome du même carré s'il reste équilibré, sinon on renonce
## (« skipped », jamais retenté). L'équilibre se juge sur les pierres
## réellement là (adoptées ou posées), pas sur le plan : une pierre sans place
## ne compte plus pour son biome.
func _place_plan(plan: Array[Dictionary]) -> void:
	var counts := {} # biome -> pierres là
	var near := {} # biome -> pierres là à moins de BIOME_MAX_TRAVEL de l'arrivée
	var ranks := {} # biome -> rang de la prochaine offrande (celles du plan d'abord)
	for b: int in Biomes.LAND:
		counts[b] = 0
		near[b] = 0
		ranks[b] = 0
	for st: Dictionary in plan:
		ranks[st["biome"]] = int(ranks.get(st["biome"], 0)) + 1
	var seed_value := server.save.world_seed
	var homeless: Array[Dictionary] = []
	for st: Dictionary in plan:
		var key: String = st["key"]
		if state.stones.has(key):
			_count_stone(st, counts, near)
			continue
		var site := _first_free(st["sites"])
		if site.is_empty():
			homeless.append(st)
			continue
		_lay_stone(key, site, st["rank"])
		_count_stone(st, counts, near)
	for st: Dictionary in homeless:
		var key: String = st["key"]
		var site := {}
		if not st["rescue"]:
			site = _other_biome_site(st, counts, near)
		if site.is_empty():
			state.skipped.append(key)
			print("[Serveur] Pierre de chemin %s : aucune place libre, pas posée" % key)
			continue
		var b: int = site["biome"]
		_lay_stone(key, site, int(ranks[b]))
		ranks[b] = int(ranks[b]) + 1
		counts[b] = int(counts[b]) + 1


## Compte une pierre du plan qui est là (pour l'équilibre des biomes).
func _count_stone(st: Dictionary, counts: Dictionary, near: Dictionary) -> void:
	var b: int = st["biome"]
	counts[b] = int(counts.get(b, 0)) + 1
	if WaystoneSites.keeps_near(st):
		near[b] = int(near.get(b, 0)) + 1


## Pose la pierre `key` sur `site` (socle et haut endormi) et la note.
func _lay_stone(key: String, site: Dictionary, rank: int) -> void:
	var s := Waystones.Stone.new()
	s.key = key
	s.pos = site["pos"]
	s.biome = WaystoneSites.biome_key(site["biome"])
	s.region = site["region"]
	s.offering = _offering(site["biome"], rank, site["pos"])
	s.amount = WaystoneSites.amount_of(server.save.world_seed, key, s.offering, server.rules().offering_range())
	_put(s.pos, Blocks.WAYSTONE_FOOT)
	_put(s.top(), Blocks.WAYSTONE_DORMANT)
	state.stones[key] = s
	placed_keys.append(key)


## Ce que demande la `rank`-ième pierre du biome `biome`, en `pos`.
func _offering(biome: int, rank: int, pos: Vector3i) -> String:
	return WaystoneSites.offering_of(server.save.world_seed, biome, rank) if _sources == null \
		else _sources.offering_near(biome, rank, pos)


## Pose d'un bloc au démarrage. Le terrain n'est pas encore chargé : le
## registre suffit (le générateur le lit), rien n'est mis en attente
## (World._pending) pour des chunks lointains.
func _put(cell: Vector3i, block_id: int) -> void:
	var world := _world()
	if world.is_block_loaded(cell):
		world.apply_block_change(cell, block_id)
	elif world.is_inside_world(cell):
		world.edits.set_block(cell, block_id, world.shape.block_at(cell.x, cell.y, cell.z))


## Premier site libre de `sites` (voir _volume_free), ou {}.
func _first_free(sites: Array) -> Dictionary:
	for site: Dictionary in sites:
		var pos: Vector3i = site["pos"]
		if _volume_free(Waystones.stone_guard(pos), pos, 0, pos.y + WS.WAYSTONE_HEIGHT - 1):
			return site
	return {}


## Place libre d'un autre biome du même carré pour la pierre du plan `st`,
## qui n'a pas de place dans le sien, si l'équilibre le permet (`counts`,
## `near` : pierres réellement là, sans elle) : son biome garde au moins
## WS.WAYSTONE_MIN_PER_BIOME pierres (et WS.WAYSTONE_NEAR_MIN pierres proches
## si elle en était une), le biome gagné n'en a pas plus que lui. Rend {} sinon.
func _other_biome_site(st: Dictionary, counts: Dictionary, near: Dictionary) -> Dictionary:
	var orig: int = st["biome"]
	if int(counts[orig]) < WS.WAYSTONE_MIN_PER_BIOME:
		return {}
	if WaystoneSites.keeps_near(st) and int(near[orig]) < WS.WAYSTONE_NEAR_MIN:
		return {}
	var spawn_col := WaystoneSites.spawn_column(server.spawn_point)
	var cands := WaystoneSites.candidates_in_cell(_world().shape, st["cell"], spawn_col)
	var order: Array = Biomes.LAND.duplicate()
	order.sort_custom(func(a: int, b: int) -> bool:
		return int(counts[a]) < int(counts[b]) or (counts[a] == counts[b] and Biomes.LAND.find(a) < Biomes.LAND.find(b)))
	for b: int in order:
		if b == orig or not cands.has(b) or int(counts[b]) > int(counts[orig]):
			continue
		var site := _first_free(cands[b])
		if not site.is_empty():
			return site
	return {}


## Vrai si la zone protégée `guard` ([bas, haut]) d'une structure centrée sur
## `center` (rayon `footprint` : 0 pour une pierre, 1 pour le socle de la
## Mère, haut en `top_y`) peut être posée dans ce monde :
## - aucune colonne hors du monde ni dans une zone de base ;
## - aucune modification à WS.WAYSTONE_CLEAR_RADIUS ou moins (ni maison, ni
##   trou), aucun chunk verrouillé (format plus récent) ;
## - aucun joueur sauvegardé ni radeau à WS.WAYSTONE_PLAYER_CLEARANCE ou moins.
func _volume_free(guard: Array[Vector3i], center: Vector3i, footprint: int, top_y: int) -> bool:
	var lo := guard[0]
	var hi := guard[1]
	for x in range(lo.x, hi.x + 1):
		for z in range(lo.z, hi.z + 1):
			if not WorldShape.is_inside(x, z) or server.bases.base_at(x, z) != null:
				return false
	var r := WS.WAYSTONE_CLEAR_RADIUS + footprint
	var clear_lo := Vector3i(center.x - r, lo.y - WS.WAYSTONE_CLEAR_RADIUS, center.z - r)
	var clear_hi := Vector3i(center.x + r, top_y + WS.WAYSTONE_CLEAR_RADIUS, center.z + r)
	var edits := _world().edits
	if edits.has_edits_in(clear_lo, clear_hi):
		return false
	var c_lo := ChunkEdits.chunk_of(clear_lo.min(lo))
	var c_hi := ChunkEdits.chunk_of(clear_hi.max(hi))
	for cx in range(c_lo.x, c_hi.x + 1):
		for cy in range(c_lo.y, c_hi.y + 1):
			for cz in range(c_lo.z, c_hi.z + 1):
				if edits.is_locked(Vector3i(cx, cy, cz)):
					return false
	var m := WS.WAYSTONE_PLAYER_CLEARANCE
	var box := AABB(Vector3(lo) - Vector3.ONE * m, Vector3(hi - lo + Vector3i.ONE) + Vector3.ONE * (2 * m))
	for p in _player_positions:
		if box.has_point(p):
			return false
	if server.vehicles != null and server.vehicles.covers_columns(
			Rect2i(lo.x - m, lo.z - m, hi.x - lo.x + 1 + 2 * m, hi.z - lo.z + 1 + 2 * m)):
		return false
	return true


## y du sol sous la colonne la plus basse du socle de la Mère de centre `pos`.
func _mother_ground(pos: Vector3i) -> int:
	var shape := _world().shape
	var ground := pos.y - 1
	for o: Vector3i in WS.MOTHER_SHAPE:
		if o.y == 0:
			ground = mini(ground, shape.surface_height(pos.x + o.x, pos.z + o.z) - 1)
	return ground


## Pose la Pierre-Mère à la première place libre de `candidates`
## (WaystoneSites.mother_candidates : anneau de 9 à 12, puis jusqu'à 14).
## Sans place libre (on a beaucoup bâti près du départ) : pas de bloc, le
## dénouement se fera sans (signalé dans le journal du serveur).
func _place_mother(candidates: Array[Dictionary]) -> void:
	var m := state.mother
	for c: Dictionary in candidates:
		var pos: Vector3i = c["pos"]
		var ground := _mother_ground(pos)
		var guard := Waystones.mother_guard(pos, ground)
		var heart_y: int = pos.y + WS.MOTHER_SHAPE[WS.MOTHER_SHAPE.size() - 1].y
		if not _volume_free(guard, pos, 1, heart_y):
			continue
		m.placed = true
		m.pos = pos
		m.ground = ground
		if int(c.get("leaves", 0)) > 0:
			for cell in _generated_cells(guard):
				_put(cell, Blocks.AIR)
		for cell: Vector3i in mother_cells(pos):
			_put(cell, Blocks.WAYSTONE_FOOT)
		_put(m.heart(), m.heart_block())
		return
	push_warning("Pierre-Mère : aucune place libre près du point d'arrivée, pas de bloc (le dénouement se fera sans)")


## Blocs de socle de la Mère de centre `pos` (fondation comprise : les creux
## sous le socle sont comblés, on ne creuse ni n'aplanit jamais), sans le cœur.
func mother_cells(pos: Vector3i) -> Array[Vector3i]:
	var shape := _world().shape
	var out: Array[Vector3i] = []
	var last := WS.MOTHER_SHAPE.size() - 1
	for i in WS.MOTHER_SHAPE.size():
		var o: Vector3i = WS.MOTHER_SHAPE[i]
		if i == last:
			continue
		if o.y == 0:
			for y in range(shape.surface_height(pos.x + o.x, pos.z + o.z), pos.y):
				out.append(Vector3i(pos.x + o.x, y, pos.z + o.z))
		out.append(pos + o)
	return out


## Blocs générés au-dessus du sol (feuillage) dans la zone protégée `guard`
## de la Mère : retirés à sa pose en forêt dense (aucune place dégagée),
## sinon ils resteraient coincés là où l'on ne casse rien.
func _generated_cells(guard: Array[Vector3i]) -> Array[Vector3i]:
	var shape := _world().shape
	var out: Array[Vector3i] = []
	for x in range(guard[0].x, guard[1].x + 1):
		for z in range(guard[0].z, guard[1].z + 1):
			for y in range(maxi(guard[0].y, shape.surface_height(x, z)), guard[1].y + 1):
				if Blocks.is_solid(shape.block_at(x, y, z)):
					out.append(Vector3i(x, y, z))
	return out


## Vrai si la Mère de centre `pos` a été posée dans du feuillage (même calcul
## que WaystoneSites.mother_candidates, fonction pure de la seed).
func _mother_in_leaves(pos: Vector3i) -> bool:
	var heart_dy: int = WS.MOTHER_SHAPE[WS.MOTHER_SHAPE.size() - 1].y
	return WaystoneSites.generated_in_volume(_world().shape, pos.x, pos.z, WS.MOTHER_GUARD_HALF, 1, pos.y,
		pos.y + heart_dy + WS.WAYSTONE_GUARD_ABOVE) > 0


# --- Réconciliation : waystones.json présent -----------------------------------------

## Repose les blocs qui manquent (arrêt brutal entre le fichier et les
## chunks), seulement sur une case sans modification d'un joueur ou qui porte
## l'autre état de la même pierre ; une case qui porte un autre bloc posé
## reste telle quelle (avertissement).
func _reconcile() -> void:
	for key: String in state.stones:
		var s: Waystones.Stone = state.stones[key]
		_restore(s.pos, Blocks.WAYSTONE_FOOT, [], key)
		_restore(s.top(), s.top_block(), [Blocks.WAYSTONE_DORMANT, Blocks.WAYSTONE_LIT], key)
	var m := state.mother
	if m.placed:
		for cell in mother_cells(m.pos):
			_restore(cell, Blocks.WAYSTONE_FOOT, [], WS.MOTHER_KEY)
		_restore(m.heart(), m.heart_block(), [Blocks.MOTHER_DORMANT, Blocks.MOTHER_LIT], WS.MOTHER_KEY)
		# Feuillage retiré à la pose : les cases d'air sont des modifications,
		# écrites avec les chunks. Sans modification, le générateur le remet.
		if _mother_in_leaves(m.pos):
			var edits := _world().edits
			for cell in _generated_cells(Waystones.mother_guard(m.pos, m.ground)):
				if edits.get_raw_block(cell) < 0 and not edits.is_locked_at(cell):
					_put(cell, Blocks.AIR)
					restored_cells.append(cell)
	if not restored_cells.is_empty():
		print("[Serveur] Pierres de chemin : %d bloc(s) reposé(s) (arrêt brutal avant l'écriture des chunks ?)"
			% restored_cells.size())


func _restore(cell: Vector3i, expected: int, same_stone: Array, key: String) -> void:
	var edits := _world().edits
	if edits.is_locked_at(cell):
		return
	var raw := edits.get_raw_block(cell)
	if raw == expected:
		return
	if raw < 0 or same_stone.has(raw):
		_put(cell, expected)
		restored_cells.append(cell)
		return
	conflict_cells.append(cell)
	push_warning("Pierre de chemin %s : la case %s porte un autre bloc posé (n° %d), rien n'est écrasé" % [key, cell, raw])


## Les deux fichiers ne s'écrivent pas au même moment (waystones.json tout
## de suite, world.json à la sauvegarde régulière) : après un arrêt brutal,
## ils sont remis d'accord dans les deux sens.
## - Une pierre notée dans les découvertes du monde mais pas trouvée dans
##   waystones.json devient trouvée (par ce découvreur, ce jour-là).
## - Une pierre trouvée dans waystones.json mais absente des découvertes y
##   est notée au nom de son découvreur : sinon le prochain à la voir
##   deviendrait « trouvée d'abord par… » à sa place. world.json s'écrit à la
##   prochaine sauvegarde (rejoué à chaque démarrage d'ici là).
## Vrai si waystones.json a changé.
func _reconcile_discoveries() -> bool:
	var disc := server.save.discoveries
	var cat := Waystones.JOURNAL_CATEGORY
	var changed := false
	for key: String in state.stones:
		var s: Waystones.Stone = state.stones[key]
		if s.found:
			if not s.found_by.is_empty() and disc.claim(cat, key, s.found_by, s.found_day):
				print("[Serveur] Pierre de chemin %s : trouvée d'abord par « %s » (découverte du monde reprise de %s)"
					% [key, s.found_by, WorldSave.WAYSTONES_FILE])
			continue
		if not disc.has(cat, key):
			continue
		s.found = true
		s.found_by = disc.by_of(cat, key)
		s.found_day = disc.day_of(cat, key)
		changed = true
	return changed


# --- Énigmes ------------------------------------------------------------------------

## À l'ouverture, une fois les bêtes prêtes (GameServer.start) : relit les énigmes
## du monde, puis donne chacune à une pierre, une fois par monde. Aucune pierre ne
## convient : pas d'énigme, toutes gardent leur offrande (la Pierre-Mère n'en dépend
## donc jamais).
func settle_riddles() -> void:
	if not is_active():
		return
	_review_riddles()
	if not server.rules().waystones_enabled() or state.layout_version > WS.WAYSTONE_LAYOUT_VERSION \
			or server._bases_unreadable:
		return
	_assign(StoneRiddles.MOSS_PATH, Biomes.MARSH, _moss_rank)
	if server.animal_keeper.enabled:
		_assign(StoneRiddles.DEER_FOLLOWS, Biomes.FOREST, _deer_rank)


## Place d'une pierre -> [ancre des daguets, colonnes de leur chemin jusqu'à elle] : le
## dernier trouvé (_walkable).
var _deer_ways := {}


func _review_riddles() -> void:
	for key: String in state.stones:
		_review_riddle(state.stones[key])


## Il y a toujours une façon de rallumer une pierre : sans bêtes dans cette partie,
## celle du compagnon prend son offrande ; et une énigme que le monde ne permet plus
## (une base entre l'eau et la pierre, plus de daguets à portée) s'efface pour de
## bon, la pierre prend son offrande. Vrai si elle vient de s'effacer.
func _review_riddle(s: Waystones.Stone) -> bool:
	if s.lit or not StoneRiddles.is_known(s.riddle):
		return false
	s.riddle_off = s.riddle == StoneRiddles.DEER_FOLLOWS and not server.animal_keeper.enabled
	# Bases inconnues dans cette partie : rien ne se juge.
	if s.riddle_off or server._bases_unreadable or _is_feasible(s):
		return false
	s.riddle = ""
	store_file()
	broadcast(s.key, "moved")
	return true


func _is_feasible(s: Waystones.Stone) -> bool:
	match s.riddle:
		StoneRiddles.MOSS_PATH:
			return StoneRiddles.has_way(_can_hold_moss, _is_water, Vector2i(s.pos.x, s.pos.z))
		StoneRiddles.DEER_FOLLOWS:
			return _has_deer(s.pos)
	return true


## Vrai si des daguets peuvent venir jusqu'à la pierre en `pos`. Une base se fonde en
## pleine partie : tant que le dernier chemin trouvé reste ouvert, on n'en cherche pas
## un autre (de quinze à quatre-vingts millisecondes).
func _has_deer(pos: Vector3i) -> bool:
	var near := _deer_near(pos)
	if near.any(func(herd: Dictionary) -> bool: return _is_straight(herd["anchor"], pos)):
		return true
	var ground := server.animal_keeper.ground
	var way: Array = _deer_ways.get(pos, [])
	if not way.is_empty() and near.any(func(herd: Dictionary) -> bool: return herd["anchor"] == way[0]) \
			and (way[1] as Array).all(func(c: Vector2i) -> bool: return not ground.forbidden(c, _world().shape.surface_height(c.x, c.y))):
		return true
	return not deer_herd(pos).is_empty()


## Colonne où n'importe qui peut poser de la mousse : à terre, hors des bases, des
## zones des pierres et des morceaux de monde gardés tels quels.
func _can_hold_moss(c: Vector2i) -> bool:
	var h := _world().shape.surface_height(c.x, c.y)
	var cell := Vector3i(c.x, h, c.y)
	return WorldShape.is_inside(c.x, c.y) and h >= WS.SEA_LEVEL and server.bases.base_at(c.x, c.y) == null \
		and not state.guard_contains(cell) and not _world().edits.is_locked_at(cell)


## Colonne d'eau de la seed que personne n'a comblée.
func _is_water(c: Vector2i) -> bool:
	if not WorldShape.is_inside(c.x, c.y) or _world().shape.surface_height(c.x, c.y) >= WS.SEA_LEVEL:
		return false
	var top := _world().edits.get_block(Vector3i(c.x, WS.SEA_LEVEL - 1, c.y))
	return top < 0 or top == Blocks.WATER


## La pierre endormie du biome `biome` que `rank` préfère (le plus petit ; INF :
## ne convient pas) reçoit `riddle`. Jamais une pierre déjà trouvée : on a lu ce
## qu'elle attend, on le rapporte peut-être.
func _assign(riddle: String, biome: int, rank: Callable) -> void:
	for key: String in state.stones:
		if (state.stones[key] as Waystones.Stone).riddle == riddle:
			return
	var wanted := WaystoneSites.biome_key(biome)
	var best: Waystones.Stone = null
	var best_rank := INF
	var keys := state.stones.keys()
	keys.sort()
	for key: String in keys:
		var s: Waystones.Stone = state.stones[key]
		if s.lit or s.found or s.biome != wanted or not s.riddle.is_empty() or s.unread.has("riddle") or not _can_relight(s):
			continue
		var r: float = rank.call(s)
		if r < best_rank:
			best = s
			best_rank = r
	if best != null:
		best.riddle = riddle
		store_file()


func _moss_rank(s: Waystones.Stone) -> float:
	if not _water_in_range(s.pos) or StoneRiddles.moss_path(_world().get_block, s.pos) \
			or not StoneRiddles.has_way(_can_hold_moss, _is_water, Vector2i(s.pos.x, s.pos.z)):
		return INF
	return Waystones.horizontal_distance(server.spawn_point, s.pos)


## Surtout la proximité d'un troupeau de daguets, un peu celle de l'arrivée.
func _deer_rank(s: Waystones.Stone) -> float:
	var herd := deer_herd(s.pos)
	if herd.is_empty():
		return INF
	var anchor: Vector3i = herd["anchor"]
	return Waystones.horizontal_distance(Vector3(anchor), s.pos) \
		+ 0.25 * Waystones.horizontal_distance(server.spawn_point, s.pos)


## Vrai si une bête nourrie peut aller à pied de `from` (l'ancre de son troupeau)
## jusqu'auprès de `to`, sur le relief de la seed : marches, eau, ce qui est interdit
## aux bêtes (AnimalGround.forbidden) et la longueur de sa laisse (lure_reach). Ni les
## arbres, qui se contournent, ni ce que l'on bâtit hors d'une base : cela s'enlève.
func _walkable(from: Vector3i, to: Vector3i) -> bool:
	var shape := _world().shape
	var ground := server.animal_keeper.ground
	var start := Vector2i(from.x, from.z)
	var leash := lure_length(Vector2(start), Vector2(to.x, to.z))
	var probe := func(c: Vector2i) -> int:
		if not WorldShape.is_inside(c.x, c.y) or (c - start).length_squared() > leash * leash:
			return AnimalGround.CLOSED
		var h := shape.surface_height(c.x, c.y)
		return h if h >= WS.SEA_LEVEL and not ground.forbidden(c, h) else AnimalGround.CLOSED
	# Dans un coin du carré des colonnes d'arrivée, elle est encore assez près.
	var found := AnimalPath.find(start, shape.surface_height(from.x, from.z), Vector2i(to.x, to.z), probe,
		WS.RIDDLE_PATH_NODES, floori(WS.RIDDLE_BEAST_NEAR / sqrt(2.0)))
	if found["reached"]:
		_deer_ways[to] = [from, found["path"]]
	return found["reached"]


## La règle d'avant la 0.16 : à WS.RIDDLE_HERD_STRAIGHT blocs ou moins, et tout droit
## (une marche trop haute, de l'eau ou une base l'arrêtent). Une énigme donnée d'après
## elle reste à sa pierre (_is_feasible).
func _is_straight(from: Vector3i, to: Vector3i) -> bool:
	if Waystones.horizontal_distance(Vector3(from), to) > WS.RIDDLE_HERD_STRAIGHT:
		return false
	var shape := _world().shape
	var a := Vector2(from.x + 0.5, from.z + 0.5)
	var b := Vector2(to.x + 0.5, to.z + 0.5)
	var steps := ceili(maxf(a.distance_to(b) - WS.RIDDLE_BEAST_NEAR, 0.0))
	var at := Vector2i(a.floor())
	var height := shape.surface_height(at.x, at.y)
	for i in range(1, steps + 1):
		var cell := Vector2i(a.move_toward(b, float(i)).floor())
		var next := shape.surface_height(cell.x, cell.y)
		if next < WS.SEA_LEVEL or next - height > WS.ANIMAL_MAX_STEP_UP or height - next > WS.ANIMAL_MAX_DROP \
				or server.bases.base_at(cell.x, cell.y) != null:
			return false
		height = next
	return true


## Le troupeau de daguets le plus proche de `pos` d'où une bête nourrie peut venir
## jusqu'auprès de `pos` (_deer_near) ; {} sans.
func deer_herd(pos: Vector3i) -> Dictionary:
	for herd in _deer_near(pos):
		if _walkable(herd["anchor"], pos):
			return herd
	return {}


## Les troupeaux de daguets à WS.RIDDLE_HERD_MAX blocs ou moins de `pos`, tels que ce
## monde les réveille (AnimalKeeper.herd_in), du plus proche au plus loin.
func _deer_near(pos: Vector3i) -> Array[Dictionary]:
	var near: Array = [] # [distance, x, z, troupeau]
	var home := HerdSites.cell_of(pos.x, pos.z)
	var span := ceili(WS.RIDDLE_HERD_MAX / WS.ANIMAL_CELL)
	for x in range(-span, span + 1):
		for z in range(-span, span + 1):
			var herd := server.animal_keeper.herd_in(home + Vector2i(x, z))
			if herd.is_empty() or herd["species"] != StoneRiddles.DEER:
				continue
			var d := Waystones.horizontal_distance(Vector3(herd["anchor"]), pos)
			if d <= WS.RIDDLE_HERD_MAX:
				near.append([d, x, z, herd])
	near.sort_custom(func(a: Array, b: Array) -> bool:
		return a[0] < b[0] or (a[0] == b[0] and (a[1] < b[1] or (a[1] == b[1] and a[2] < b[2]))))
	var out: Array[Dictionary] = []
	for e: Array in near:
		out.append(e[3])
	return out


## Jusqu'où une bête nourrie de l'espèce `species`, dont le troupeau vit en `center`,
## peut s'éloigner pour rejoindre une pierre qui l'attend ; 0 sinon.
func lure_reach(center: Vector2, species: String) -> float:
	var reach := 0.0
	if species != StoneRiddles.DEER or not is_active():
		return reach
	for key: String in state.stones:
		var s: Waystones.Stone = state.stones[key]
		if s.riddle != StoneRiddles.DEER_FOLLOWS or s.lit or not Waystones.has_riddle(s):
			continue
		var at := Vector2(s.pos.x + 0.5, s.pos.z + 0.5)
		if center.distance_to(at) <= WS.RIDDLE_HERD_MAX + 1.0:
			reach = maxf(reach, lure_length(center, at))
	return reach


## Laisse d'une bête du troupeau en `center` qu'attend une pierre en `at` : de quoi
## la rejoindre en contournant.
static func lure_length(center: Vector2, at: Vector2) -> float:
	return center.distance_to(at) + WS.RIDDLE_DETOUR


## Vrai si l'eau la plus proche de `pos` (celle de la seed) est ni trop près, ni
## trop loin pour un chemin.
func _water_in_range(pos: Vector3i) -> bool:
	var shape := _world().shape
	var r := WS.RIDDLE_WATER_MAX
	var near := r + 1
	for x in range(-r, r + 1):
		for z in range(-r, r + 1):
			var d := maxi(absi(x), absi(z))
			if d < near and shape.surface_height(pos.x + x, pos.z + z) < WS.SEA_LEVEL:
				near = d
	return near >= WS.RIDDLE_WATER_MIN and near <= r


## Ce que la pierre à énigme répond à `p` : sa gravure, et un indice plus clair à
## chaque retour (StoneRiddles.told). Revenir, c'est s'être éloigné, ou la nuit tombée, ou
## le jour levé ; relire sans bouger redit la même chose : l'énigme lui reste.
func _riddle_word(p: ServerPlayer, s: Waystones.Stone) -> String:
	var id := _reading_id(p, s)
	var night := NightRest.is_night(server.world_time)
	var now := Reading.NIGHT if night else Reading.DAY
	var last: Array = _riddle_reads.get(id, [-1, Reading.AWAY])
	var back: int = last[0] + int(last[1] != now)
	_riddle_reads[id] = [back, now]
	return StoneRiddles.told(s.riddle, back, night,
		s.riddle == StoneRiddles.MOSS_PATH and not StoneRiddles.foot_moss(_world().get_block, s.pos).is_empty())


static func _reading_id(p: ServerPlayer, s: Waystones.Stone) -> String:
	return p.key + " " + s.riddle


## L'énigme résolue près de `p` rallume la pierre à son nom. Loin d'elle, il y reviendra.
func _check_riddles(p: ServerPlayer) -> void:
	for key: String in state.stones:
		var s: Waystones.Stone = state.stones[key]
		var id := _reading_id(p, s)
		if _riddle_reads.has(id) and Waystones.horizontal_distance(p.position, s.pos) > WS.RIDDLE_AWAY:
			_riddle_reads[id][1] = Reading.AWAY
		if s.lit or not Waystones.has_riddle(s) \
				or Waystones.horizontal_distance(p.position, s.pos) > WS.WAYSTONE_WITNESS_DISTANCE \
				or not _can_relight(s) \
				or not _solved(s, p):
			continue
		relight(key, p)
		server.save.store_player(p.key, p.to_dict())


func _solved(s: Waystones.Stone, p: ServerPlayer) -> bool:
	match s.riddle:
		StoneRiddles.MOSS_PATH:
			if _no_path.has(s.key) or not NightRest.is_night(server.world_time):
				return false
			if StoneRiddles.moss_path(_world().get_block, s.pos):
				return true
			_no_path[s.key] = true
		StoneRiddles.DEER_FOLLOWS:
			var at := Vector3(s.pos) + Vector3(0.5, 0.0, 0.5)
			# Nourri au pied de la pierre, il n'a encore suivi personne.
			for b in server.animal_keeper.beasts_near(at, WS.RIDDLE_BEAST_NEAR):
				if b.herd.def["key"] == StoneRiddles.DEER and AnimalKeeper.follows(b, p.key) \
						and b.followed >= WS.ANIMAL_FOLLOW_NOTED:
					return true
	return false


# --- Sauvegarde et réseau -----------------------------------------------------------

## Écrit waystones.json, puis les chunks modifiés (dans cet ordre : après un
## arrêt brutal entre les deux, la réconciliation repose les blocs). Rien
## sans état (illisible, pose reportée, règle fausse).
func store_now() -> Error:
	if not is_active():
		return OK
	var err := store_file()
	if err == OK:
		err = server.store_blocks()
	if err != OK:
		push_error("Sauvegarde des pierres de chemin impossible : %s" % error_string(err))
	return err


## Écrit waystones.json seul (sauvegarde régulière : GameServer.save_all).
func store_file() -> Error:
	if not is_active():
		return OK
	return server.save.store_waystones(state.to_save())


## world_info["waystones"] : les pierres et la Mère ; sans état, aucune.
func network_state() -> Dictionary:
	if not is_active():
		return {"stones": [], "mother": null}
	return state.to_network()


## Cap du premier regard d'un joueur qui arrive en `at` : la Pierre-Mère, à
## quelques blocs, plutôt qu'un pré au hasard. Sans elle : le nord.
func first_look(at: Vector3) -> float:
	if state == null or state.mother == null or not state.mother.placed:
		return 0.0
	var to := Vector3(state.mother.pos) + Vector3(0.5, 0.0, 0.5) - at
	return atan2(-to.x, -to.z)


# --- Règles ------------------------------------------------------------------------

## Raison du refus de casser ou de poser en `cell` (zone protégée), ou "".
func build_refusal(cell: Vector3i) -> String:
	if state != null and state.guard_contains(cell):
		return GUARD_REFUSAL
	return ""


## Joueur coincé (dernier filet) : une position sauvegardée dans un bloc
## solide d'une pierre ou de sa zone protégée est remontée au-dessus
## (World.standing_y). Vrai s'il a été déplacé. Debout sur le sol montré, un peu sous la
## face des blocs, il n'est coincé dans rien : ses pieds se lisent dans le repère de la grille.
func unstick(p: ServerPlayer) -> bool:
	if state == null:
		return false
	var feet := Vector3i((p.position + Vector3.UP * (_world().shift_to_grid(p.position) + WS.SHOWN_TOUCH)).floor())
	for cell: Vector3i in [feet, feet + Vector3i.UP]:
		if state.guard_contains(cell) and Blocks.is_solid(_world().get_block(cell)):
			var y := _world().standing_y(feet.x, feet.z)
			p.position = Vector3(p.position.x, y, p.position.z)
			print("[Serveur] « %s » était dans une pierre de chemin : remonté en %s" % [p.nickname, p.position])
			return true
	return false



# --- Trouver et rallumer (étape 4) ---------------------------------------------------

## Clé de la pierre dont la colonne (socle compris) contient `cell`, "" sinon
## (ou sans état).
func stone_at(cell: Vector3i) -> String:
	return state.stone_at_column(cell) if is_active() else ""


## Relevé du joueur `p` (JournalKeeper, avec la contrée, au plus une fois
## par seconde) : chaque pierre à WS.WAYSTONE_FOUND_DISTANCE ou moins est
## trouvée (son carnet, le monde) et, rallumée, lui fait lire son fragment
## s'il ne l'a pas encore (même s'il avait trouvé la pierre endormie avant
## qu'un autre la rallume). La Pierre-Mère s'y note aussi ; sans bloc, dès
## le premier relevé.
## Les rochers des filons s'y lisent aussi, et le temps de recherche s'y compte
## (`elapsed` : secondes depuis le relevé d'avant de ce joueur).
func player_sampled(p: ServerPlayer, elapsed := WS.JOURNAL_SAMPLE_INTERVAL) -> void:
	if not is_active():
		return
	proximity_checks += 1
	for key in state.stones_within(p.position, WS.WAYSTONE_FOUND_DISTANCE):
		see_stone(p, key)
		read_fragment(p, key)
	var m := state.mother
	if not m.placed or Waystones.horizontal_distance(p.position, m.pos) <= WS.WAYSTONE_FOUND_DISTANCE:
		var at: Array = [m.pos.x, m.pos.z] if m.placed else []
		server.journal_keeper.note(p, Journal.PIERRES, WS.MOTHER_KEY, {Journal.ENTRY_AT: at} if m.placed else {})
	_stroll(p, elapsed)
	_search(p, _read_veins(p), elapsed)
	_check_riddles(p)


## Rochers à WS.VEIN_READ_DISTANCE ou moins de `p` (en 3D : rien en volant
## haut), s'ils se montrent et que leur pierre dort : « Un premier filon » dans
## son carnet ; un rocher que personne n'a noté l'est pour tous (le signe du
## filon s'efface de la carte, le trait y vient, le temps de recherche repart de
## zéro), et lui seul en reçoit la phrase. Rend la pierre, pas encore trouvée,
## dont il vient de lire un rocher, "" sinon.
func _read_veins(p: ServerPlayer) -> String:
	var read := ""
	for key: String in state.veins:
		var s: Waystones.Stone = state.stones[key]
		if s.lit:
			continue
		for r: Dictionary in state.veins[key]:
			var pos: Vector3i = r["pos"]
			if p.position.distance_to(VeinRocks.middle(pos)) > WS.VEIN_READ_DISTANCE or not shows_rock(r):
				continue
			server.journal_keeper.note(p, Journal.ETAPES, Journal.FIRST_VEIN)
			if s.found:
				continue
			read = key
			if s.has_seen(pos.x, pos.z):
				continue
			var circled := Waystones.hint_of(s) == Waystones.Hint.VEIN
			s.seen.append([pos.x, pos.z, r["heading"], VeinSites.form(r["rank"])])
			s.restart_search()
			_compute_zone(s)
			store_file()
			broadcast(key, "vein")
			circled = circled and Waystones.hint_of(s) == Waystones.Hint.NONE
			server.game.receive_message.rpc_id(p.peer_id,
				(VEIN_NOTED_CIRCLE if circled else VEIN_NOTED) % Waystones.of_region(s.region))
	return read


## Le joueur `p` cherche une seule pierre à la fois : celle du cercle le plus
## proche où il se trouve ; hors de tout cercle, celle du rocher qu'il vient de
## lire (`read`) ; sinon la dernière, où qu'il s'égare. `elapsed` secondes de plus
## pour elle, une seule fois à plusieurs, s'il marche (_is_strolling) et jamais
## dans une base ; au bout de WS.VEIN_PATIENCE sans nouveau rocher, la carte se
## précise.
func _search(p: ServerPlayer, read: String, elapsed: float) -> void:
	if state.veins.is_empty():
		return # un monde sans rochers ne fait rien chercher
	var key := _circle_at(p.position)
	if key.is_empty():
		key = read if not read.is_empty() else str(_searching.get(p.key, ""))
	var s: Waystones.Stone = state.stones.get(key)
	if s == null or s.found or s.lit:
		_searching.erase(p.key)
		return
	_searching[p.key] = key
	if not _counts_for(p, key):
		return
	s.searched += elapsed
	if s.searched >= Waystones.patience_of(s):
		_give_help(s)


## Pierre dont le cercle affiché contient `at` (la plus proche du centre ; à
## égalité, la plus petite clé), "" sinon.
func _circle_at(at: Vector3) -> String:
	var best := ""
	var best_d := INF
	for key: String in state.stones:
		var s: Waystones.Stone = state.stones[key]
		if Waystones.hint_of(s) == Waystones.Hint.NONE:
			continue
		var d := s.zone.distance_to(Vector2(at.x, at.z))
		if d <= s.radius and (d < best_d or (d == best_d and key < best)):
			best = key
			best_d = d
	return best


## Vrai si c'est le temps de `p` qui compte pour la pierre `key` : de ceux qui la
## cherchent en marchant, hors d'une base, le premier arrivé (une minute à trois
## reste une minute).
func _counts_for(p: ServerPlayer, key: String) -> bool:
	if not _is_strolling(p) or _is_home(p):
		return false
	for id: int in server.players:
		var other: ServerPlayer = server.players[id]
		if id < p.peer_id and _searching.get(other.key) == key and _is_strolling(other) and not _is_home(other):
			return false
	return true


## Marche de `p` relevée : le repère le suit dès qu'il s'en éloigne assez. Au
## premier relevé, il arrive : il ne marche pas encore.
func _stroll(p: ServerPlayer, elapsed: float) -> void:
	var at := Vector2(p.position.x, p.position.z)
	if not _strolls.has(p.key):
		_strolls[p.key] = [at, INF]
	elif at.distance_to(_strolls[p.key][0]) >= WS.VEIN_SEARCH_STEP:
		_strolls[p.key] = [at, 0.0]
	else:
		_strolls[p.key][1] += elapsed


## Il entre, ou le serveur l'a déplacé : il n'a pas marché jusqu'ici.
func forget_stroll(p: ServerPlayer) -> void:
	_strolls.erase(p.key)


func _is_strolling(p: ServerPlayer) -> bool:
	return _strolls.has(p.key) and _strolls[p.key][1] < WS.VEIN_SEARCH_PAUSE


func _is_home(p: ServerPlayer) -> bool:
	return server.bases.base_at(floori(p.position.x), floori(p.position.z)) != null


## Coup de pouce : le cercle passe à la pierre, puis se resserre. Une pierre pas
## encore révélée (son filon lu par hasard) l'est alors.
func _give_help(s: Waystones.Stone) -> void:
	s.restart_search(Waystones.next_help(s))
	s.revealed = true
	_compute_zone(s)
	store_file()
	broadcast(s.key, "help")
	for id: int in server.players:
		if _searching.get((server.players[id] as ServerPlayer).key) == s.key:
			server.game.receive_message.rpc_id(id, MAP_CLEARER)


## `p` voit la pierre `key` : notée dans son carnet (la première fois, « trouvée
## d'abord par » s'il est le premier) ; la première fois pour le monde, elle
## devient « trouvée » (waystones.json écrit tout de suite) et la carte de
## chacun la montre (receive_waystone(…, "found")). `announce` faux : pas
## d'annonce séparée (le rallumage en cours la porte).
func see_stone(p: ServerPlayer, key: String, announce := true) -> void:
	var s: Waystones.Stone = state.stones.get(key)
	if s == null:
		return
	if not s.found:
		s.found = true
		s.found_by = p.nickname
		s.found_day = _day()
		store_file()
		if announce:
			broadcast(key, "found")
	server.journal_keeper.note(p, Journal.PIERRES, key, {Journal.ENTRY_AT: [s.pos.x, s.pos.z]})


## Fragment de la pierre `key` (rallumée) noté dans le carnet de `p`, s'il
## ne l'a pas encore (une gravure partagée par deux pierres ne l'est qu'une
## fois : à la première).
func read_fragment(p: ServerPlayer, key: String) -> void:
	var s: Waystones.Stone = state.stones.get(key)
	if s == null or not s.lit or s.fragment.is_empty():
		return
	server.journal_keeper.note(p, Journal.FRAGMENTS, s.fragment, {Journal.ENTRY_STONE: key})


## Raison du refus de l'offrande de `p` à la pierre `key` (texte montré tel
## quel), "" si elle est acceptée. Rien n'est retiré ici.
func offer_refusal(p: ServerPlayer, key: String) -> String:
	if not is_active():
		return OFFER_ASLEEP
	var s: Waystones.Stone = state.stones.get(key)
	if s == null:
		return OFFER_NOT_A_STONE
	if s.lit:
		return OFFER_LIT
	if not _top_dormant(s):
		return OFFER_CONFLICT
	if Waystones.has_riddle(s):
		return RIDDLE_FADED if _review_riddle(s) else _riddle_word(p, s)
	var id := Waystones.offering_id(s)
	if id < 0:
		return OFFER_UNKNOWN
	if not p.inventory.has(id, s.amount):
		return OFFER_NEED % Waystones.need_text(id, s.amount, p.inventory.get_count(id))
	return ""


## Réponse à une offrande faite à `cell`, qui n'est la colonne d'aucune
## pierre de ce jeu : un bloc de pierre d'une pierre gardée telle quelle
## (pack absent) est expliqué ; la Pierre-Mère (socle, fondation, cœur :
## écoutée chez le client) et le reste ne sont pas une pierre, sans message.
func stray_offer_refusal(cell: Vector3i) -> String:
	if not is_active() or not Waystones.is_stone_block(_world().get_block(cell)):
		return OFFER_NOT_A_STONE
	if state.is_mother_block(cell) or state.is_under_mother(cell):
		return OFFER_NOT_A_STONE
	return OFFER_FOREIGN


## Vrai si le haut de la pierre `s` porte bien son bloc endormi. Une case en
## conflit (un autre bloc posé, gardé au démarrage, voir _restore) n'est
## jamais remplacée : un bloc posé ou inconnu n'est jamais perdu.
func _top_dormant(s: Waystones.Stone) -> bool:
	return _world().edits.get_raw_block(s.top()) == Blocks.WAYSTONE_DORMANT


## Vrai si le haut de `s` peut s'allumer : son bloc endormi, dans un morceau de monde
## que ce jeu sait écrire.
func _can_relight(s: Waystones.Stone) -> bool:
	return _top_dormant(s) and not _world().edits.is_locked_at(s.top())


## Rallume la pierre `key` au nom de `p` (l'offrande, s'il y en a une, est
## déjà retirée : c'est la fonction interne de GameServer.handle_offer ;
## rien si elle brûle déjà ou si son haut porte un autre bloc, voir
## offer_refusal) :
## - état : rallumée, par qui, quel jour, son fragment (le suivant du fil
##   du monde), trouvée si elle ne l'était pas, et la voisine révélée ;
## - le haut de la pierre s'allume (diffusé), waystones.json puis les chunks
##   écrits tout de suite ;
## - receive_waystone(…, "lit") à tous, et (…, "revealed") pour la voisine ;
##   un message pour le donneur et un pour les autres ;
## - carnet : le donneur d'abord (la pierre, son fragment, « Rallumer une
##   pierre », « Première lueur »), puis les témoins à
##   WS.WAYSTONE_WITNESS_DISTANCE ou moins (la pierre et le fragment).
func relight(key: String, p: ServerPlayer) -> void:
	var s: Waystones.Stone = state.stones.get(key)
	if s == null or s.lit:
		return
	if not _top_dormant(s):
		push_warning("Pierre de chemin %s : son haut porte un autre bloc, pas rallumée (rien n'est écrasé)" % key)
		return
	s.lit = true
	s.lit_by = p.nickname
	s.lit_day = _day()
	s.fragment = state.take_fragment(s.region)
	if not s.found:
		s.found = true
		s.found_by = p.nickname
		s.found_day = s.lit_day
	var neighbor := state.neighbor_to_reveal(key)
	if neighbor != "":
		_reveal(state.stones[neighbor], Vector2i(s.pos.x, s.pos.z))
	server._set_block(s.top(), Blocks.WAYSTONE_LIT)
	store_now()
	broadcast(key, "lit")
	if neighbor != "":
		broadcast(neighbor, "revealed")
	var others := LIT_OTHERS % [p.nickname, Waystones.stone_name(s).to_lower()]
	for id: int in server.players:
		server.game.receive_message.rpc_id(id, LIT_SELF if id == p.peer_id else others)
	print("[Serveur] « %s » rallume la pierre de chemin %s (%s)" % [p.nickname, key, s.fragment])
	see_stone(p, key, false)
	read_fragment(p, key)
	server.journal_keeper.note(p, Journal.SAVOIR_FAIRE, Journal.RELIGHT_STONE)
	server.journal_keeper.note(p, Journal.ETAPES, Journal.FIRST_STONE)
	for w in witnesses(key, p):
		see_stone(w, key, false)
		read_fragment(w, key)
	relit.emit(key, p.nickname)
	check_mother()


## Les témoins d'un rallumage : les joueurs présents, sauf le donneur, à
## WS.WAYSTONE_WITNESS_DISTANCE blocs ou moins de la pierre (distance
## horizontale au milieu de sa colonne), par ordre de connexion.
func witnesses(key: String, donor: ServerPlayer) -> Array[ServerPlayer]:
	var out: Array[ServerPlayer] = []
	var s: Waystones.Stone = state.stones.get(key)
	if s == null:
		return out
	var ids := server.players.keys()
	ids.sort()
	for id: int in ids:
		var w: ServerPlayer = server.players[id]
		if w != donor and Waystones.horizontal_distance(w.position, s.pos) <= WS.WAYSTONE_WITNESS_DISTANCE:
			out.append(w)
	return out


## Diffuse l'entrée de la pierre `key` à tous les joueurs (événement
## "found", "revealed", "lit", "vein" : un rocher de son filon noté, "help" :
## son cercle se précise, ou "moved" : il entourait un rocher qui ne se montre
## plus).
func broadcast(key: String, event: String) -> void:
	var s: Waystones.Stone = state.stones.get(key)
	if s == null:
		return
	var entry := s.to_network()
	for id: int in server.players:
		server.game.receive_waystone.rpc_id(id, entry, event)


# --- La Pierre-Mère s'embrase (étape 7) ---------------------------------------------

## Embrase la Pierre-Mère si les pierres rallumées couvrent les cinq biomes
## terrestres (Waystones.mother_ready) et qu'elle dort encore : une seule
## fois par monde (une pierre rallumée ensuite n'y change rien). `startup` :
## au démarrage (réconciliation d'un monde rouvert), avant toute arrivée.
## Vrai si elle vient de s'embraser.
## - état : embrasée, jour et heure du monde, ceux qui ont rallumé une pierre
##   (Waystones.participants), et les absents : les joueurs déjà venus dans
##   ce monde (fichiers des joueurs) qui ne sont pas là ;
## - le cœur s'embrase (s'il porte bien le cœur endormi : un autre bloc posé
##   n'est jamais écrasé ; sans bloc, le dénouement se fait sans) ;
##   waystones.json puis les chunks écrits tout de suite ;
## - receive_mother(…, "lit") à tous ; l'étape « La Pierre-Mère » et son
##   épilogue dans le carnet de chaque présent (sauvegardé tout de suite).
func check_mother(startup := false) -> bool:
	if not is_active() or state.mother.lit or not state.mother_ready():
		return false
	var m := state.mother
	m.lit = true
	m.lit_day = _day()
	m.lit_time = server.world_time
	m.participants = state.participants()
	m.absent_keys = absent_keys()
	if m.placed:
		var heart := m.heart()
		var edits := _world().edits
		var raw := edits.get_raw_block(heart)
		# (Déjà embrasé : rien à faire.)
		if raw != Blocks.MOTHER_LIT:
			if edits.is_locked_at(heart) or raw != Blocks.MOTHER_DORMANT:
				push_warning("Pierre-Mère : son cœur %s porte un autre bloc, il n'est pas remplacé (elle s'embrase quand même)"
					% heart)
			elif startup:
				_put(heart, Blocks.MOTHER_LIT)
			else:
				server._set_block(heart, Blocks.MOTHER_LIT)
	store_now()
	var entry := m.to_network()
	for id: int in server.players:
		server.game.receive_mother.rpc_id(id, entry, "lit")
	print("[Serveur] La Pierre-Mère s'embrase (jour %d) ; rallumées par %s ; %d absent(s)"
		% [m.lit_day, ", ".join(m.participants), m.absent_keys.size()])
	var ids := server.players.keys()
	ids.sort()
	for id: int in ids:
		var p: ServerPlayer = server.players[id]
		if server.journal_keeper.note(p, Journal.ETAPES, Journal.MOTHER_LIT, epilogue_entry(p, false)):
			server.save.store_player(p.key, p.to_dict())
	mother_lit.emit()
	return true


## Clés (noms de fichiers) des joueurs déjà venus dans ce monde qui ne sont
## pas là maintenant.
func absent_keys() -> Array[String]:
	var present := {}
	for id: int in server.players:
		present[(server.players[id] as ServerPlayer).key.validate_filename()] = true
	var out: Array[String] = []
	for key in server.save.player_keys():
		if not present.has(key):
			out.append(key)
	out.sort()
	return out


## L'épilogue de `p` (entrée de l'étape « La Pierre-Mère ») : jour de
## l'embrasement, contrées où les pierres brûlent, pierres rallumées, ses
## distances à pied et en radeau, ceux qui ont rallumé une pierre ; `absent` :
## il n'était pas là ce soir-là.
func epilogue_entry(p: ServerPlayer, absent: bool) -> Dictionary:
	var m := state.mother
	return {
		Journal.ENTRY_LIT_DAY: m.lit_day,
		Journal.ENTRY_REGIONS: state.lit_regions(),
		Journal.ENTRY_LIT_COUNT: state.lit_count(),
		Journal.ENTRY_ON_FOOT: p.journal.stat(Journal.STAT_ON_FOOT),
		Journal.ENTRY_BY_RAFT: p.journal.stat(Journal.STAT_BY_RAFT),
		Journal.ENTRY_PARTICIPANTS: m.participants.duplicate(),
		Journal.ENTRY_ABSENT: absent,
	}


## Un joueur vient d'entrer (GameServer._add_player, APRÈS world_info) : s'il
## était absent quand la Pierre-Mère s'est embrasée (absent_keys), il reçoit
## l'étape et l'épilogue « absent » (receive_journal_entry : « Pendant ton
## absence… » chez lui), datée du jour de l'embrasement, une seule fois (le
## carnet ne réécrit jamais une entrée), sauvegardé tout de suite. Un joueur
## venu après, ou présent ce soir-là, ne reçoit rien.
func player_entered(p: ServerPlayer) -> void:
	forget_stroll(p)
	if not is_active():
		return
	var m := state.mother
	if not m.lit or not m.absent_keys.has(p.key.validate_filename()):
		return
	if server.journal_keeper.note(p, Journal.ETAPES, Journal.MOTHER_LIT, epilogue_entry(p, true), true, m.lit_day):
		server.save.store_player(p.key, p.to_dict())
		print("[Serveur] « %s » apprend l'embrasement de la Pierre-Mère (absent le jour %d)" % [p.nickname, m.lit_day])
