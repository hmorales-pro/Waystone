class_name GroveKeeper
extends Node
## Ce que le serveur retient des arbres qu'on coupe, et que les blocs ne disent pas : le côté
## de l'encoche, en mémoire seulement, et le jour où chacun a été abattu, gardé avec le monde
## (`felled` de world.json). La règle est dans Felling, pure ; ici, ce qui dure et ce qui se
## dit aux joueurs. Chaque message part à ceux qui sont entrés (GameServer.players), un par
## un : une connexion qui charge encore son monde le recevrait trop tôt.

## Un coup déjà parti quand l'arbre tombe (celui d'un autre, ou d'un joueur au réseau lent)
## n'emporte pas la souche : pendant ce temps-là (ms), elle ne se prend pas.
const LATE_STRIKE := 500

var server: GameServer
## Horloge des coups en retard (ms) ; les tests ont la leur.
var clock := Time.get_ticks_msec

var _sides := {} # case de l'arbre (Vector2i) -> côté de l'encoche (Felling.side)
var _felled := {} # case de l'arbre (Vector2i) -> [jour de la chute, clé de qui l'a abattu]
var _unread := {} # ce que `felled` contenait d'autre, tel quel
var _last_falls := {} # souche (Vector3i) -> [instant de la chute (`clock`), l'arbre]


## Au démarrage du serveur : ce qui était gardé, puis chaque bloc qui change.
func setup() -> void:
	load_save(server.save.felled)
	server.world.block_changed.connect(_on_block_changed)


## `p` prend du bois à l'arbre `f`, lu avant le coup. Le premier coup fixe le côté de
## l'encoche ; personne ne l'a vu (monde rouvert) : celui que montre déjà chaque joueur.
## S'appelle avant que les blocs de ce coup ne changent : le message part le premier.
func struck(p: ServerPlayer, f: Felling) -> void:
	var c := _cell_of(f.tree)
	if f.log_count() == f.logs.size():
		_sides[c] = Felling.side(f.tree, p.position)
	elif not _sides.has(c):
		_sides[c] = Felling.own_side(f.tree)
	for id: int in server.players:
		server.game.receive_tree_struck.rpc_id(id, [c.x, c.y, _sides[c], p.peer_id])


## `p` vient d'abattre l'arbre `f`, lu avant le coup : il tombe vers `way` (Felling.way).
## S'appelle après que ses blocs ont changé. La souche encore là, d'origine, le jour se note, et
## se dit avec la chute.
func fell(p: ServerPlayer, f: Felling, way: int) -> void:
	var c := _cell_of(f.tree)
	_sides.erase(c)
	var foot := Vector3i(f.tree.x, f.tree.z, f.tree.y)
	var day := 0
	if Regrowth.has_stump(server.world.edits, f.tree):
		day = DayCycle.day_number(server.world_time)
		_felled[c] = [day, p.key]
		_unread.erase(_key_of(c)) # il est donc revenu depuis ce qu'on ne savait pas lire
		_last_falls[foot] = [clock.call(), f.tree]
	for id: int in server.players:
		server.game.receive_tree_fell.rpc_id(id, f.to_network(way, p.peer_id, day))


## Vrai si `cell` est la souche d'un arbre qui vient de tomber (LATE_STRIKE), et rien de plus
## qu'une souche : un arbre remis debout entre-temps se frappe comme un autre.
func fell_just_now(cell: Vector3i) -> bool:
	var now: int = clock.call()
	for foot: Vector3i in _last_falls.keys():
		if now - _last_falls[foot][0] >= LATE_STRIKE:
			_last_falls.erase(foot)
	return _last_falls.has(cell) and not Felling.is_up(server.world.edits, _last_falls[cell][1])


## Les souches qui repoussent, pour qui arrive (world_info["stumps"]) : [[x, z, jour de la
## chute], …], par case. Qui les a abattus reste ici : les joueurs n'en ont pas besoin.
func network_state() -> Array:
	var out := []
	for c: Vector2i in _felled:
		out.append([c.x, c.y, _felled[c][0]])
	return out


## Les arbres abattus, pour world.json : {"x,z" de sa case -> [jour, clé du joueur]}.
func to_save() -> Dictionary:
	var out := _unread.duplicate(true)
	for c: Vector2i in _felled:
		out[_key_of(c)] = _felled[c].duplicate()
	return out


## Relit `to_save`. Ce qu'on ne comprend pas se garde tel quel, et ne fait rien. Une souche
## prise entre-temps par une version du jeu qui ne connaît pas ce champ : son jour s'oublie.
func load_save(v: Variant) -> void:
	_felled = {}
	_unread = {}
	if not v is Dictionary:
		return
	for key: Variant in v:
		var c: Variant = _cell_in(key)
		var e: Variant = SaveData.as_read(v[key])
		if c == null or not _is_ours(e):
			_unread[key] = e
		elif not _has_lost_its_stump(c):
			_felled[c] = e


## Vrai si `e` est une entrée de cette version : [jour, clé du joueur].
static func _is_ours(e: Variant) -> bool:
	return e is Array and e.size() == 2 and e[0] is int and e[0] >= 0 and e[1] is String


## Une souche prise ou remplacée ne redonnera rien : son jour s'efface.
func _on_block_changed(cell: Vector3i, _id: int) -> void:
	var c := Vector2i(WorldFeatures.cell_of(cell.x, WS.TREE_CELL), WorldFeatures.cell_of(cell.z, WS.TREE_CELL))
	if _felled.has(c) and _has_lost_its_stump(c):
		_felled.erase(c)


## Vrai si le pied de l'arbre de la case `c` n'est plus d'origine. Une case sans arbre
## (monde d'une autre version) n'en a pas à perdre.
func _has_lost_its_stump(c: Vector2i) -> bool:
	var t := WorldFeatures.tree_cell(server.world.shape, c.x, c.y)
	return t.w != 0 and not Regrowth.has_stump(server.world.edits, t)


static func _cell_of(t: Vector4i) -> Vector2i:
	return Vector2i(WorldFeatures.cell_of(t.x, WS.TREE_CELL), WorldFeatures.cell_of(t.y, WS.TREE_CELL))


static func _key_of(c: Vector2i) -> String:
	return "%d,%d" % [c.x, c.y]


## Case écrite par _key_of, null si ce n'en est pas une.
static func _cell_in(key: Variant) -> Variant:
	var parts := str(key).split(",")
	if parts.size() != 2:
		return null
	var c := Vector2i(parts[0].to_int(), parts[1].to_int())
	return c if _key_of(c) == str(key) else null
