extends RefCounted
## Tests des énigmes des pierres de chemin (core/stone_riddles.gd,
## WaystoneKeeper), appelés par tests/run_tests.gd dont ils emploient les outils
## (`t`). --only=énigme.

const NIGHT := 3.9
const DAY := 3.5
## Une graine dont une pierre de forêt a des daguets à portée (la graine des
## tests n'en a pas : elle garde toutes ses offrandes de forêt).
const DEER_SEED := 15838
## Une autre, dont les daguets ont un arbre tout contre eux.
const WOOD_SEED := 42
const NetPeer := preload("res://tests/net_peer.gd")

var t: Object


func _init(tests: Object) -> void:
	t = tests


func run() -> void:
	t._test("énigme : le chemin de lueur", _test_rule)
	t._test("énigme : la pierre du marais, de la gravure au rallumage", _test_server)
	t._test("énigme : la pierre de la forêt et son compagnon", _test_deer)
	t._test("énigme : on prend son bois près des daguets", _test_wood)
	t._test("énigme : un monde qui existe déjà", _test_old_world)
	t._test("énigme : il y a toujours une façon de rallumer la pierre", _test_way_out)
	t._test("énigme : rien ne s'écrase, et la nuit passe d'un pas", _test_guards)
	t._test("énigme : on dort, on ferme le monde, le chemin attend", _test_half_way)
	t._test("énigme : le chemin d'une bête contourne un mur", _test_path)
	t._test("énigme : donnée par la version d'avant, elle reste à sa pierre", _test_given_before)


func _test_rule() -> void:
	var cells := {}
	var block := func(c: Vector3i) -> int: return cells.get(c, Blocks.AIR)
	var stone := Vector3i(100, 20, 100)
	cells[stone + Vector3i(9, -1, 0)] = Blocks.WATER
	t.check(not StoneRiddles.moss_path(block, stone), "sans mousse : rien")
	for x in range(2, 9):
		cells[stone + Vector3i(x, 0, x % 2)] = Blocks.GLOWMOSS
	t.check(StoneRiddles.moss_path(block, stone), "du pied à l'eau, en zigzag, la berge au-dessus de l'eau")
	cells.erase(stone + Vector3i(5, 0, 1))
	t.check(not StoneRiddles.moss_path(block, stone), "un trou dans le chemin : rien")
	cells[stone + Vector3i(5, 1, 1)] = Blocks.GLOWMOSS
	t.check(StoneRiddles.moss_path(block, stone), "une marche d'un bloc passe")
	t.check(StoneRiddles.foot_moss(block, stone).size() == 2, "trois colonnes : c'est encore son pied")
	cells.erase(stone + Vector3i(2, 0, 0))
	cells.erase(stone + Vector3i(3, 0, 1))
	t.check(not StoneRiddles.moss_path(block, stone), "le chemin doit arriver au pied")


func _test_server() -> void:
	t._cleanup_test_world()
	var server: GameServer = t._start_server_only()
	var keeper := server.waystone_keeper
	var riddled: Array[Waystones.Stone] = []
	for key: String in keeper.state.stones:
		if (keeper.state.stones[key] as Waystones.Stone).riddle == StoneRiddles.MOSS_PATH:
			riddled.append(keeper.state.stones[key])
	t.check(riddled.size() == 1 and riddled[0].biome == "waystone:marsh" and not riddled[0].lit, "une pierre à énigme, au marais")
	if riddled.is_empty():
		t._stop_server_only()
		return
	var s := riddled[0]
	var saved := Waystones.from_save(JSON.parse_string(JSON.stringify(keeper.state.to_save())))
	t.check(saved.stones[s.key].riddle == StoneRiddles.MOSS_PATH, "gardée dans waystones.json")
	var copy := Waystones.from_network(keeper.state.to_network())
	t.check(Waystones.has_riddle(copy.stones[s.key]), "envoyée aux joueurs")

	var p := ServerPlayer.new(7, "Tom", "")
	p.position = Vector3(s.pos) + Vector3(3.5, 0.0, 0.5)
	var words: Array = StoneRiddles.HINTS[StoneRiddles.MOSS_PATH]
	server.world_time = DAY
	var first := keeper.offer_refusal(p, s.key)
	t.check(StoneRiddles.is_told(first) and first.contains(StoneRiddles.GRAVURES[StoneRiddles.MOSS_PATH])
		and not first.contains(words[0]) and first.ends_with(StoneRiddles.NOT_NIGHT), "elle ne demande rien : sa gravure, et la nuit à attendre")
	server.world_time = NIGHT
	var second := keeper.offer_refusal(p, s.key)
	t.check(second.contains(words[0]) and not second.contains(words[1]) and not second.contains(StoneRiddles.NOT_NIGHT),
		"relue, la nuit venue : un indice de plus sous la gravure")
	keeper.player_sampled(p)
	t.check(keeper.offer_refusal(p, s.key) == second and keeper.offer_refusal(p, s.key) == second, "relue sans bouger : la même chose, l'énigme lui reste")
	var here := p.position
	p.position.x += WS.RIDDLE_AWAY + 1.0
	keeper.player_sampled(p)
	p.position = here
	var third := keeper.offer_refusal(p, s.key)
	t.check(third.contains(words[1]) and third.ends_with(StoneRiddles.NO_FOOT) and keeper.offer_refusal(p, s.key) == third,
		"puis tout est dit, et où en est le chemin")
	var foot := s.pos + Vector3i(WS.RIDDLE_FOOT_REACH, 1, 0)
	var was := server.world.get_block(foot)
	server.world.apply_block_change(foot, Blocks.GLOWMOSS)
	t.check(keeper.offer_refusal(p, s.key).ends_with(StoneRiddles.NO_WATER), "la lueur est au pied : c'est l'eau qui manque")
	server.world.apply_block_change(foot, was)
	t.check(not StoneRiddles.is_told(WaystoneKeeper.RIDDLE_FADED) and not StoneRiddles.is_told(WaystoneKeeper.OFFER_LIT), "un message reste un message")

	# Le chemin, posé droit vers l'eau la plus proche.
	var shape := server.world.shape
	var water := Vector2i.ZERO
	var best := WS.RIDDLE_WATER_MAX + 1
	for x in range(-WS.RIDDLE_WATER_MAX, WS.RIDDLE_WATER_MAX + 1):
		for z in range(-WS.RIDDLE_WATER_MAX, WS.RIDDLE_WATER_MAX + 1):
			if maxi(absi(x), absi(z)) < best and shape.surface_height(s.pos.x + x, s.pos.z + z) < WS.SEA_LEVEL:
				best = maxi(absi(x), absi(z))
				water = Vector2i(x, z)
	for i in range(WS.RIDDLE_FOOT_REACH, best):
		var x := s.pos.x + clampi(water.x, -i, i)
		var z := s.pos.z + clampi(water.y, -i, i)
		if shape.surface_height(x, z) >= WS.SEA_LEVEL:
			server.world.apply_block_change(Vector3i(x, shape.surface_height(x, z), z), Blocks.GLOWMOSS)
	server.world_time = DAY
	keeper.player_sampled(p)
	t.check(not s.lit, "le jour, le chemin ne fait rien")
	server.world_time = NIGHT
	keeper.player_sampled(p)
	t.check(s.lit and s.lit_by == "Tom" and not s.fragment.is_empty(), "la nuit, la pierre se rallume au nom de qui est là")
	t._stop_server_only()


func _test_deer() -> void:
	# Sans bêtes : pas d'énigme de la forêt, la pierre prend son offrande.
	t._cleanup_test_world()
	var server: GameServer = t._start_server_only()
	for key: String in server.waystone_keeper.state.stones:
		t.check((server.waystone_keeper.state.stones[key] as Waystones.Stone).riddle != StoneRiddles.DEER_FOLLOWS, "sans bêtes : aucune")
	t._stop_server_only()

	t._cleanup_test_world()
	server = t._start_server_only(WS.RULES_DEFAULT, false, true, DEER_SEED)
	var keeper := server.waystone_keeper
	var found: Array[Waystones.Stone] = []
	for key: String in keeper.state.stones:
		if (keeper.state.stones[key] as Waystones.Stone).riddle == StoneRiddles.DEER_FOLLOWS:
			found.append(keeper.state.stones[key])
	t.check(found.size() == 1 and found[0].biome == "waystone:forest", "une pierre à compagnon, en forêt")
	if found.is_empty():
		t._stop_server_only()
		return
	var s := found[0]
	var herd := keeper.deer_herd(s.pos)
	t.check(not herd.is_empty(), "des daguets à portée")
	var anchor: Vector3i = herd["anchor"]
	var center := Vector2(anchor.x + 0.5, anchor.z + 0.5)
	var away := center.distance_to(Vector2(s.pos.x + 0.5, s.pos.z + 0.5))
	t.check(away <= WS.RIDDLE_HERD_MAX + 1.0, "son troupeau est tout près (%.0f blocs)" % away)
	# Nourri à son troupeau, le daguet suit jusqu'à la pierre, pas à pas.
	var log: Variant = t._give_stub_game(server)
	var animals := server.animal_keeper
	var shape := server.world.shape
	var p := ServerPlayer.new(7, "Tom", "")
	server.players[7] = p
	p.arrived = true
	server.journal_keeper.player_joined(p)
	p.position = Vector3(anchor.x + 0.5, shape.surface_height(anchor.x, anchor.z), anchor.z + 0.5)
	animals._wake(herd)
	var deer: AnimalKeeper.Beast = animals.herds[herd["key"]].beasts[0]
	p.position = deer.pos + Vector3(1.0, 0.0, 0.0)
	animals.step(0.1, 1000)
	animals._feed(p, deer)
	keeper.player_sampled(p)
	t.check(not s.lit, "nourri loin d'elle : rien encore")
	var shut := 0
	for c: Vector2i in [Vector2i(floori(server.spawn_point.x), floori(server.spawn_point.z)), Vector2i(s.pos.x + 1, s.pos.z)]:
		animals.ground.column(c, true)
		shut += int(animals._path_probe(c, deer, INF) == AnimalGround.CLOSED)
	t.check(shut == 2 and animals._path_probe(deer.column, deer, INF) == deer.feet, "son chemin ne passe ni par le départ, ni par la zone d'une pierre")
	# Nourri au pied de la pierre, il n'a encore suivi personne.
	var home := deer.column
	var feet := deer.feet
	var far := p.position
	animals._put(deer, Vector2i(s.pos.x + 3, s.pos.z), s.pos.y)
	p.position = deer.pos
	t.check(animals.beasts_near(Vector3(s.pos), WS.RIDDLE_BEAST_NEAR).has(deer) and AnimalKeeper.follows(deer, p.key), "il est à son pied, et suit Tom")
	keeper.player_sampled(p)
	t.check(not s.lit, "nourri à son pied sans l'avoir menée : rien")
	animals._put(deer, home, feet)
	p.position = far
	var goal := Vector2(s.pos.x + 0.5, s.pos.z + 0.5)
	# Un mur de pierre en travers, à quelques pas du départ : le joueur passe,
	# le daguet doit en faire le tour.
	var ahead := (goal - center).normalized()
	var middle := Vector2(deer.pos.x, deer.pos.z) + ahead * 4.0
	var wall := {}
	for i in range(-8, 9):
		var c := Vector2i((middle + ahead.orthogonal() * (i * 0.5)).floor())
		for y in range(0, 3):
			wall[Vector3i(c.x, shape.surface_height(c.x, c.y) + y, c.y)] = true
	for b: Vector3i in wall:
		server.world.apply_block_change(b, Blocks.STONE)
	# À la pierre, puis, le daguet retenu par le terrain, des tours autour d'elle
	# comme un joueur en ferait pour le débloquer.
	var way: Array[Vector2] = [goal]
	for ring: float in [4.0, 9.0, 15.0]:
		for k in 9:
			way.append(goal + Vector2.from_angle(TAU * k / 8.0) * ring)
	way.append(goal)
	var at := Vector2(p.position.x, p.position.z)
	var now := 1000
	var stalled := 0
	for i in 3000:
		now += 100
		# Le joueur avance, et attend un peu le daguet s'il traîne.
		var gap := Vector2(deer.pos.x, deer.pos.z).distance_to(at)
		var near := gap < 8.0
		stalled = 0 if near else stalled + 1
		if not way.is_empty() and (near or (stalled > 40 and gap < 22.0)):
			at = at.move_toward(way[0], 0.25)
			p.position = Vector3(at.x, shape.surface_height(floori(at.x), floori(at.y)), at.y)
			if at.distance_to(way[0]) < 0.3:
				way.pop_front()
		animals.step(0.1, now)
		if i % 10 == 9:
			keeper.player_sampled(p)
		if s.lit:
			break
	t.check(s.lit and s.lit_by == "Tom", "le daguet a suivi jusqu'à la pierre, qui se rallume (joueur à %.0f, daguet à %.0f blocs)"
		% [at.distance_to(goal), Vector2(deer.pos.x, deer.pos.z).distance_to(goal)])
	server.players.erase(7)
	log.take()
	t._stop_server_only()


## Un arbre abattu, une feuille prise tout près des daguets, le monde fermé puis rouvert :
## la même pierre attend toujours son compagnon. Un mur, un trou dans le sol : non.
func _test_wood() -> void:
	t._cleanup_test_world()
	var server: GameServer = t._start_server_only(WS.RULES_DEFAULT, false, true, WOOD_SEED)
	var s := _riddled(server, StoneRiddles.DEER_FOLLOWS)
	if s == null:
		t.check(false, "une pierre à compagnon")
		t._stop_server_only()
		return
	var world := server.world
	var anchor: Vector3i = server.waystone_keeper.deer_herd(s.pos)["anchor"]
	var near := {} # les arbres dont une case au moins est tout près de leur ancre
	for x in range(-WS.ANIMAL_CLEAR_RADIUS, WS.ANIMAL_CLEAR_RADIUS + 1):
		for y in range(-WS.ANIMAL_CLEAR_RADIUS, WS.ANIMAL_CLEAR_RADIUS + 1):
			for z in range(-WS.ANIMAL_CLEAR_RADIUS, WS.ANIMAL_CLEAR_RADIUS + 1):
				var tree := Felling.tree_at(world.shape, anchor + Vector3i(x, y, z))
				if tree.w != 0:
					near[tree] = true
	t.check(not near.is_empty(), "des arbres tout près des daguets (%d)" % near.size())
	for tree: Vector4i in near:
		var felling := Felling.read(world.shape, world.edits, tree)
		world.apply_block_change(felling.leaves[0], Blocks.AIR)
		t.check(server.animal_keeper.accepts(anchor), "une feuille prise : ils restent")
		for p in felling.cells():
			world.apply_block_change(p, Blocks.AIR) # la souche aussi
		t.check(world.edits.has_edits_near(anchor, WS.ANIMAL_CLEAR_RADIUS) and server.animal_keeper.accepts(anchor), "un arbre abattu, et sa souche : ils restent")
	server.save_all()
	t._stop_server_only()
	server = t._start_server_only(WS.RULES_DEFAULT, false, true, WOOD_SEED)
	var again := _riddled(server, StoneRiddles.DEER_FOLLOWS)
	t.check(again != null and again.key == s.key and Waystones.has_riddle(again)
		and server.waystone_keeper.deer_herd(s.pos).get("anchor") == anchor, "rouvert : la même pierre attend le même troupeau")
	# Bâtir ou creuser là le fait partir, comme avant.
	world = server.world
	for at: Array in [[anchor + Vector3i(2, 0, 0), Blocks.PLANKS], [anchor + Vector3i(0, -1, 2), Blocks.AIR]]:
		var was := world.get_block(at[0])
		world.apply_block_change(at[0], at[1])
		t.check(not server.animal_keeper.accepts(anchor), "un bloc posé, un trou dans le sol : pas là (%s)" % [at])
		world.apply_block_change(at[0], was)
	t.check(server.animal_keeper.accepts(anchor), "remis comme avant : ils y sont")
	t._stop_server_only()


# --- Un monde qui existe déjà, une énigme devenue impossible ---------------------------

func _riddled(server: GameServer, riddle: String) -> Waystones.Stone:
	for key: String in server.waystone_keeper.state.stones:
		var s: Waystones.Stone = server.waystone_keeper.state.stones[key]
		if s.riddle == riddle:
			return s
	return null


## Récrit waystones.json, monde fermé.
func _rewrite(change: Callable) -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(t._ws_file()))
	change.call(d)
	t._ws_store_file(JSON.stringify(d))


func _stones_of(d: Dictionary, biome: String) -> Array:
	return (d["stones"] as Dictionary).values().filter(func(e: Dictionary) -> bool: return e["biome"] == biome)


func _test_old_world() -> void:
	# Un waystones.json d'avant les énigmes, dont toutes les pierres du marais ont été vues.
	t._cleanup_test_world()
	t._start_server_only()
	t._stop_server_only()
	_rewrite(func(d: Dictionary) -> void:
		for e: Dictionary in (d["stones"] as Dictionary).values():
			e.erase("riddle")
		for e: Dictionary in _stones_of(d, "waystone:marsh"):
			e["found"] = true)
	var server: GameServer = t._start_server_only()
	t.check(_riddled(server, StoneRiddles.MOSS_PATH) == null, "une pierre déjà trouvée garde ce qu'elle a demandé")
	t._stop_server_only()
	# Une seule reste à trouver : elle, si l'eau est à portée, ou aucune ; jamais une autre.
	var left := [""]
	_rewrite(func(d: Dictionary) -> void:
		for key: String in d["stones"]:
			if d["stones"][key]["biome"] == "waystone:marsh" and left[0] == "":
				d["stones"][key]["found"] = false
				left[0] = key)
	server = t._start_server_only()
	var s := _riddled(server, StoneRiddles.MOSS_PATH)
	t.check(s == null or s.key == left[0], "jamais une autre que celle qui reste à trouver")
	t._stop_server_only()

	# Une énigme d'une version plus récente : gardée, la pierre prend son offrande.
	_rewrite(func(d: Dictionary) -> void: d["stones"][left[0]]["riddle"] = "waystone:riddle.later")
	server = t._start_server_only()
	s = server.waystone_keeper.state.stones[left[0]]
	var p := ServerPlayer.new(7, "Tom", "")
	t.check(not Waystones.has_riddle(s) and server.waystone_keeper.offer_refusal(p, s.key).begins_with("Il faut")
		and s.to_save()["riddle"] == "waystone:riddle.later", "énigme inconnue : son offrande, et la clé reste")
	t._stop_server_only()

	# Écrite autrement par une version plus récente : pareil, et le champ reste tel quel.
	_rewrite(func(d: Dictionary) -> void: d["stones"][left[0]]["riddle"] = {"cle": "waystone:riddle.later", "pas": 2})
	server = t._start_server_only()
	s = server.waystone_keeper.state.stones[left[0]]
	t.check(not Waystones.has_riddle(s) and server.waystone_keeper.offer_refusal(p, s.key).begins_with("Il faut")
		and str(s.to_save()["riddle"]) == str({"cle": "waystone:riddle.later", "pas": 2}), "énigme d'une autre forme : son offrande, et le champ reste")
	t._stop_server_only()

	# Un monde d'une pose plus récente n'en reçoit pas ; un fichier illisible n'est pas réécrit.
	_rewrite(func(d: Dictionary) -> void:
		d["layout_version"] = WS.WAYSTONE_LAYOUT_VERSION + 1
		for e: Dictionary in d["stones"].values():
			e.erase("riddle")
			e["found"] = false)
	server = t._start_server_only()
	t.check(_riddled(server, StoneRiddles.MOSS_PATH) == null, "pose plus récente : aucune énigme donnée")
	t._stop_server_only()
	_rewrite(func(d: Dictionary) -> void: d["layout_version"] = WS.WAYSTONE_LAYOUT_VERSION)
	server = t._start_server_only()
	t.check(_riddled(server, StoneRiddles.MOSS_PATH) != null, "la même pose, connue : une énigme")
	t._stop_server_only()
	t._ws_store_file("{ cassé")
	server = t._start_server_only()
	t.check(server.waystone_keeper.state == null and FileAccess.get_file_as_string(t._ws_file()) == "{ cassé",
		"fichier illisible : rien, et rien de réécrit")
	t._stop_server_only()


func _test_way_out() -> void:
	t._cleanup_test_world()
	var server: GameServer = t._start_server_only(WS.RULES_DEFAULT, false, true, DEER_SEED)
	var log: Variant = t._give_stub_game(server)
	var keeper := server.waystone_keeper
	var p := ServerPlayer.new(7, "Tom", "")
	var eve := ServerPlayer.new(8, "Ève", "")
	server.players[7] = p
	p.arrived = true
	var moss := _riddled(server, StoneRiddles.MOSS_PATH)
	var deer := _riddled(server, StoneRiddles.DEER_FOLLOWS)
	t.check(moss != null and deer != null and not moss.found and not deer.found, "les deux énigmes, sur des pierres à trouver")
	if moss == null or deer == null:
		t._stop_server_only()
		return
	# Une base d'un côté : l'autre reste ; partout autour : plus de chemin.
	var step: int = BaseZone.rect(Vector3i.ZERO).size.x
	server.bases.create(eve, moss.pos + Vector3i(step / 2 + 2, 0, 0))
	keeper.bases_changed()
	t.check(Waystones.has_riddle(moss), "une base d'un côté : le chemin fait le tour")
	for x in [-1, 0, 1]:
		for z in [-1, 0, 1]:
			if x != 0 or z != 0:
				server.bases.create(eve, moss.pos + Vector3i(x * (step / 2 + 2), 0, z * (step / 2 + 2)))
	t.check(keeper.offer_refusal(p, moss.key) == WaystoneKeeper.RIDDLE_FADED and moss.riddle.is_empty(),
		"les bases d'une autre tout autour : la gravure s'efface, et le dit")
	var id := Waystones.offering_id(moss)
	p.inventory.add(id, moss.amount)
	t.check(keeper.offer_refusal(p, moss.key).is_empty(), "elle prend son offrande")
	t.check(not (JSON.parse_string(FileAccess.get_file_as_string(t._ws_file()))["stones"][moss.key] as Dictionary).has("riddle"),
		"c'est écrit")
	t.check(not t.RpcLog.of(log.take(), "receive_waystone").is_empty(), "les joueurs l'apprennent")
	# Une base entre les daguets et leur pierre : rejugée sans tout rechercher tant que le
	# chemin trouvé reste ouvert, jamais sur un chemin qui ne l'est plus.
	var anchor: Vector3i = keeper.deer_herd(deer.pos)["anchor"]
	var way: Array = keeper._deer_ways[deer.pos]
	t.check(way[0] == anchor and not (way[1] as Array).is_empty(), "le chemin des daguets est gardé (%d pas)" % (way[1] as Array).size())
	var middle: Vector2i = way[1][(way[1] as Array).size() / 2]
	server.bases.create(eve, Vector3i(middle.x, server.world.shape.surface_height(middle.x, middle.y), middle.y))
	keeper.bases_changed()
	t.check(not Waystones.has_riddle(deer) or keeper._deer_ways[deer.pos][1] != way[1] or keeper._is_straight(anchor, deer.pos),
		"une base sur leur chemin : un autre, ou l'offrande")
	server.bases.create(eve, anchor)
	keeper.bases_changed()
	t.check(not Waystones.has_riddle(deer) or not keeper.deer_herd(deer.pos).is_empty(),
		"une base sur leur pré : d'autres daguets, ou l'offrande")
	server.players.erase(7)
	t._drop_stub_game(server)
	t._stop_server_only()

	# Le même monde sans bêtes : son offrande, sans oublier l'énigme.
	t._cleanup_test_world()
	server = t._start_server_only(WS.RULES_DEFAULT, false, true, DEER_SEED)
	var key := _riddled(server, StoneRiddles.DEER_FOLLOWS).key
	t._stop_server_only()
	server = t._start_server_only(WS.RULES_DEFAULT, false, false, DEER_SEED)
	var s: Waystones.Stone = server.waystone_keeper.state.stones[key]
	t.check(server.waystone_keeper.offer_refusal(p, key).begins_with("Il faut") and s.to_network()["riddle"] == ""
		and s.to_save()["riddle"] == StoneRiddles.DEER_FOLLOWS, "sans bêtes : l'offrande, et l'énigme reste au fichier")
	t._stop_server_only()


func _test_guards() -> void:
	t._cleanup_test_world()
	var server: GameServer = t._start_server_only()
	var keeper := server.waystone_keeper
	var s := _riddled(server, StoneRiddles.MOSS_PATH)
	if s == null:
		t.check(false, "une énigme au marais")
		t._stop_server_only()
		return
	var p := ServerPlayer.new(7, "Tom", "")
	p.position = Vector3(s.pos) + Vector3(3.5, 0.0, 0.5)
	server.world_time = NIGHT
	keeper.player_sampled(p)
	t.check(not s.lit and keeper._no_path.has(s.key), "pas de chemin : on ne le cherche plus")
	# Un tapis de mousse jusqu'au large.
	var shape := server.world.shape
	for x in range(-WS.RIDDLE_WATER_MAX - 1, WS.RIDDLE_WATER_MAX + 2):
		for z in range(-WS.RIDDLE_WATER_MAX - 1, WS.RIDDLE_WATER_MAX + 2):
			var h := shape.surface_height(s.pos.x + x, s.pos.z + z)
			if maxi(absi(x), absi(z)) >= WS.RIDDLE_FOOT_REACH and h >= WS.SEA_LEVEL:
				for y in range(h - 2, h + 1):
					server.world.apply_block_change(Vector3i(s.pos.x + x, y, s.pos.z + z), Blocks.GLOWMOSS)
	t.check(not keeper._no_path.has(s.key), "un bloc a changé : on le cherchera")
	# Le haut de la pierre porte un autre bloc : jamais écrasé.
	server.world.apply_block_change(s.top(), Blocks.PLANKS)
	keeper.player_sampled(p)
	t.check(not s.lit and server.world.edits.get_block(s.top()) == Blocks.PLANKS, "un autre bloc à sa place : gardé")
	server.world.apply_block_change(s.top(), Blocks.WAYSTONE_DORMANT)
	# Trop loin, puis la nuit passée en dormant : au matin, rien ; la nuit d'après, oui.
	p.position.x += WS.WAYSTONE_WITNESS_DISTANCE + 5.0
	keeper.player_sampled(p)
	t.check(not s.lit, "personne auprès d'elle : rien")
	p.position.x -= WS.WAYSTONE_WITNESS_DISTANCE + 5.0
	server.world_time = floorf(NIGHT) + 1.0 + WS.WAKE_PHASE
	keeper.player_sampled(p)
	t.check(not s.lit, "le matin, après avoir dormi : rien, et le chemin reste")
	server.world_time = NIGHT + 1.0
	keeper.player_sampled(p)
	t.check(s.lit, "la nuit suivante, elle se rallume")
	keeper.player_sampled(p)
	t.check(keeper.offer_refusal(p, s.key) == WaystoneKeeper.OFFER_LIT, "une seule fois")
	t._stop_server_only()
	# Rouvert, le monde ne donne pas la même énigme à une autre.
	server = t._start_server_only()
	t.check(_riddled(server, StoneRiddles.MOSS_PATH).key == s.key, "une fois par monde")
	t._stop_server_only()


## La moitié du chemin un soir, le monde fermé puis rouvert, une nuit dormie d'un trait :
## rien ne se perd, et la nuit suivante la pierre se rallume.
func _test_half_way() -> void:
	t._cleanup_test_world()
	var server: GameServer = t._start_server_only(WS.RULES_DEFAULT, false, false, DEER_SEED)
	var s := _riddled(server, StoneRiddles.MOSS_PATH)
	var way: Array[Vector3i] = []
	if s != null:
		way = NetPeer._moss_way(server.world, s.pos)
	t.check(way.size() > 3, "un chemin à poser (%d mousses)" % way.size())
	if way.size() <= 3:
		t._stop_server_only()
		return
	var half := way.size() / 2
	for cell: Vector3i in way.slice(half):
		server.world.apply_block_change(cell, Blocks.GLOWMOSS)
	server.world_time = NIGHT
	var p := ServerPlayer.new(7, "Tom", "")
	p.position = Vector3(way[0]) + Vector3(0.5, 1.0, 0.5)
	server.waystone_keeper.player_sampled(p)
	t.check(not s.lit, "la moitié du chemin : rien")
	server.save_all()
	t._stop_server_only()

	server = t._start_server_only(WS.RULES_DEFAULT, false, false, DEER_SEED)
	var keeper := server.waystone_keeper
	var again := _riddled(server, StoneRiddles.MOSS_PATH)
	t.check(again != null and again.key == s.key and Waystones.has_riddle(again) and not again.lit, "rouvert : la même énigme attend")
	t.check(way.slice(half).all(func(c: Vector3i) -> bool: return server.world.get_block(c) == Blocks.GLOWMOSS), "et les mousses posées sont là")
	if again == null:
		t._stop_server_only()
		return
	# Il dort : la nuit passe d'un pas, le chemin se finit le jour.
	server.world_time = NIGHT
	var log: Variant = t._give_stub_game(server)
	server.night_keeper.pass_night()
	t.check(not NightRest.is_night(server.world_time), "au matin")
	for cell: Vector3i in way.slice(0, half):
		server.world.apply_block_change(cell, Blocks.GLOWMOSS)
	keeper.player_sampled(p)
	t.check(not again.lit, "le jour, le chemin entier attend")
	server.world_time = floorf(server.world_time) + fposmod(NIGHT, 1.0)
	keeper.player_sampled(p)
	t.check(again.lit, "la nuit venue, elle se rallume")
	t._stop_server_only()


## Un mur droit entre la bête et son but, ouvert à un bout : le pas au plus près
## s'y arrêterait ; le chemin en fait le tour, sans couper de coin.
func _test_path() -> void:
	var wall := func(c: Vector2i) -> int:
		return AnimalGround.CLOSED if c.x == 5 and c.y > -12 and c.y < 9 else 10
	var found := AnimalPath.find(Vector2i.ZERO, 10, Vector2i(10, 0), wall, 900)
	var path: Array[Vector2i] = found["path"]
	t.check(found["reached"] and path.back() == Vector2i(10, 0), "arrivé derrière le mur")
	var at := Vector2i.ZERO
	var ok := true
	for c in path:
		var d := c - at
		ok = ok and maxi(absi(d.x), absi(d.y)) == 1 and wall.call(c) >= 0
		if d.x != 0 and d.y != 0:
			ok = ok and wall.call(at + Vector2i(d.x, 0)) >= 0 and wall.call(at + Vector2i(0, d.y)) >= 0
		at = c
	t.check(ok, "pas à pas, ni dans le mur ni par un coin")
	t.check(AnimalPath.find(Vector2i.ZERO, 10, Vector2i(10, 0), wall, 900)["path"] == path, "même demande, même chemin")
	var short := AnimalPath.find(Vector2i.ZERO, 10, Vector2i(10, 0), wall, 5)
	t.check(not short["reached"] and (short["path"] as Array).size() <= 5, "recherche bornée")
	var cliff := func(c: Vector2i) -> int: return 14 if c.x >= 3 else 10
	t.check(not AnimalPath.find(Vector2i.ZERO, 10, Vector2i(6, 0), cliff, 900)["reached"], "une falaise ne se monte pas")
	var pending := func(_c: Vector2i) -> int: return AnimalGround.PENDING
	t.check(AnimalPath.find(Vector2i.ZERO, 10, Vector2i(6, 0), pending, 900)["pending"], "colonne pas encore calculée : on attend")
	var beside := AnimalPath.find(Vector2i.ZERO, 10, Vector2i(5, 0), wall, 900)
	t.check(beside["reached"] and (beside["path"] as Array).back() == Vector2i(4, 0) and (beside["path"] as Array).size() == 4,
		"un but fermé : à côté, sans fouiller tout le pays (%s)" % [beside["path"]])
	# Par morceaux, des colonnes calculées peu à peu : le même chemin qu'en une fois.
	var known := {}
	var budget := [0]
	var slowly := func(c: Vector2i) -> int:
		if not known.has(c):
			if budget[0] <= 0:
				return AnimalGround.PENDING
			budget[0] -= 1
			known[c] = wall.call(c)
		return known[c]
	var search := AnimalPath.new(Vector2i.ZERO, 10, Vector2i(10, 0), slowly, 900)
	var turns := 0
	var most := 0
	while not search.finished and turns < 1000:
		turns += 1
		budget[0] = 5
		most = maxi(most, search.advance(7))
	t.check(search.finished and search.reached and search.path == path and turns > 10 and most <= 7,
		"par morceaux (%d) : le même chemin, jamais plus de 7 colonnes à la fois (%d)" % [turns, most])


## Une énigme de la forêt donnée par la 0.15.0 (daguets à 32 blocs ou moins, tout droit),
## même à une pierre que personne ne choisirait plus : elle y reste, et n'est pas donnée
## une seconde fois.
func _test_given_before() -> void:
	t._cleanup_test_world()
	var server: GameServer = t._start_server_only(WS.RULES_DEFAULT, false, true, DEER_SEED)
	var keeper := server.waystone_keeper
	var given := {} # clé de la pierre -> distance du troupeau
	var chosen := _riddled(server, StoneRiddles.DEER_FOLLOWS)
	for key: String in keeper.state.stones:
		var s: Waystones.Stone = keeper.state.stones[key]
		if s.biome != "waystone:forest" or s.lit:
			continue
		for herd in keeper._deer_near(s.pos):
			if keeper._is_straight(herd["anchor"], s.pos):
				given[key] = Waystones.horizontal_distance(Vector3(herd["anchor"]), s.pos)
	t._stop_server_only()
	t.check(not given.is_empty() and chosen != null, "des pierres que la 0.15.0 pouvait choisir (%d)" % given.size())
	for key: String in given:
		_rewrite(func(d: Dictionary) -> void:
			for k: String in d["stones"]:
				if d["stones"][k].get("riddle", "") == StoneRiddles.DEER_FOLLOWS:
					d["stones"][k].erase("riddle")
			d["stones"][key]["riddle"] = StoneRiddles.DEER_FOLLOWS)
		server = t._start_server_only(WS.RULES_DEFAULT, false, true, DEER_SEED)
		var holders := (server.waystone_keeper.state.stones as Dictionary).values().filter(func(s: Waystones.Stone) -> bool:
			return s.riddle == StoneRiddles.DEER_FOLLOWS)
		t.check(holders.size() == 1 and (holders[0] as Waystones.Stone).key == key and Waystones.has_riddle(holders[0]),
			"%s, daguets à %.0f blocs : l'énigme lui reste" % [key, given[key]])
		t._stop_server_only()
