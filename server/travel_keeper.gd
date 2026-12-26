class_name TravelKeeper
extends Node
## Passer d'une base à l'autre (jalon 11, docs/plan_jalon11.md §4.2) : ce que le serveur sait
## des pierres de passage et de qui est déjà venu où, et qui passe. Tout se décide au moment
## de partir, jamais d'après ce que l'écran montrait. Rien n'est sauvegardé ici : les pierres
## se lisent dans les blocs modifiés, « déjà venu » est dans le fichier de chaque joueur
## (ServerPlayer.visited).

## Refus d'un passage, dits tels quels, dans l'ordre où ils se demandent (passage_refusal).
const TOO_FAR := "Approche-toi de la pierre de passage."
const NOT_THERE := "Cette pierre n'est plus là."
const IN_NO_BASE := "Cette pierre n'est dans aucune base : reprends-la, et pose-la près d'un totem."
const NOT_INVITED := "Cette pierre est celle de %s : il faut y être invité."
const BASE_GONE := "Cette base n'est plus là."
const NO_LONGER_INVITED := "Tu n'es plus invité dans cette base."
const NO_STONE_THERE := "« %s » n'a pas encore de pierre de passage."
const NEVER_SEEN := "Va une première fois à « %s » : ensuite, la pierre t'y mènera."
const NO_ROOM_THERE := "Il n'y a plus de place à côté de la pierre de « %s »."
## Ceux qui ne se disent pas : à la barre, E la lâche ; et l'on y est déjà.
const AT_HELM := "à la barre d'un radeau"
const SAME_BASE := "c'est cette base"
const SILENT: Array[String] = [AT_HELM, SAME_BASE]

var server: GameServer
## L'heure (ms) à laquelle se mesure WS.MOVE_REST ; remplacée dans les tests.
var clock := func() -> int: return Time.get_ticks_msec()
var _cells: Array[Vector3i] = []


func _world() -> World:
	return server.world


## Au démarrage du serveur : les pierres posées, puis chaque bloc qui change.
func setup() -> void:
	_cells = _world().edits.find_blocks_of(Blocks.passages())
	_world().block_changed.connect(_on_block_changed)


func _on_block_changed(cell: Vector3i, id: int) -> void:
	Passages.follow(_cells, cell, id)


## Les pierres de passage du monde.
func cells() -> Array[Vector3i]:
	return _cells


# --- Déjà venu ---------------------------------------------------------------------------

## Le joueur `p` entre, sa sauvegarde lue (`had_a_file` : il en avait une). D'un monde
## d'avant les passages, il connaît toutes les bases où il est membre : l'ami qui a bâti la
## maison n'a pas à y retourner. bases.json illisible : on n'en sait rien, tout attend.
func settle(p: ServerPlayer, had_a_file: bool) -> void:
	if server._bases_unreadable:
		return
	if had_a_file and p.visited_unset:
		for base: BaseManager.BaseData in server.bases.bases.values():
			if base.is_member(p.key):
				p.visited.note(base.id, base.totem)
	p.visited_unset = false
	p.visited.keep_only(server.bases.known_ids())


## Relevé du joueur `p` (JournalKeeper, au plus une fois par seconde) : la base où il est,
## invité ou non, d'où qu'il vienne ; et ce qu'il est temps de lui dire des pierres de
## passage, retenu pour les parties suivantes. La piste passe après les conseils du début
## (Hud.current_piste) : tant qu'il lui en reste, elle ne s'est pas montrée, et rien n'en est
## retenu. Rien tant qu'il n'est pas là où on l'a posé.
func player_sampled(p: ServerPlayer) -> void:
	if server._bases_unreadable or not p.arrived or p.waits_ashore or p.waits_aboard:
		return
	var base := server.bases.base_at(floori(p.position.x), floori(p.position.z))
	if base != null and p.visited.note(base.id, base.totem):
		server.game.receive_base_visited.rpc_id(p.peer_id, base.id)
	var burns := Passages.mother_burns(server.rules(), server.waystone_keeper.state)
	var open := server.bases.bases.values().filter(func(b: BaseManager.BaseData) -> bool: return b.is_member(p.key) and has_seen(p, b))
	p.passages_told = maxi(p.passages_told, mini(Passages.worth_telling(burns, open.size()), 2 if p.journal.pistes_done else 1))


## world_info["passages"] : les bases où il est déjà venu, et ce qu'on lui a déjà dit
## (Passages.worth_telling) avant cette partie ; null si bases.json est illisible.
func info_for(p: ServerPlayer) -> Variant:
	if server._bases_unreadable:
		return null
	var seen := PackedInt32Array()
	for base: BaseManager.BaseData in server.bases.bases.values():
		if p.visited.has(base.id, base.totem):
			seen.append(base.id)
	return {"visited": seen, "told": p.passages_told}


## La base `id` n'est plus : les présents l'oublient, les absents à leur retour (settle).
func base_removed(id: int) -> void:
	for p: ServerPlayer in server.players.values():
		p.visited.forget(id)


## Vrai si `p` est déjà venu dans `base` ; dans la sienne, toujours.
func has_seen(p: ServerPlayer, base: BaseManager.BaseData) -> bool:
	return base.owner_key == p.key or p.visited.has(base.id, base.totem)


## `base` vue de `p`, dans la forme de Passages.
func _entry(p: ServerPlayer, base: BaseManager.BaseData) -> Dictionary:
	return {"id": base.id, "name": base.name, "owner_name": base.owner_name, "totem": base.totem,
		"mine": base.owner_key == p.key, "member": base.is_member(p.key), "seen": has_seen(p, base)}


# --- Poser, passer -----------------------------------------------------------------------

## Pourquoi `p` ne peut pas poser une pierre de passage en `cell`, après les refus de tout
## bloc (GameServer.handle_place) ; "" : il le peut.
func placement_refusal(p: ServerPlayer, cell: Vector3i) -> String:
	if server._bases_unreadable:
		return Passages.ASLEEP
	var base := server.bases.base_at(cell.x, cell.z)
	return Passages.placement_refusal(cell, _entry(p, base) if base != null else {}, _cells, _world().get_block, server._is_clear_of_rafts)


## Pourquoi `p` ne peut pas passer de la pierre `from` à la base `base_id` ; "" : il ne reste
## qu'à trouver où le poser. Le premier refus parle, sauf ceux de SILENT.
func passage_refusal(p: ServerPlayer, from: Vector3i, base_id: int) -> String:
	var held := server._leave_refusal(p)
	if held != "":
		return GameServer.refusal_text(held)
	if server.vehicles.raft_driven_by(p.peer_id) != null:
		return AT_HELM
	if server._bases_unreadable:
		return GameServer.refusal_text(Passages.ASLEEP)
	if not server._is_within_reach(p, from):
		return TOO_FAR
	if not Blocks.is_passage(_world().get_block(from)):
		return NOT_THERE
	var here := server.bases.base_at(from.x, from.z)
	if here == null:
		return IN_NO_BASE
	if not here.is_member(p.key):
		return NOT_INVITED % here.owner_name
	var there := server.bases.get_base(base_id)
	if there == null:
		return BASE_GONE
	if not there.is_member(p.key):
		return NO_LONGER_INVITED
	if there == here:
		return SAME_BASE
	match _place_of(p, there)["shut"]:
		Passages.Shut.NO_STONE:
			return NO_STONE_THERE % there.name
		Passages.Shut.NEVER_SEEN:
			return NEVER_SEEN % there.name
	return ""


## Fait passer `p` de la pierre `from` à la base `base_id`, à côté de sa pierre : "" si c'est
## fait (il l'apprend par receive_teleport), sinon la raison, et il ne bouge pas.
func pass_to_base(p: ServerPlayer, from: Vector3i, base_id: int) -> String:
	var refusal := passage_refusal(p, from, base_id)
	if refusal != "":
		return refusal
	var there := server.bases.get_base(base_id)
	var place: Variant = Passages.arrival(_place_of(p, there)["at"], there.totem, _world().get_block, server._is_clear_of_rafts, _floor_gap)
	if place == null:
		return NO_ROOM_THERE % there.name
	server._move_player_to(p, Vector3(place) + Vector3(0.5, 0.0, 0.5))
	server.game.receive_teleport.rpc_id(p.peer_id, p.position, p.raft_id, p.raft_local)
	server.journal_keeper.gesture(p, Journal.PASS_STONE)
	return ""


## La base `base` comme lieu où `p` irait (Passages.base_places).
func _place_of(p: ServerPlayer, base: BaseManager.BaseData) -> Dictionary:
	return Passages.base_places([_entry(p, base)], _cells, 0)[0]


## Écart (blocs) entre la grille et le sol montré sous qui se tient en `c` : aucun sur un
## ouvrage. Le même pour tous, quel que soit l'affichage de l'hôte (jamais World.feet_y).
func _floor_gap(c: Vector3i) -> float:
	if not ShownGround.is_relief(_world().get_block(c + Vector3i.DOWN)):
		return 0.0
	return absf(_world().shown_top(c.x + 0.5, c.z + 0.5, c.y) - c.y)
