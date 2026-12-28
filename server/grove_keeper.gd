class_name GroveKeeper
extends Node
## Ce que le serveur retient des arbres qu'on coupe, et que les blocs ne disent pas : le côté
## de l'encoche, en mémoire seulement, et le jour où chacun a été abattu, gardé avec le monde
## (`felled` de world.json). La règle est dans Felling, pure ; ici, ce qui dure et ce qui se
## dit aux joueurs. Chaque message part à ceux qui sont entrés (GameServer.players), un par
## un : une connexion qui charge encore son monde le recevrait trop tôt.
##
## C'est lui aussi qui rend un arbre à sa souche (Regrowth) : une fois par seconde (tick), un au
## plus, et jamais par-dessus ce qui l'en empêche (back_refusal). Et qui couche les couronnes
## suspendues des mondes d'avant (hangs), au passage d'un joueur.

## Un coup déjà parti quand l'arbre tombe, ou revient (celui d'un autre, ou d'un joueur au
## réseau lent), visait autre chose : pendant ce temps-là (ms), le pied ne se prend pas.
const LATE_STRIKE := 500
## Secondes entre deux passages.
const TICK := 1.0
## Arbres dont le jour est venu, relus à chaque passage : on tourne, ceux qui attendent
## toujours n'en retiennent pas d'autres.
const LOOKS := 2
## Cases d'arbre regardées autour de chaque joueur à chaque passage, à la recherche d'une
## couronne suspendue.
const TOUR := 6

## Pourquoi un arbre dont le jour est venu ne revient pas encore, dans l'ordre où cela se
## regarde. GONE : plus de souche, son jour s'oublie ; tous les autres ne font qu'attendre.
enum Wait { NONE, GONE, LOCKED, BUILT, STONE, BASE, SOMEONE, GROUND }
const NEVER := 1 << 40 # un jour qui ne vient pas

## world.json s'écrit avant les blocs : un arbre rendu, ou abattu, depuis la dernière sauvegarde y
## est marqué (troisième valeur de son entrée) jusqu'à ce que ses blocs soient écrits aussi. Le jeu
## coupé entre les deux, le monde rouvert sait ce qu'il doit finir (_mend) : ni souche oubliée,
## qui ne repousserait jamais, ni moitié d'arbre en l'air.
const COMES_BACK := 1
const FALLS := 2

var server: GameServer
## Horloge des coups en retard (ms) ; les tests ont la leur.
var clock := Time.get_ticks_msec

var _sides := {} # case de l'arbre (Vector2i) -> côté de l'encoche (Felling.side)
var _felled := {} # case de l'arbre (Vector2i) -> [jour de la chute, clé de qui l'a abattu]
var _unread := {} # ce que `felled` contenait d'autre, tel quel
var _halfway := {} # case -> [jour, clé, COMES_BACK ou FALLS] : changé depuis la dernière sauvegarde
var _last_turns := {} # souche (Vector3i) -> [instant (`clock`), l'arbre, vrai s'il est revenu, faux s'il est tombé]
var _since := 0.0 # secondes depuis le dernier passage
var _ripe: Array[Vector2i] = [] # cases dont le jour est venu, la prochaine à relire en tête
var _oldest := NEVER # le plus petit jour de chute parmi les autres
var _rest := 0.0 # secondes avant qu'une autre couronne puisse se coucher
var _tour := 0 # où l'on en est de `_around`
static var _around: Array[Vector2i] = [] # cases à regarder autour de celle d'un joueur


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
## se dit avec la chute ; et le carnet de `p` apprend qu'elle repousse.
func fell(p: ServerPlayer, f: Felling, way: int) -> void:
	var c := _cell_of(f.tree)
	_sides.erase(c)
	_say_fall(f, way, p.key, p.peer_id)
	if _felled.has(c):
		server.journal_keeper.gesture(p, Journal.STUMP)


## `p` vient de prendre un bloc de l'arbre `t`, un arbre qui se prend bloc par bloc (il portait
## quelque chose, ses feuilles étaient parties). Il n'en reste que la souche : elle repoussera
## comme une autre. Rien ne tombe : le message le dit (ni rondin, ni feuille).
func taken_apart(p: ServerPlayer, t: Vector4i) -> void:
	if _felled.has(_cell_of(t)) or not Regrowth.has_stump(server.world.edits, t):
		return
	var f := Felling.read(server.world.shape, server.world.edits, t)
	if f.log_count() == 1 and f.leaves.is_empty():
		fell(p, f, -1)


## Note le jour de la chute de `f` s'il a laissé sa souche, et la dit à chacun.
func _say_fall(f: Felling, way: int, key: String, peer: int) -> void:
	var c := _cell_of(f.tree)
	var day := 0
	if Regrowth.has_stump(server.world.edits, f.tree):
		day = DayCycle.day_number(server.world_time)
		_felled[c] = [day, key]
		_halfway[c] = [day, key, FALLS]
		_oldest = mini(_oldest, day)
		_unread.erase(_key_of(c)) # il est donc revenu depuis ce qu'on ne savait pas lire
		_last_turns[_foot_of(f.tree)] = [clock.call(), f.tree, false]
	for id: int in server.players:
		server.game.receive_tree_fell.rpc_id(id, f.to_network(way, peer, day))


## Vrai si `cell` est le pied d'un arbre qui vient de tomber, ou de revenir (LATE_STRIKE), et
## qui en est toujours là : un arbre remis debout entre-temps se frappe comme un autre.
func changed_just_now(cell: Vector3i) -> bool:
	var now: int = clock.call()
	for foot: Vector3i in _last_turns.keys():
		if now - _last_turns[foot][0] >= LATE_STRIKE:
			_last_turns.erase(foot)
	return _last_turns.has(cell) and Felling.is_up(server.world.edits, _last_turns[cell][1]) == _last_turns[cell][2]


# --- L'arbre qui repousse -----------------------------------------------------------------

func step(delta: float) -> void:
	_since += delta
	if _since >= TICK:
		_since = 0.0 # après un long arrêt aussi : un seul passage
		tick()


## Un passage : un arbre rendu au plus, sinon une couronne qui se couche. Personne n'est encore
## entré : rien ne bouge, un arbre reviendrait sur celui qui s'y tenait en partant.
func tick() -> void:
	_rest = maxf(0.0, _rest - TICK)
	if server.players.is_empty():
		return
	if not _give_one_back() and _rest == 0.0:
		_lay_one_down()


func _give_one_back() -> bool:
	var today := Regrowth.day_at(server.world_time)
	if Regrowth.is_due(_oldest, today):
		_find_ripe(today)
	var looks := 0
	while looks < LOOKS and looks < _ripe.size():
		var c: Vector2i = _ripe.pop_front()
		if not _felled.has(c):
			continue # souche prise
		if not Regrowth.is_due(_felled[c][0], today): # abattu de nouveau
			_oldest = mini(_oldest, _felled[c][0])
			continue
		var t := WorldFeatures.tree_cell(server.world.shape, c.x, c.y)
		if t.w == 0:
			continue # une case sans arbre (monde d'une autre version) : gardée, jamais relue
		looks += 1
		var f := Felling.read(server.world.shape, server.world.edits, t)
		match back_refusal(f, _felled[c][1]):
			Wait.NONE:
				give_back(f)
				return true
			Wait.GONE:
				_felled.erase(c)
			_:
				_ripe.append(c)
	return false


## Range dans `_ripe` toutes les cases dont le jour est venu. Seul moment où l'on parcourt tous
## les arbres abattus du monde : quand l'un d'eux mûrit.
func _find_ripe(today: int) -> void:
	var known := {}
	for c in _ripe:
		known[c] = true
	_oldest = NEVER
	for c: Vector2i in _felled:
		if not Regrowth.is_due(_felled[c][0], today):
			_oldest = mini(_oldest, _felled[c][0])
		elif not known.has(c):
			_ripe.append(c)


## Pourquoi l'arbre `f`, abattu par le joueur `by` (sa clé), ne peut pas revenir maintenant.
func back_refusal(f: Felling, by: String) -> Wait:
	var world := server.world
	var t := f.tree
	if not f.logs[0]:
		return Wait.GONE
	if server.tree_is_unread(t, 1):
		return Wait.LOCKED
	if Regrowth.is_held(world.edits, f):
		return Wait.BUILT
	var cells: Array[Vector3i] = []
	cells.assign(Regrowth.missing(f).keys())
	if server.waystone_keeper.status == WaystoneKeeper.Status.UNREADABLE or server.tree_touches_stone(t, cells):
		return Wait.STONE
	if _is_in_a_base(t, cells, by):
		return Wait.BASE
	if _is_someone_in(t):
		return Wait.SOMEONE
	if not Blocks.is_solid(world.get_block(_foot_of(t) + Vector3i.DOWN)):
		return Wait.GROUND
	return Wait.NONE


## Rend à la grille tous les blocs d'origine de l'arbre `f` : plus une modification n'en reste
## dans le monde. Un seul message le dit, chacun les remet chez lui (Regrowth.missing).
func give_back(f: Felling) -> void:
	var c := _cell_of(f.tree)
	_halfway[c] = [_felled[c][0], _felled[c][1], COMES_BACK] if _felled.has(c) else [1, "", COMES_BACK]
	_felled.erase(c)
	var back := Regrowth.missing(f)
	for p: Vector3i in back:
		server.world.apply_block_change(p, back[p])
	_last_turns[_foot_of(f.tree)] = [clock.call(), f.tree, true]
	for id: int in server.players:
		server.game.receive_tree_back.rpc_id(id, [c.x, c.y])


## Vrai si l'un des blocs `cells` de l'arbre `t` est dans une base dont `by` n'est pas membre
## (« » : personne, donc n'importe quelle base). On ne sait pas lire les bases : partout.
func _is_in_a_base(t: Vector4i, cells: Array[Vector3i], by: String) -> bool:
	if server._bases_unreadable:
		return true
	var columns := Regrowth.columns(t)
	for base: BaseManager.BaseData in server.bases.bases.values():
		if BaseZone.rect(base.totem).intersects(columns) and (by == "" or not base.is_member(by)) \
				and cells.any(func(p: Vector3i) -> bool: return BaseZone.contains(base.totem, p.x, p.z)):
			return true
	return false


## Vrai si un joueur (Regrowth.is_in_its_way) ou un radeau est dans les colonnes de l'arbre `t`.
func _is_someone_in(t: Vector4i) -> bool:
	for id: int in server.players:
		if Regrowth.is_in_its_way(t, (server.players[id] as ServerPlayer).position):
			return true
	return server.vehicles.covers_columns(Regrowth.columns(t))


static func _foot_of(t: Vector4i) -> Vector3i:
	return Vector3i(t.x, t.z, t.y)


## Le joueur `p` revient là où il avait quitté la partie, et un arbre y a repoussé : debout à
## côté de son tronc. Vrai s'il a été déplacé.
func unstick(p: ServerPlayer) -> bool:
	var world := server.world
	var feet := Vector3i(p.position.floor())
	for cell: Vector3i in [feet, feet + Vector3i.UP]:
		if world.edits.get_raw_block(cell) < 0 and world.get_block(cell) == Blocks.LOG:
			var place: Variant = Standing.nearest(cell, world.get_block)
			p.position = Vector3(place) + Vector3(0.5, 0.0, 0.5) if place != null \
				else Vector3(p.position.x, world.standing_y(feet.x, feet.z), p.position.z)
			return true
	return false


# --- Les couronnes suspendues des mondes d'avant ------------------------------------------

## Vrai si l'arbre `f` n'est plus qu'une couronne suspendue : le tronc coupé sous elle, du temps
## où il se prenait bloc par bloc, et le plus gros de ses feuilles toujours là. Quelques
## feuilles reposées à leur place d'origine n'en font pas une.
static func hangs(f: Felling) -> bool:
	return not f.stands() and f.log_count() < f.logs.size() and f.leaves.size() > f.gone.size()


## La première couronne suspendue que l'on trouve autour d'un joueur se couche, à l'opposé de
## lui, comme un arbre abattu ; personne n'y gagne rien.
func _lay_one_down() -> void:
	var around := _cells_around()
	for id: int in server.players:
		var p: ServerPlayer = server.players[id]
		if not p.arrived:
			continue
		var at := Vector2i(WorldFeatures.cell_of(floori(p.position.x), WS.TREE_CELL), WorldFeatures.cell_of(floori(p.position.z), WS.TREE_CELL))
		for k in TOUR:
			var f := _hanging_in(at + around[(_tour + k) % around.size()], p)
			if f != null:
				_lay_down(f, p)
				_rest = WS.GROVE_FALL_EVERY
				return
	_tour = (_tour + TOUR) % around.size()


## Les cases à regarder autour de celle d'un joueur, les plus proches d'abord.
static func _cells_around() -> Array[Vector2i]:
	if _around.is_empty():
		var r := ceili(float(WS.GROVE_WAKE) / WS.TREE_CELL)
		for x in range(-r, r + 1):
			for z in range(-r, r + 1):
				if Vector2(x, z).length() <= r:
					_around.append(Vector2i(x, z))
		_around.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
			return a.length_squared() < b.length_squared() or a.length_squared() == b.length_squared() and a < b)
	return _around


## L'arbre de la case `c` si c'est une couronne suspendue qui peut se coucher, à portée de `p`.
## Jamais dans une base ni la zone d'une pierre, ni si elle porte quelque chose, ou si l'on a posé
## quoi que ce soit dans ses colonnes et celles d'à côté, à toute hauteur : gardée exprès au-dessus
## d'un banc, d'un chemin ou d'une pièce creusée, elle y reste. Jamais sur quelqu'un.
func _hanging_in(c: Vector2i, p: ServerPlayer) -> Felling:
	if _felled.has(c): # tombé une fois : ces feuilles-là, on les a reposées
		return null
	var world := server.world
	var t := WorldFeatures.tree_cell(world.shape, c.x, c.y)
	if t.w == 0 or Vector2(t.x + 0.5 - p.position.x, t.y + 0.5 - p.position.z).length() > WS.GROVE_WAKE:
		return null
	# Presque toujours, son tronc est entier, ou il ne reste rien : inutile de tout relire.
	var is_gone := func(d: Vector3i) -> bool: return world.edits.get_raw_block(Vector3i(t.x, t.w - 1, t.y) + d) >= 0
	if not range(t.z, t.w).any(func(y: int) -> bool: return world.edits.get_raw_block(Vector3i(t.x, y, t.y)) >= 0) or Felling.SIDES.all(is_gone):
		return null
	if server.tree_is_unread(t, 1) or server.waystone_keeper.status == WaystoneKeeper.Status.UNREADABLE:
		return null
	var f := Felling.read(world.shape, world.edits, t)
	if not hangs(f) or f.carries or _is_in_a_base(t, f.cells(), "") or server.tree_touches_stone(t, f.cells()) or _is_someone_in(t):
		return null
	var around := Regrowth.columns(t).grow(1)
	var changed := world.edits.collect_columns(around.position, around.end - Vector2i.ONE)
	return null if changed.values().any(Felling._is_placed) else f


## Couche la couronne suspendue `f` au passage de `p`. Sa souche encore là, il repoussera.
func _lay_down(f: Felling, p: ServerPlayer) -> void:
	var way := server._fall_way(p, f.tree)
	_sides.erase(_cell_of(f.tree))
	for i in range(1, f.logs.size()):
		if f.logs[i]:
			server._set_block(Vector3i(f.tree.x, f.tree.z + i, f.tree.y), Blocks.AIR)
	for cell in f.leaves:
		server.world.apply_block_change(cell, Blocks.AIR)
	server.tree_fell.emit(f, way)
	_say_fall(f, way, p.key, 0)


# --- Ce qui se garde et ce qui se dit --------------------------------------------------------


## Les souches qui repoussent, pour qui arrive (world_info["stumps"]) : [[x, z, jour de la
## chute], …], par case. Qui les a abattus reste ici : les joueurs n'en ont pas besoin.
func network_state() -> Array:
	var out := []
	for c: Vector2i in _felled:
		out.append([c.x, c.y, _felled[c][0]])
	return out


## Les arbres abattus, pour world.json : {"x,z" de sa case -> [jour, clé du joueur]}. `before_blocks` :
## les blocs du monde ne sont pas encore écrits ; ce qui a changé depuis est marqué.
func to_save(before_blocks := false) -> Dictionary:
	var out := _unread.duplicate(true)
	for c: Vector2i in _felled:
		out[_key_of(c)] = _felled[c].duplicate()
	if before_blocks:
		for c: Vector2i in _halfway:
			out[_key_of(c)] = _halfway[c].duplicate()
	return out


## Vrai si un arbre est tombé, ou revenu, depuis que les blocs du monde sont écrits.
func has_marks() -> bool:
	return not _halfway.is_empty()


## Les blocs du monde viennent d'être écrits : plus aucune marque. Vrai s'il y en avait, et que
## world.json est donc à récrire sans elles.
func blocks_stored() -> bool:
	var had := has_marks()
	_halfway.clear()
	return had


## Relit `to_save`. Ce qu'on ne comprend pas se garde tel quel, et ne fait rien. Une souche
## prise entre-temps par une version du jeu qui ne connaît pas ce champ : son jour s'oublie. Une
## entrée marquée : la sauvegarde a été coupée, on la finit (_mend).
func load_save(v: Variant) -> void:
	_felled = {}
	_halfway = {}
	_unread = {}
	_ripe.clear()
	_oldest = 0 # tout est à trier au premier passage
	if not v is Dictionary:
		return
	for key: Variant in v:
		var c: Variant = _cell_in(key)
		var e: Variant = SaveData.as_read(v[key])
		if c == null or not _is_ours(e):
			_unread[key] = e
		elif not _has_lost_its_stump(c):
			if e.size() == 2 or _mend(c, e):
				_felled[c] = e.slice(0, 2)


## Vrai si `e` est une entrée de cette version : [jour, clé du joueur], et peut-être une marque.
static func _is_ours(e: Variant) -> bool:
	return e is Array and (e.size() == 2 or e.size() == 3 and e[2] is int and (e[2] == COMES_BACK or e[2] == FALLS)) \
		and e[0] is int and e[0] >= 0 and e[1] is String


## Le jeu s'est arrêté pendant qu'il écrivait le retour, ou la chute, de l'arbre de la case `c`
## (`e` : son entrée, marquée). Vrai s'il reste à attendre qu'il repousse.
##
## Un arbre entier : le retour est écrit, ou rien de la chute. Une souche nue : la chute est
## écrite, ou rien du retour, et il reviendra au premier passage si rien ne s'y oppose. À moitié :
## on finit, sans toucher à ce que quelqu'un a posé là, et la marque reste jusqu'à ce que ces
## blocs-là soient écrits à leur tour.
func _mend(c: Vector2i, e: Array) -> bool:
	var t := WorldFeatures.tree_cell(server.world.shape, c.x, c.y)
	if t.w == 0:
		return true
	var f := Felling.read(server.world.shape, server.world.edits, t)
	if f.is_whole():
		return false
	if f.log_count() == 1 and f.leaves.is_empty():
		return true
	if e[2] == COMES_BACK:
		var back := Regrowth.missing(f)
		for p: Vector3i in back:
			if not Felling._placed(server.world.edits, p):
				_put(p, back[p])
	else:
		for p in f.cells():
			if p != _foot_of(t):
				_put(p, Blocks.AIR)
	_halfway[c] = e
	return e[2] == FALLS


## Change un bloc à l'ouverture du monde. Son terrain n'est pas encore chargé : le registre
## suffit, le générateur le lit.
func _put(p: Vector3i, id: int) -> void:
	var world := server.world
	if world.is_block_loaded(p):
		world.apply_block_change(p, id)
	else:
		world.edits.set_block(p, id, world.shape.block_at(p.x, p.y, p.z))


## Une souche prise ou remplacée ne redonnera rien, un arbre remis debout n'attend plus rien : son
## jour s'efface. Quelque chose d'autre change là où un arbre attend de revenir : il se relit au
## prochain passage.
func _on_block_changed(cell: Vector3i, _id: int) -> void:
	var c := Vector2i(WorldFeatures.cell_of(cell.x, WS.TREE_CELL), WorldFeatures.cell_of(cell.z, WS.TREE_CELL))
	if not _felled.has(c):
		return
	var world := server.world
	var t := WorldFeatures.tree_cell(world.shape, c.x, c.y)
	if t.w != 0 and Regrowth.is_over(world.shape, world.edits, t, cell):
		_felled.erase(c)
		_halfway.erase(c)
		return
	if _halfway.has(c) and world.edits.get_raw_block(cell) < 0:
		_halfway.erase(c) # un de ses blocs reposé depuis sa chute : la finir l'emporterait
	if _ripe.has(c):
		_ripe.erase(c)
		_ripe.push_front(c)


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
