extends RefCounted
## Tests des passages, chez le joueur : l'aide, E, « Où aller ? », le sac, ce que le jeu en
## dit ; appelés par tests/run_tests.gd dont ils emploient les outils (`t`), avec les maisons
## d'essai de leur frère tests/travel_tests.gd (`s`). "--only=passage :".

const P := Blocks.PLANKS

var t: Object
var s: Object


func _init(tests: Object) -> void:
	t = tests
	s = load("res://tests/travel_tests.gd").new(tests)


func run() -> void:
	t._test("passage : le bloc a son nom", _test_name)
	t._test("passage : ce que le joueur en sait", _test_book)
	await t._test_async("passage : ce que le joueur en sait, en partie", _test_book_played)


func _test_name() -> void:
	t.check(Blocks.get_display_name(Blocks.PASSAGE_STONE) == "Pierre de passage", "celui que lit le joueur")


## Le livre du joueur `me`, tel que sa partie le remplit : le monde, les bases reçues, ce que
## le serveur lui dit en entrant.
func _book(server: GameServer, p: ServerPlayer, me: Player) -> PassageBook:
	me.nickname = p.nickname
	for base: BaseManager.BaseData in server.bases.bases.values():
		me.bases[base.id] = base.to_network()
	var book := PassageBook.new()
	book.setup(server.world, me.bases, server.travel_keeper.info_for(p), me, server.waystone_keeper.state, Journal.new(), server.rules())
	return book


func _test_book() -> void:
	var server: GameServer = s._open()[0]
	var world := server.world
	var tom: ServerPlayer = s._enter(server, 5, "Tom")
	var lea: ServerPlayer = s._enter(server, 6, "Léa")
	var cabin: BaseManager.BaseData = s._house(server, tom, s.SKY)
	var mill: BaseManager.BaseData = s._house(server, lea, s.SKY + s.FAR, "Le moulin")
	mill.guests = {tom.key: "Tom"}
	var tower: BaseManager.BaseData = s._house(server, lea, s.SKY - s.FAR, "La tour")
	var here: Vector3i = s._put_stone(server, cabin)
	var there: Vector3i = s._put_stone(server, mill)
	var me := Player.new()
	var book := _book(server, tom, me)
	var changes := [0]
	book.changed.connect(func() -> void: changes[0] += 1)
	var turned := func() -> int:
		var n: int = changes[0]
		changes[0] = 0
		return n
	var shut := func(cell: Vector3i) -> Dictionary:
		var out := {}
		for place in book.base_places(cell):
			out[place["name"]] = place["shut"]
		return out

	t.check(book.cells() == server.travel_keeper.cells() and book.base_at(here)["id"] == cabin.id and book.base_at(here + Vector3i(40, 0, 0)) == {}, "les pierres et leurs bases")
	t.check(shut.call(here) == {"Le moulin": Passages.Shut.NEVER_SEEN} and book.open_bases() == 1 and not book.linked(mill.id), "invité, jamais venu : fermée")
	book.note_visit(mill.id)
	t.check(turned.call() == 1 and shut.call(here) == {"Le moulin": Passages.Shut.NO} and book.open_bases() == 2, "il y est venu : ouverte")
	t.check(shut.call(there) == {"La cabane du haut": Passages.Shut.NO} and shut.call(s._put_stone(server, tower)) == {} and shut.call(here + Vector3i(40, 0, 0)) == {}, "de chez Léa, ses lieux à lui ; pas invité, ou hors de tout : rien")
	t.check(book.linked(cabin.id) and book.linked(mill.id) and not book.linked(tower.id), "sur la carte : celles que l'on peut rejoindre")
	# Une pierre part et revient ; un bloc posé dessus arrête ses mâts ; un autre ne dit rien.
	turned.call()
	world.apply_block_change(here, Blocks.AIR)
	t.check(turned.call() == 1 and not book.linked(mill.id) and not book.linked(cabin.id), "une seule pierre : on ne rejoint rien")
	world.apply_block_change(here, Blocks.PASSAGE_STONE)
	world.apply_block_change(here + Vector3i.UP, P)
	t.check(turned.call() == 2, "posée, puis couverte")
	world.apply_block_change(here + Vector3i.UP, Blocks.AIR)
	turned.call()
	world.apply_block_change(here + Vector3i.UP * 2, P)
	world.apply_block_change(here + Vector3i.UP * 2, Blocks.AIR)
	t.check(turned.call() == 0, "ailleurs : rien n'a changé")

	# Ce que dirait le serveur, à la même place.
	var bare: BaseManager.BaseData = s._house(server, tom, s.SKY + s.FAR * 2, "Sans pierre")
	me.bases[bare.id] = bare.to_network()
	book.touch()
	var walled := bare.totem + Vector3i(-3, 0, -3)
	s._wall_in(world, walled)
	for cell: Vector3i in [bare.totem + s.BESIDE, walled, here + Vector3i.LEFT * 4, here + Vector3i(60, 0, 0)]:
		var refusal := server.travel_keeper.placement_refusal(tom, cell)
		t.check(book.placement_refusal(cell) == (GameServer.refusal_text(refusal) if refusal != "" else ""), "poser : comme le serveur (« %s »)" % refusal)
	s._wall_in(world, walled, Blocks.AIR)
	t.check(book.placement_refusal(walled) == "", "un bloc change : la réponse aussi, tout de suite")

	# Le temps d'en parler, comme le serveur le compte.
	t.check(book.worth() == 0 and book.told_at_entry == 0, "la Mère dort")
	server.waystone_keeper.state.mother.lit = true
	tom.visited.note(mill.id, mill.totem)
	server.travel_keeper.player_sampled(tom)
	t.check(book.worth() == 2 and tom.passages_told == 2, "elle brûle : la même réponse des deux côtés")
	t.check(_book(server, tom, me).told_at_entry == 2, "à la partie suivante, c'est dit")
	me.bases.erase(mill.id)
	turned.call()
	book.forget_base(mill.id)
	t.check(turned.call() == 1 and shut.call(here) == {"Sans pierre": Passages.Shut.NO_STONE}, "la base n'est plus : oubliée")
	me.bases[mill.id] = mill.to_network()
	book.touch()
	t.check(shut.call(here)["Le moulin"] == Passages.Shut.NEVER_SEEN, "et si elle revenait, il faudrait y retourner")

	# bases.json illisible chez l'hôte.
	var asleep := PassageBook.new()
	asleep.setup(world, {}, null, me, server.waystone_keeper.state, Journal.new(), server.rules())
	t.check(asleep.asleep and not book.asleep and asleep.placement_refusal(here) == "Les pierres de passage dorment pour cette partie.", "elles dorment, et il le sait")
	me.free()
	s._shut(server)


## La partie remplit le livre et le donne au joueur : ce que chaque message y change.
func _test_book_played() -> void:
	t._cleanup_test_world()
	var player: Player = await t._start_game()
	if player == null:
		t.check(false, "partie d'essai")
		return
	var game: Node = t._game
	var server: GameServer = game.server
	var tom := server.get_player(WS.SERVER_PEER_ID)
	var start := Time.get_ticks_msec()
	while (not tom.arrived or tom.waits_ashore) and Time.get_ticks_msec() - start < 10000:
		await t.physics_frame
	var book := player.passages
	t.check(book != null and book == game.passages and player.landing == null and not book.asleep and book.cells().is_empty(), "il l'a en entrant")
	var changes := [0]
	book.changed.connect(func() -> void: changes[0] += 1)
	var seen := func(what: String, n := 1) -> void:
		t.check(changes[0] == n, "%s : le livre le sait (%d)" % [what, changes[0]])
		changes[0] = 0
	var lea := ServerPlayer.new(6, "Léa", "")
	var cabin: BaseManager.BaseData = s._house(server, tom, s.SKY)
	var mill: BaseManager.BaseData = s._house(server, lea, s.SKY + s.FAR, "Le moulin")
	mill.guests = {tom.key: tom.nickname}
	for base: BaseManager.BaseData in [cabin, mill]:
		server._broadcast_base(base)
	seen.call("deux bases", 2)
	var here: Vector3i = s._put_stone(server, cabin)
	s._put_stone(server, mill)
	seen.call("deux pierres", 2)
	t.check(book.base_places(here).map(func(e: Dictionary) -> int: return e["shut"]) == [Passages.Shut.NEVER_SEEN], "le moulin, où il n'est jamais venu")
	tom.position = Vector3(mill.totem)
	server.travel_keeper.player_sampled(tom)
	seen.call("une visite")
	t.check(book.base_places(here)[0]["shut"] == Passages.Shut.NO and book.linked(mill.id), "il y est venu")
	server.waystone_keeper.broadcast(server.waystone_keeper.state.stones.keys()[0], "")
	seen.call("une pierre de chemin")
	var mother := server.waystone_keeper.state.mother
	mother.lit = true
	game.receive_mother(mother.to_network(), "")
	seen.call("la Pierre-Mère")
	t.check(book.worth() == 2, "et ce qu'il est temps d'en dire")
	server._remove_base(mill)
	seen.call("une base retirée")
	t.check(book.base_places(here).is_empty(), "elle n'y est plus")
	t._stop_game()
	t._cleanup_test_world()
