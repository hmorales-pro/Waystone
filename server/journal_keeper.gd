class_name JournalKeeper
extends Node
## Le carnet de route (jalon 8), tenu par le serveur seul : nœud enfant de
## GameServer, qui l'appelle à chaque événement accepté (voir le tableau du
## plan, docs/plan_jalon8.md §5.3). Logique pure dans core/journal.gd.
##
## - Chaque joueur a son carnet (ServerPlayer.journal, dans players/<clé>.json).
## - Le monde garde « découvert d'abord par… » (WorldSave.discoveries, dans
##   world.json) et « had_guests » (un second pseudo est entré).
## - Chaque nouvelle entrée est envoyée au joueur (receive_journal_entry) ;
##   la première découverte du monde, à tous (receive_discovery), juste avant.
## - La contrée sous chaque joueur est relevée au plus une fois par
##   WS.JOURNAL_SAMPLE_INTERVAL, et notée quand elle reste la même pendant
##   WS.JOURNAL_REGION_DWELL ; les pierres de chemin proches aussi
##   (WaystoneKeeper.player_sampled, jalon 9), et les bêtes
##   (AnimalKeeper.player_sampled, jalon 10).
## - Une entrée peut porter des faits (note_fact, bêtes), notés une fois
##   chacun et envoyés au joueur (receive_journal_fact).

## Émis à chaque nouvelle entrée (`first` : première découverte du monde).
signal noted(peer_id: int, category: String, key: String, first: bool)

var server: GameServer
## Relevés de contrée faits depuis le démarrage (tests : au plus un par
## intervalle et par joueur).
var samples_taken := 0
## peer_id -> RegionWatch.
var _watches := {}
## peer_id -> instant (ms) de la dernière réponse à request_journal.
var _last_request := {}


## Relevé de la contrée d'un joueur : temps depuis le dernier relevé,
## contrée vue au dernier relevé, et depuis combien de temps (s).
class RegionWatch:
	var timer := 0.0
	var candidate := ""
	var dwell := 0.0


func _day() -> int:
	return DayCycle.day_number(server.world_time)


# --- Arrivée et départ -------------------------------------------------------------------

## Un joueur entre (sa sauvegarde est chargée, il est dans server.players,
## world_info pas encore envoyé : ce qui est noté ici lui arrive avec).
## Joueur d'avant le carnet : son carnet est repris de ce qu'il a déjà.
## Puis le jour de voyage est compté, et « had_guests » mis à jour.
func player_joined(p: ServerPlayer) -> void:
	_watches[p.peer_id] = RegionWatch.new()
	if p.journal_missing:
		migrate_veteran(p)
		p.journal_missing = false
	count_day(p, false)
	_check_guests(p)


func player_left(peer_id: int) -> void:
	_watches.erase(peer_id)
	_last_request.erase(peer_id)


## Vrai si le joueur `peer_id` peut recevoir son carnet maintenant (`now_ms`) :
## au plus une fois par WS.JOURNAL_REQUEST_INTERVAL. Retient l'instant si oui.
func allow_request(peer_id: int, now_ms: int) -> bool:
	if _last_request.has(peer_id) and now_ms - int(_last_request[peer_id]) < int(WS.JOURNAL_REQUEST_INTERVAL * 1000.0):
		return false
	_last_request[peer_id] = now_ms
	return true


## Joueur d'avant le carnet (sauvegarde sans « journal », avec une
## position) : matières de son inventaire, base fondée s'il en possède une,
## contrée où il se trouve ; plus de pistes. Aucune découverte n'est
## réclamée (elles commencent à la mise à jour), rien n'est annoncé.
func migrate_veteran(p: ServerPlayer) -> void:
	var day := _day()
	var entry := {Journal.ENTRY_DAY: day}
	var held := p.inventory.to_network()
	for text: String in held:
		var e: Variant = Items.entry_of_saved(text)
		if int(held[text]) > 0 and Journal.is_material(e):
			p.journal.note(Journal.MATIERES, Items.entry_save_key(e), entry)
	if server.bases != null and server.bases.count_of(p.key) > 0:
		p.journal.note(Journal.SAVOIR_FAIRE, Journal.FOUND_BASE, entry)
	var region := region_at(p.position)
	if not region.is_empty():
		var at := {Journal.ENTRY_AT: [floori(p.position.x), floori(p.position.z)]}
		at.merge(entry)
		p.journal.note(Journal.CONTREES, region, at)
	p.journal.pistes_done = true
	print("[Serveur] Carnet de « %s » repris de sa partie d'avant le carnet" % p.nickname)


## Compte un jour de voyage si le joueur n'a pas encore été là ce jour du
## monde (1 à sa première arrivée) ; « Une semaine sur l'île » au
## WS.JOURNAL_WEEK_DAYS-ième. `send` : l'étape lui est envoyée tout de suite.
func count_day(p: ServerPlayer, send := true) -> void:
	var day := _day()
	if p.journal.last_day >= day:
		return
	p.journal.last_day = day
	p.journal.add_stat(Journal.STAT_DAYS, 1)
	if p.journal.stat(Journal.STAT_DAYS) >= WS.JOURNAL_WEEK_DAYS:
		note(p, Journal.ETAPES, Journal.ONE_WEEK, {}, send)


## « had_guests » passe à vrai dès qu'un second pseudo entre dans le monde ;
## les joueurs déjà là l'apprennent (receive_had_guests), celui qui entre le
## recevra avec world_info.
func _check_guests(p: ServerPlayer) -> void:
	var save := server.save
	if save.had_guests or not _has_other_player(p):
		return
	save.had_guests = true
	for id: int in server.players:
		if id != p.peer_id:
			server.game.receive_had_guests.rpc_id(id)


## Vrai si un autre pseudo que celui de `p` est déjà venu ou est là.
func _has_other_player(p: ServerPlayer) -> bool:
	var own := p.key.validate_filename()
	for key in server.save.player_keys():
		if key != own:
			return true
	for id: int in server.players:
		if (server.players[id] as ServerPlayer).key != p.key:
			return true
	return false


# --- Noter -------------------------------------------------------------------------------

## Note `key` dans la catégorie `cat` du carnet de `p` (jour du monde,
## champs de `extra`). Nouvelle : réclamée comme découverte du monde (la
## première est annoncée à tous), puis envoyée au joueur (sauf `send` faux :
## elle lui arrivera avec world_info). Vrai si elle est nouvelle. `on_day` :
## jour à inscrire s'il est passé (> 0), sinon aujourd'hui (l'étape « La
## Pierre-Mère » d'un absent porte le jour de l'embrasement, pas celui de
## son retour : tampon, journal daté et épilogue disent le même jour).
func note(p: ServerPlayer, cat: String, key: String, extra: Dictionary = {}, send := true, on_day := 0) -> bool:
	if p.journal.has(cat, key):
		return false
	var day := _day()
	if on_day > 0:
		day = mini(on_day, day)
	var entry := extra.duplicate(true)
	entry[Journal.ENTRY_DAY] = day
	if not p.journal.note(cat, key, entry):
		return false
	var first := not Journal.PRIVATE_KEYS.has(key) and server.save.discoveries.claim(cat, key, p.nickname, day)
	# La découverte part avant l'entrée : sur le même canal fiable (donc
	# ordonné), le joueur la reçoit au plus tard avec elle ; une entrée
	# nouvelle n'est jamais montrée sans son « découvert d'abord par… ».
	if first:
		for id: int in server.players:
			server.game.receive_discovery.rpc_id(id, cat, key, p.nickname, day)
	var present: bool = server.players.get(p.peer_id) == p
	if send and present and CarnetContent.has_entry(cat, key):
		server.game.receive_journal_entry.rpc_id(p.peer_id, cat, key, entry)
	noted.emit(p.peer_id, cat, key, first)
	if cat == Journal.CONTREES and p.journal.has_all_land_regions():
		note(p, Journal.ETAPES, Journal.ALL_REGIONS, {}, send)
	if cat == Journal.BETES and p.journal.has_all_animals(server.animal_keeper.registry):
		note(p, Journal.ETAPES, Journal.ALL_ANIMALS, {}, send)
	return true


## Note le fait `fact` (Journal.FACT_CLOSE…) dans l'entrée `key` de la
## catégorie `cat`, au jour du monde ; l'entrée d'abord si elle manque (champs
## de `extra`). Nouveau : envoyé au joueur, toujours après l'entrée (même
## canal fiable). Vrai s'il est nouveau.
func note_fact(p: ServerPlayer, cat: String, key: String, fact: String, extra: Dictionary = {}) -> bool:
	note(p, cat, key, extra)
	var day := _day()
	if not p.journal.note_fact(cat, key, fact, day):
		return false
	if server.players.get(p.peer_id) == p and CarnetContent.has_entry(cat, key):
		server.game.receive_journal_fact.rpc_id(p.peer_id, cat, key, fact, day)
	return true


## Savoir-faire d'un geste accepté (Journal.FOUND_BASE…).
func gesture(p: ServerPlayer, key: String) -> void:
	note(p, Journal.SAVOIR_FAIRE, key)


## Bloc cassé, ramassé dans l'inventaire : la matière, et « ramassés » +1.
func block_gathered(p: ServerPlayer, block_id: int, amount: int = 1) -> void:
	var drop := Blocks.drop_of(block_id)
	p.journal.add_stat(Journal.STAT_GATHERED, amount)
	if Journal.is_material(drop):
		note(p, Journal.MATIERES, Blocks.text_key(drop))


## Objet reçu (glané…) : le premier de chaque sorte est une matière.
func item_gained(p: ServerPlayer, key: String) -> void:
	if Journal.is_material(key):
		note(p, Journal.MATIERES, key)


## Bloc posé : « posés » +1 ; un bloc qui éclaire (hors totem) : « Allumer
## la nuit ».
func block_placed(p: ServerPlayer, block_id: int) -> void:
	p.journal.add_stat(Journal.STAT_PLACED, 1)
	if block_id != Blocks.TOTEM and not Blocks.light_of(block_id).is_empty():
		note(p, Journal.SAVOIR_FAIRE, Journal.LIGHT_NIGHT)


## Bloc posé à bord d'un radeau, devenu de forme `shape` : comme à terre, le geste,
## et l'étape quand le pont porte de quoi faire une maison.
func block_placed_aboard(p: ServerPlayer, block_id: int, shape: RaftShape) -> void:
	block_placed(p, block_id)
	gesture(p, Journal.EXTEND_RAFT)
	if shape.cells.size() - RaftShape.original().cells.size() >= WS.RAFT_HOUSE_BLOCKS:
		note(p, Journal.ETAPES, Journal.HOUSE_AFLOAT)


## Fabrication réussie : le savoir-faire de la recette, et la matière du
## produit s'il en est une.
func crafted(p: ServerPlayer, recipe: Dictionary) -> void:
	note(p, Journal.SAVOIR_FAIRE, Journal.recipe_key(recipe["key"]))
	var out: Variant = recipe["out"]
	if Journal.is_material(out):
		note(p, Journal.MATIERES, Items.entry_save_key(out))


## Position acceptée par le serveur (`from` : la précédente). Distance à
## pied ou en radeau (`by_raft` : passager ou barreur) seulement si la
## position a été acceptée telle quelle (`accepted`) : un retour à la base
## (H) ou une position bridée n'en ajoutent pas. Puis hauteur, éloignement
## du point d'apparition, et étapes de lieu.
func moved(p: ServerPlayer, from: Vector3, accepted: bool, by_raft: bool) -> void:
	var pos := p.position
	var j := p.journal
	if accepted:
		var flat := Vector2(pos.x - from.x, pos.z - from.z).length()
		if flat > 0.0:
			if by_raft:
				j.add_stat(Journal.STAT_BY_RAFT, flat)
				if j.stat(Journal.STAT_BY_RAFT) >= WS.JOURNAL_KM:
					note(p, Journal.ETAPES, Journal.LONG_VOYAGE)
			else:
				j.add_stat(Journal.STAT_ON_FOOT, flat)
				if j.stat(Journal.STAT_ON_FOOT) >= WS.JOURNAL_KM:
					note(p, Journal.ETAPES, Journal.ONE_KM)
	j.max_stat(Journal.STAT_HIGHEST, floori(pos.y))
	var spawn := server.spawn_point
	j.max_stat(Journal.STAT_FARTHEST, roundi(Vector2(pos.x - spawn.x, pos.z - spawn.z).length()))
	var x := floori(pos.x)
	var z := floori(pos.z)
	if WorldShape.edge_factor(x, z) <= WS.WORLD_EDGE_FACTOR:
		note(p, Journal.ETAPES, Journal.WORLD_EDGE)
	if pos.y < WS.SEA_LEVEL - WS.UNDERGROUND_DEPTH and not j.has(Journal.ETAPES, Journal.UNDERGROUND) \
			and is_underground(server.world.shape.surface_height(x, z), pos.y):
		note(p, Journal.ETAPES, Journal.UNDERGROUND)


## Vrai si des pieds à `foot_y` sont « sous la terre » : à
## WS.UNDERGROUND_DEPTH sous la mer, avec au moins WS.UNDERGROUND_COVER blocs
## de terrain au-dessus de la tête (`ground_h` : hauteur du terrain).
static func is_underground(ground_h: int, foot_y: float) -> bool:
	return foot_y < WS.SEA_LEVEL - WS.UNDERGROUND_DEPTH and is_covered(ground_h, foot_y)


## Vrai avec au moins WS.UNDERGROUND_COVER blocs de terrain au-dessus de la tête
## (relief naturel : une carrière creusée à ciel ouvert compte aussi).
static func is_covered(ground_h: int, foot_y: float) -> bool:
	return ground_h - ceili(foot_y + WS.PLAYER_HEIGHT) >= WS.UNDERGROUND_COVER


# --- Temps ---------------------------------------------------------------------------------

## Relevé des contrées (appelé à chaque pas physique du serveur).
func tick(delta: float) -> void:
	for id: int in server.players:
		var w: RegionWatch = _watches.get(id)
		if w == null:
			w = RegionWatch.new()
			_watches[id] = w
		w.timer += delta
		if w.timer < WS.JOURNAL_SAMPLE_INTERVAL:
			continue
		var elapsed := w.timer
		w.timer = 0.0
		var p: ServerPlayer = server.players[id]
		_sample_region(p, w, elapsed)


func _sample_region(p: ServerPlayer, w: RegionWatch, elapsed: float) -> void:
	samples_taken += 1
	# Pierres de chemin à portée de vue (jalon 9) : au même rythme.
	if server.waystone_keeper != null:
		server.waystone_keeper.player_sampled(p, elapsed)
	# Bêtes proches (jalon 10) : au même rythme.
	if server.animal_keeper != null:
		server.animal_keeper.player_sampled(p, elapsed)
	# La base où il est (jalon 11) : au même rythme.
	if server.travel_keeper != null:
		server.travel_keeper.player_sampled(p)
	var region := region_at(p.position)
	if region != w.candidate:
		w.candidate = region
		w.dwell = 0.0
		return
	w.dwell += elapsed
	if not region.is_empty() and w.dwell >= WS.JOURNAL_REGION_DWELL and not p.journal.has(Journal.CONTREES, region):
		note(p, Journal.CONTREES, region, {Journal.ENTRY_AT: [floori(p.position.x), floori(p.position.z)]})


## Contrée sous la position `pos` (Journal.region_of), "" s'il n'y en a pas.
func region_at(pos: Vector3) -> String:
	var shape := server.world.shape
	var x := floori(pos.x)
	var z := floori(pos.z)
	var col := shape.column(x, z)
	return Journal.region_of(col.y, shape.continentalness(x, z), pos.y, col.x)


## L'heure du monde passe de `t_prev` à `t_now` : la nuit tombe (première
## nuit des présents), un nouveau jour commence (jour de voyage des présents).
func time_changed(t_prev: float, t_now: float) -> void:
	var nightfall := DayCycle.nightfall_crossed(t_prev, t_now)
	var new_day := DayCycle.day_number(t_now) > DayCycle.day_number(t_prev)
	if not nightfall and not new_day:
		return
	for id: int in server.players.keys():
		var p: ServerPlayer = server.players[id]
		if nightfall:
			note(p, Journal.ETAPES, Journal.FIRST_NIGHT)
		if new_day:
			count_day(p)
