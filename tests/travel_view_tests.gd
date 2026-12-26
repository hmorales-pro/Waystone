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
	t._test("passage : le joueur et le serveur disent pareil", _test_same_answers)
	await t._test_async("passage : ce que dit l'aide, ce que fait E", _test_help)
	await t._test_async("passage : une pierre en main", _test_held)
	await t._test_async("passage : une pierre en main, en cubes", _test_held.bind(false))
	await t._test_async("passage : viser le pied de la pierre", _test_foot)
	await t._test_async("passage : « Où aller ? »", _test_panel)
	await t._test_async("passage : jamais deux panneaux", _test_one_panel)
	await t._test_async("passage : la recette dans le sac", _test_bag)
	await t._test_async("passage : ce que le jeu en dit", _test_said)
	await t._test_async("passage : le regard à l'arrivée", _test_look)
	await t._test_async("passage : où l'on est, dit une fois", _test_place_words)
	await t._test_async("passage : en partie : deux bases, aller et retour", _test_play)
	await t._test_async("passage : en partie, en cubes", _test_play.bind(false))
	await t._test_async("passage : l'essai", _test_trial)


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
	t.check(book.base_places(here)[0]["region"] == CarnetContent.name_of(Journal.CONTREES, server.journal_keeper.region_at(Vector3(there))).to_lower() and book.base_places(here)[0]["region"] != "", "et l'on sait dans quelle contrée (%s)" % book.base_places(here)[0]["region"])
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
	tom.journal.pistes_done = true # la piste passe après les conseils du début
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


## Une partie, son joueur arrivé ; faux si elle ne s'ouvre pas. `again` : le même monde.
func _play(again := false) -> bool:
	if not again:
		t._cleanup_test_world()
	if await t._start_game() == null:
		t.check(false, "partie d'essai")
		return false
	var me: ServerPlayer = t._game.server.get_player(WS.SERVER_PEER_ID)
	var start := Time.get_ticks_msec()
	while (not me.arrived or me.waits_ashore) and Time.get_ticks_msec() - start < 10000:
		await t.physics_frame
	return true


func _leave() -> void:
	t._stop_game()
	t._cleanup_test_world()


## La partie remplit le livre et le donne au joueur : ce que chaque message y change.
func _test_book_played() -> void:
	if not await _play():
		return
	var game: Node = t._game
	var server: GameServer = game.server
	var player: Player = game.local_player
	var tom := server.get_player(WS.SERVER_PEER_ID)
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
	_leave()


# --- Devant la pierre --------------------------------------------------------------------

## Des mondes au hasard : ce que le livre montre d'une pierre est ce que le serveur
## accepterait, et ce qu'il en dit la raison qu'il donnerait.
func _test_same_answers() -> void:
	var server: GameServer = s._open()[0]
	var tom: ServerPlayer = s._enter(server, 5, "Tom")
	var lea: ServerPlayer = s._enter(server, 6, "Léa")
	var owners: Array[ServerPlayer] = [tom, lea, lea, tom, lea, lea]
	var houses: Array[BaseManager.BaseData] = []
	for i in owners.size():
		houses.append(s._house(server, owners[i], s.SKY + s.FAR * i, "Maison %d" % i))
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var asked := 0
	var wrong := []
	var kinds := {}
	for round in 40:
		tom.visited = VisitedBases.new()
		for house in houses:
			server.world.apply_block_change(house.totem + s.BESIDE, Blocks.PASSAGE_STONE if rng.randf() < 0.7 else Blocks.AIR)
			house.guests = {tom.key: "Tom"} if house.owner_key == lea.key and rng.randf() < 0.6 else {}
			if house.owner_key == tom.key or rng.randf() < 0.6:
				tom.visited.note(house.id, house.totem)
		var me := Player.new()
		var book := _book(server, tom, me)
		for from in houses:
			var stone: Vector3i = from.totem + s.BESIDE
			if not Blocks.is_passage(server.world.get_block(stone)):
				continue
			tom.position = Vector3(stone) + Vector3(1.5, 0.0, 0.5)
			var answer := book.at_stone(stone, tom.position + Vector3.UP * WS.PLAYER_EYE_HEIGHT)
			var open: Array = [answer["go"]] if answer.has("go") else answer.get("choose", []).filter(func(place: Dictionary) -> bool: return place["shut"] == Passages.Shut.NO)
			for to in houses:
				var refusal := server.travel_keeper.passage_refusal(tom, stone, to.id)
				asked += 1
				if (refusal == "") != open.any(func(place: Dictionary) -> bool: return place["id"] == to.id):
					wrong.append([round, from.name, to.name, refusal, answer])
				elif answer.has("say") and refusal == answer["say"]:
					kinds[TravelKeeper.NEVER_SEEN] = true
			if answer.has("say"):
				kinds[answer["say"].left(12)] = true
		me.free()
	t.check(wrong.is_empty() and asked > 500, "%d départs : ce qu'il montre ouvert l'est, le reste non (%s)" % [asked, wrong.slice(0, 2)])
	t.check(kinds.has(TravelKeeper.NEVER_SEEN) and kinds.size() >= 4, "et rien d'ouvert, de plusieurs façons (%s)" % [kinds.keys()])
	s._shut(server)


## Les neuf réponses d'une pierre : ce que l'on en lit et ce que fait E, chaque fois ensemble.
func _test_help() -> void:
	if not await _play():
		return
	var game: Node = t._game
	var server: GameServer = game.server
	var player: Player = game.local_player
	var hud: Hud = game.hud
	var me := server.get_player(WS.SERVER_PEER_ID)
	var lea := ServerPlayer.new(6, "Léa", "")
	var waited := [0]
	server.travel_keeper.clock = func() -> int: # il a toujours laissé passer le temps qu'il faut
		waited[0] += 10000
		return Time.get_ticks_msec() + waited[0]
	var guest := {me.key: me.nickname}
	var share := func(base: BaseManager.BaseData) -> void: server._broadcast_base(base)
	# Devant la pierre `cell` : l'aide, puis où mène E, ou « la liste », ou null.
	var press := func(cell: Vector3i) -> Array:
		var stand := Vector3(cell) + Vector3(1.5, 0.0, 0.5)
		t._teleport(player, stand)
		me.waits_ashore = false
		player.interaction.target = cell
		var said := hud.hint()
		player.interact()
		var done: Variant = null
		if hud.travel_panel.visible:
			done = "la liste"
			hud.travel_panel.close_panel()
		elif player.global_position != stand:
			done = player.base_at(floori(player.global_position.x), floori(player.global_position.z)).get("name")
		return [said, done]
	var says := func(text: String) -> Array: return [[Hud._gesture([], text)], null]
	var goes := func(text: String, where: String) -> Array: return [[Hud._gesture(["interact"], text)], where]
	var come := func(base: BaseManager.BaseData) -> void:
		me.position = Vector3(base.totem)
		server.travel_keeper.player_sampled(me)

	# Invité dans une base de Léa sur deux.
	var mill: BaseManager.BaseData = s._house(server, lea, s.SKY, "Le moulin")
	mill.guests = guest
	var light: BaseManager.BaseData = s._house(server, lea, s.SKY + s.FAR, "Le phare")
	share.call(mill)
	share.call(light)
	come.call(mill)
	var at_mill: Vector3i = s._put_stone(server, mill)
	t.check(press.call(at_mill) == says.call("Fonde une autre base (un totem), et poses-y aussi une pierre de passage : elles se répondront."), "elle est seule : quoi faire")
	var at_light: Vector3i = s._put_stone(server, light)
	t.check(press.call(at_mill) == says.call("Elle mène aux autres bases de Léa : demande-lui de t'y inviter."), "elle ne répond qu'à une base fermée pour lui")
	t.check(press.call(at_light) == says.call("La pierre de passage de Léa."), "et de l'autre, il n'est pas invité")
	# Sa cabane, sans pierre puis avec.
	var cabin: BaseManager.BaseData = s._house(server, me, s.SKY + s.FAR * 2)
	share.call(cabin)
	t.check(press.call(at_mill) == says.call("Pose une pierre de passage à « La cabane du haut » aussi : elles se répondront."), "sa cabane n'en a pas")
	var at_cabin: Vector3i = s._put_stone(server, cabin)
	t.check(press.call(at_mill) == goes.call("rejoindre « La cabane du haut »", "La cabane du haut"), "un seul lieu : on y va")
	t.check(press.call(at_cabin) == goes.call("rejoindre « Le moulin »", "Le moulin"), "et on en revient")
	var tower: BaseManager.BaseData = s._house(server, me, s.SKY + s.FAR * 3, "La tour")
	share.call(tower)
	t.check(press.call(at_cabin) == goes.call("rejoindre « Le moulin »", "Le moulin"), "une base sans pierre n'y change rien")
	# Une base où il n'est jamais venu : la liste la montre, même s'il n'y a qu'un lieu ouvert.
	light.guests = guest
	share.call(light)
	t.check(press.call(at_cabin) == goes.call("choisir où aller", "la liste"), "un lieu ouvert, un autre à visiter")
	mill.guests = {}
	share.call(mill)
	t.check(press.call(at_cabin) == says.call("Va une première fois à « Le phare » : ensuite, la pierre t'y mènera."), "seulement celui-là : il faut y aller")
	mill.guests = guest
	share.call(mill)
	come.call(light)
	t.check(press.call(at_cabin) == goes.call("choisir où aller", "la liste"), "deux lieux ouverts")
	# Le reste.
	var lost: Vector3i = s.SKY + Vector3i(60, 0, 0)
	server.world.apply_block_change(lost, Blocks.PASSAGE_STONE)
	t.check(press.call(lost) == says.call("Cette pierre n'est dans aucune base : reprends-la, et pose-la près d'un totem."), "hors de toute base")
	player.passages.asleep = true
	t.check(press.call(at_cabin) == says.call("Les pierres de passage dorment pour cette partie."), "endormies")
	player.passages.asleep = false
	server.world.apply_block_change(at_cabin, Blocks.AIR)
	t.check(press.call(at_cabin)[0].is_empty() and not player.interact_with_passage(), "plus de pierre : E passe à la suite")
	_leave()


## Une pierre en main, chaque fois qu'elle se pose ou non : l'aide, le repère à la craie, le
## clic et le bouton gardé disent ce que répond le serveur.
func _test_held(relief := true) -> void:
	VisualSettings.relief()
	var keep := VisualSettings._relief
	VisualSettings._relief = relief and keep
	await _hold_a_stone()
	VisualSettings._relief = keep


func _hold_a_stone() -> void:
	if not await _play():
		return
	var game: Node = t._game
	var server: GameServer = game.server
	var world: World = game.world
	var player: Player = game.local_player
	var hud: Hud = game.hud
	var hand := player.interaction
	var me := server.get_player(WS.SERVER_PEER_ID)
	var said: Array = []
	hand.refused.connect(func(text: String) -> void: said.append(text))
	t._set_inventory({Blocks.PASSAGE_STONE: 9, P: 9})
	hand.setup_hotbar(PackedInt32Array([Blocks.PASSAGE_STONE, P, 0, 0, 0, 0, 0, 0, Blocks.TOTEM]), game.inventory)
	hand.select_slot(0)
	# Un plancher en plein ciel, d'abord sans totem ; on vise la case `cell`, une planche devant soi.
	var cell: Vector3i = s.SKY + s.BESIDE
	for x in range(-5, 6):
		for z in range(-5, 6):
			world.apply_block_change(s.SKY + Vector3i(x, -1, z), P)
	await t._settle_at(player, Vector3(cell) + Vector3(0.5, 0.0, 2.5))
	# Vise là, puis clique et garde le bouton ; `refusal` : ce qui s'en dit, "" si elle s'y pose.
	var press := func(what: String, refusal: String) -> void:
		await t._relief_settled()
		t._look_toward(player, Vector3(cell) + Vector3(0.5, 0.0, 0.5))
		await t._frames(3)
		t.check(hand.target == cell + Vector3i.DOWN and hand.target_place == cell, "%s : la case visée (%s)" % [what, hand.target])
		player.passages._answers.clear() # chacune sert un moment
		hand._zones.clear()
		said.clear()
		hud.aim_help.clear_message()
		var had := me.inventory.get_count(Blocks.PASSAGE_STONE)
		var hint := hud.hint()
		var chalk := hand.can_place_held()
		var server_says := server.travel_keeper.placement_refusal(me, cell)
		t.check((GameServer.refusal_text(server_says) if server_says != "" else "") == refusal, "%s : le serveur répond « %s »" % [what, server_says])
		t.check(hint == [Hud._gesture([], refusal) if refusal != "" else Hud._gesture(["place_block"], Hud.PASSAGE_PLACE)], "%s : l'aide (« %s »)" % [what, hud.hint_text()])
		t.check(chalk == (refusal == ""), "%s : le repère %s" % [what, "la promet" if chalk else "ne promet rien"])
		var clicks := [hand.press_place(), hand.try_place(), hand.try_place()]
		t.check(clicks == [refusal == "", false, false] and said == ([refusal] if refusal != "" else []), "%s : le clic, puis le bouton gardé (%s, dit %s)" % [what, clicks, said])
		t.check(had - me.inventory.get_count(Blocks.PASSAGE_STONE) == int(refusal == "") and Blocks.is_passage(world.get_block(cell)) == (refusal == ""), "%s : %d posée" % [what, had - me.inventory.get_count(Blocks.PASSAGE_STONE)])
	await press.call("hors de toute base", "Une pierre de passage se pose dans une base, autour d'un totem.")
	var base: BaseManager.BaseData = s._house(server, me, s.SKY)
	server._broadcast_base(base)
	# Entre quatre vitres, le regard s'arrête à la première : la case se donne.
	s._wall_in(world, cell, Blocks.GLASS)
	hand.target = cell + Vector3i.DOWN
	hand.target_place = cell
	said.clear()
	var walled := "Une pierre de passage demande une place libre à côté d'elle, pour y arriver."
	t.check(hud.held_hint() == [Hud._gesture([], walled)] and not hand.can_place_held() and not hand.press_place() and not hand.try_place() and said == [walled] and server.handle_place(1, cell, Blocks.PASSAGE_STONE) == Passages.NO_ROOM, "emmurée : dit partout pareil (%s)" % [said])
	s._wall_in(world, cell, Blocks.AIR)
	player.passages.asleep = true
	server._bases_unreadable = true
	await press.call("bases illisibles", "Les pierres de passage dorment pour cette partie.")
	player.passages.asleep = false
	server._bases_unreadable = false
	await press.call("dans une base", "")
	world.apply_block_change(cell, Blocks.AIR)
	var first := cell + Vector3i(2, 0, 0)
	world.apply_block_change(first, Blocks.PASSAGE_STONE)
	await press.call("une seconde dans la même base", "Une pierre de passage est déjà là : une par base suffit.")
	world.apply_block_change(first, Blocks.AIR)
	# Chez une amie : invité, comme chez soi ; sinon, c'est le serveur qui répond au clic.
	var lea := ServerPlayer.new(6, "Léa", "")
	base.owner_key = lea.key
	base.owner_name = "Léa"
	base.guests = {me.key: me.nickname}
	server._broadcast_base(base)
	await press.call("invité chez Léa", "")
	world.apply_block_change(cell, Blocks.AIR)
	base.guests = {}
	server._broadcast_base(base)
	await t._relief_settled()
	await t._frames(3)
	hand._zones.clear()
	said.clear()
	hud.clear_notifications()
	t.check(hud.held_hint().is_empty() and not hand.can_place_held() and hand.press_place() and said.is_empty() and t._count_notifications("Tu es chez Léa") == 1 and world.get_block(cell) == Blocks.AIR, "sans y être invité : ni aide ni repère, et le serveur répond (%s)" % [hud.get_notification_texts()])
	# Un autre bloc n'a rien à dire de plus.
	base.guests = {me.key: me.nickname}
	server._broadcast_base(base)
	world.apply_block_change(first, Blocks.PASSAGE_STONE)
	hand.select_slot(1)
	hand._zones.clear()
	t.check(hud.held_hint().is_empty() and hand.can_place_held() and hand.press_place() and world.get_block(cell) == P, "des planches se posent où une pierre ne va pas")
	_leave()


## Là où le sol montré est plus bas que la grille (la boue d'un marais), le regard touche, au
## pied d'une pierre, la face du dessus qu'elle couvre : c'est la pierre que l'on vise.
func _test_foot() -> void:
	if not await _play():
		return
	var game: Node = t._game
	var server: GameServer = game.server
	var world: World = game.world
	var player: Player = game.local_player
	var hand := player.interaction
	if world.relief == null:
		_leave()
		return
	var found: Variant = null
	for dx in range(-60, 61, 3):
		for dz in range(-60, 61, 3):
			var x := floori(server.spawn_point.x) + dx
			var z := floori(server.spawn_point.z) + dz
			var c := Vector3i(x, world.standing_y(x, z), z)
			if found == null and c.y > WS.SEA_LEVEL + 1 and ShownGround.is_relief(world.get_block(c + Vector3i.DOWN)) and world.support_y(c) < c.y - 0.3 \
					and range(3).all(func(i: int) -> bool: return Standing.holds(c + Vector3i(0, 0, i), world.get_block)):
				found = c
	t.check(found != null, "un sol montré plus bas que la grille (%s)" % found)
	if found == null:
		_leave()
		return
	var cell: Vector3i = found
	await t._settle_at(player, Vector3(cell) + Vector3(0.5, 0.3, 2.3))
	await t._relief_settled()
	# Juste devant le pied, au ras du sol montré.
	var at := Vector3(cell.x + 0.5, world.support_y(cell) + 0.02, cell.z + 0.9)
	t._look_toward(player, at)
	await t._frames(3)
	t.check(hand.target == cell + Vector3i.DOWN and hand.target_place == cell, "le sol nu, sous le regard (%s, %s)" % [hand.target, cell])
	for id: int in [Blocks.PASSAGE_STONE, Blocks.WORKBENCH]:
		world.apply_block_change(cell, id)
		await t._relief_settled()
		t._look_toward(player, at)
		await t._frames(3)
		t.check(hand.target == cell and hand.target_place == cell + Vector3i(0, 0, 1), "%s posé là : son pied, c'est lui (%s, pose en %s)" % [Blocks.get_display_name(id), hand.target, hand.target_place])
		if id == Blocks.PASSAGE_STONE:
			t.check(player.targeted_passage() == cell and game.hud.hint_text() == TravelKeeper.IN_NO_BASE, "et l'aide dit le geste suivant (« %s »)" % game.hud.hint_text())
	for id: int in [Blocks.TOTEM, P]:
		world.apply_block_change(cell, id)
		await t._relief_settled()
		await t._frames(3)
		# Un plancher rend sa grille au sol qu'il couvre : le regard s'arrête alors au bloc d'à côté.
		var ground: Variant = hand.target
		t.check(ground != null and ground.y == cell.y - 1 and ShownGround.is_relief(world.get_block(ground)), "%s : le sol, comme avant, un clic n'y prend pas ce qu'il porte (%s)" % [Blocks.get_display_name(id), ground])
	_leave()


# --- Les papiers ---------------------------------------------------------------------------

static func _place(id: int, name: String, by: String, at: Vector3i, shut := Passages.Shut.NO) -> Dictionary:
	return {"kind": Passages.KIND_BASE, "id": id, "key": "", "name": name, "by": by, "at": at, "shut": shut}


func _test_panel() -> void:
	var headless_size: Vector2i = t.root.size
	t.root.size = Vector2i(1280, 720) # sans affichage, 64 pixels : aucun clic n'atteindrait une ligne
	var window := Control.new()
	window.size = t.root.size
	t.root.add_child(window)
	var panel := TravelPanel.new()
	window.add_child(panel)
	var eye := Vector3(0.5, 10.0, 0.5)
	var by_id := func(id: int) -> Control: return panel.get_row(id)
	var focused := func() -> Control: return t.root.gui_get_focus_owner()
	var asked := []
	panel.chosen.connect(func(place: Dictionary) -> void: asked.append(place["id"]))
	var closed := [0]
	panel.closed.connect(func() -> void: closed[0] += 1)
	var places: Array[Dictionary] = [_place(1, "La tour", "", Vector3i(0, 0, 90), Passages.Shut.NO_STONE), _place(2, "Le phare", "Léa", Vector3i(50, 0, 0), Passages.Shut.NEVER_SEEN),
		_place(3, "Le moulin", "Léa", Vector3i(4, 0, 0)), _place(4, "La cabane du haut", "", Vector3i(226, 0, -226))]
	places = Passages.from_here(places, eye)
	panel.open(places, eye)
	await t._frames(2)
	t.check(Array(panel.get_texts()) == ["Où aller ?", "La cabane du haut", "au nord-est, à 320 blocs", "Le moulin", "chez Léa · tout près",
		"La tour", "pas encore de pierre de passage", "Le phare", "chez Léa · vas-y une première fois", KeyLabels.fill(BasePanel.CLOSE_TEXT)], "ses mots, dans l'ordre (%s)" % [panel.get_texts()])
	t.check(TravelPanel.note_of(places[1].merged({"region": "montagne"}), eye) == "chez Léa · montagne · tout près" and TravelPanel.note_of(places[0].merged({"region": "marais"}), eye) == "marais · au nord-est, à 320 blocs"
		and TravelPanel.note_of(places[2].merged({"region": "plaine"}), eye) == "pas encore de pierre de passage", "et la contrée, entre chez qui et de quel côté ; pas pour un lieu fermé")
	t.check([4, 3].all(func(id: int) -> bool: return by_id.call(id) is Button) and not [1, 2].any(func(id: int) -> bool: return by_id.call(id) is Button), "les lieux fermés ne se choisissent pas")
	t.check(focused.call() == by_id.call(4), "le clavier sur le premier lieu")
	# Au clavier : bas, encore bas (au bouton de fermeture), haut.
	t.root.push_input(t._key(KEY_DOWN))
	t.check(focused.call() == by_id.call(3), "bas : le lieu suivant")
	var row: Control = by_id.call(3)
	panel.open(places, eye + Vector3(0.1, 0, 0))
	t.check(by_id.call(3) == row, "rien n'a changé : rien n'est refait")
	places[3]["shut"] = Passages.Shut.NO
	panel.open(Passages.from_here(places, eye), eye)
	t.check(by_id.call(3) != row and focused.call() == by_id.call(3) and by_id.call(2) is Button, "le phare s'ouvre : la liste le dit, et l'on reste au moulin")
	var tap := func(key: Key) -> void: # un bouton ne répond qu'au relâchement
		for down: bool in [true, false]:
			var e: InputEventKey = t._key(key)
			e.pressed = down
			t.root.push_input(e)
	tap.call(KEY_ENTER)
	t.check(asked == [3], "Entrée : on y va (%s)" % [asked])
	tap.call(KEY_SPACE)
	t.check(asked == [3] and panel.visible, "Espace ne choisit rien")
	# À la souris : un clic parti avant que la liste ne soit là ne compte pas.
	await t._frames(2)
	var click := func(id: int) -> void: t._click(by_id.call(id).get_global_rect().get_center())
	panel._since = Time.get_ticks_msec()
	click.call(4)
	t.check(asked == [3], "un clic trop tôt : rien")
	panel._since = Time.get_ticks_msec() - TravelPanel.CLICK_GUARD_MS
	click.call(4)
	t.check(asked == [3, 4], "puis il compte (%s)" % [asked])
	for action: String in ["interact", "pause"]:
		closed[0] = 0
		panel.open(places, eye)
		t.root.push_input(_press_of(action))
		t.check(not panel.visible and closed[0] == 1, "%s : fermée" % action)
	# Peu ou beaucoup de lieux, une grande ou une petite fenêtre : des lignes entières, dedans.
	for size: Vector2 in [Vector2(1280, 720), Vector2(960, 540), Vector2(1920, 1080)]:
		window.size = size
		for n: int in [1, 5, 16]:
			var many: Array[Dictionary] = []
			for i in n:
				many.append(_place(10 + i, "Le refuge du bout du lac" if i == 0 else "Base %d" % i, "Léa" if i % 2 else "", Vector3i(0, 0, 20 * (i + 1)), Passages.Shut.NO if i < maxi(n - 2, 1) else Passages.Shut.NO_STONE))
			panel.open(many, eye)
			await t._frames(2)
			var paper := panel.paper_rect()
			var list: ScrollContainer = panel._scroll
			var shown := (list.size.y + TravelPanel.ROW_GAP) / (WorldRow.HEIGHT + TravelPanel.ROW_GAP)
			t.check(Rect2(Vector2.ZERO, size).encloses(paper) and is_equal_approx(shown, roundf(shown)) and shown >= mini(n, TravelPanel.ROWS_LEAST),
				"%d lieux dans %s : %s lignes, papier %s" % [n, size, shown, paper])
			for i in n:
				t.root.push_input(t._key(KEY_DOWN))
			await t._frames(2)
			var last: Control = by_id.call(10 + maxi(n - 2, 1) - 1)
			last.grab_focus()
			await t._frames(2)
			t.check(list.get_global_rect().encloses(last.get_global_rect()), "%d lieux dans %s : le dernier se montre" % [n, size])
			panel.close_panel()
	window.free()
	t.root.size = headless_size


## L'appui sur la touche de `action`.
static func _press_of(action: String) -> InputEventKey:
	var out: InputEventKey = InputMap.action_get_events(action).filter(func(e: InputEvent) -> bool: return e is InputEventKey)[0].duplicate()
	out.pressed = true
	return out


## Le joueur devant la pierre de sa cabane, dans le ciel. Elle mène au moulin d'une amie, où
## il est déjà venu, et mènerait à son phare : [la case de sa pierre, le moulin, le phare].
func _three_houses() -> Array:
	var server: GameServer = t._game.server
	var me := server.get_player(WS.SERVER_PEER_ID)
	var lea := ServerPlayer.new(6, "Léa", "")
	var cabin: BaseManager.BaseData = s._house(server, me, s.SKY)
	var mill: BaseManager.BaseData = s._house(server, lea, s.SKY + s.FAR, "Le moulin")
	var light: BaseManager.BaseData = s._house(server, lea, s.SKY - s.FAR, "Le phare")
	var here: Vector3i = s._put_stone(server, cabin)
	for base: BaseManager.BaseData in [cabin, mill, light]:
		if base != cabin:
			base.guests = {me.key: me.nickname}
			s._put_stone(server, base)
		server._broadcast_base(base)
	me.position = Vector3(mill.totem)
	server.travel_keeper.player_sampled(me)
	await t._settle_at(t._game.local_player, Vector3(here) + Vector3(2.5, 0.0, 0.5))
	return [here, mill, light]


## E ouvre la liste quand il y a le choix ; un autre papier la remplace, elle remplace l'autre.
func _test_one_panel() -> void:
	if not await _play():
		return
	var player: Player = t._game.local_player
	var hud: Hud = t._game.hud
	var server: GameServer = t._game.server
	var all: Array = await _three_houses()
	var here: Vector3i = all[0]
	var papers := {"liste": hud.travel_panel, "base": hud.base_panel, "sac": hud.bag_panel, "carte": hud.map_view, "carnet": hud.journal_panel, "touches": hud.keys_panel, "pause": hud.pause_panel}
	var shown := func() -> Array: return papers.keys().filter(func(name: String) -> bool: return papers[name].visible)
	var look := func() -> void: t._look_toward(player, Vector3(here) + Vector3.ONE * 0.5)
	look.call()
	await t._frames(3)
	t.check(player.targeted_passage() == here and hud.hint() == [Hud._gesture(["interact"], Hud.PASSAGE_CHOOSE)], "devant sa pierre, un lieu ouvert et un à visiter : « %s »" % hud.hint_text())
	t.root.push_input(_press_of("interact"))
	t.check(shown.call() == ["liste"] and hud.is_panel_open(), "E : la liste, un panneau comme les autres")
	await t._frames(3)
	t.check(shown.call() == ["liste"] and not hud.hotbar.visible and not hud.crosshair.visible, "elle reste, sans la barre ni le viseur")
	# Une carte de texte passe là où elle est : elle attend.
	hud.show_text_card("Un titre", "Un texte.")
	await t._frames(2)
	var waits := not hud._cards.visible
	hud.travel_panel.close_panel()
	await t._frames(2)
	t.check(waits and hud._cards.visible and hud.text_card().size() == 2, "une carte de texte attend que la liste se ferme")
	# Les touches des autres papiers.
	for swap: Array in [["toggle_bag", "sac"], ["toggle_map", "carte"], ["toggle_journal", "carnet"], ["toggle_keys", "touches"]]:
		hud.open_places(here)
		t.check(shown.call() == ["liste"], "la liste seule")
		t.root.push_input(_press_of(swap[0]))
		t.check(shown.call() == [swap[1]], "%s : à sa place (%s)" % [swap[1], shown.call()])
		if swap[1] != "touches": # celle-là garde toutes les touches
			hud.open_places(here)
			t.check(shown.call() == ["liste"], "et la liste à la sienne (%s)" % [shown.call()])
		hud.close_everything()
		t.check(shown.call().is_empty() and not hud.is_panel_open(), "tout fermé")
	hud.open_places(here)
	hud.open_base_panel(hud.bases.keys()[0])
	t.check(shown.call() == ["base"], "la base")
	hud.open_places(here)
	t.check(shown.call() == ["liste"], "puis la liste")
	t.root.push_input(_press_of("pause"))
	t.check(shown.call().is_empty(), "Échap la ferme, sans ouvrir la pause (%s)" % [shown.call()])
	# Les lignes en haut à gauche : si le papier en couperait les mots, elles s'effacent.
	for i in 3:
		var other: BaseManager.BaseData = s._house(server, ServerPlayer.new(7, "Zoé", ""), s.SKY + s.FAR * (i + 2), "Maison %d" % i)
		other.guests = {server.get_player(WS.SERVER_PEER_ID).key: player.nickname}
		server._broadcast_base(other)
	var headless_size: Vector2i = t.root.size
	for size: Vector2i in [Vector2i(960, 540), Vector2i(1280, 720)]:
		t.root.size = size
		await t._frames(3)
		var said := hud.piste_text()
		var corner := hud.top_left.get_global_rect()
		hud.open_places(here)
		await t._frames(3)
		var over := hud.travel_panel.paper_rect().intersects(corner)
		var seen := []
		for i in 6:
			await t._frames(1)
			seen.append(hud.top_left.visible)
		t.check(hud.travel_panel.visible and not said.is_empty() and over == (size.x < 1000) and not seen.has(over),
			"%s, « %s » : %s (%s)" % [size, said, "cachées, sans clignoter" if over else "toujours là", seen])
		hud.travel_panel.close_panel()
		await t._frames(2)
		t.check(hud.top_left.visible, "%s, la liste fermée : de retour" % size)
	t.root.size = headless_size
	# Elle suit le monde.
	hud.open_places(here)
	var mill: BaseManager.BaseData = all[1]
	var guests := mill.guests
	mill.guests = {}
	server._broadcast_base(mill)
	await t._frames(2)
	t.check(shown.call().is_empty(), "plus aucun lieu ouvert : elle se ferme")
	mill.guests = guests
	server._broadcast_base(mill)
	hud.open_places(here)
	t.check(shown.call() == ["liste"], "de nouveau")
	server._set_block(here, Blocks.AIR)
	await t._frames(2)
	t.check(shown.call().is_empty(), "sa pierre s'en va : elle se ferme")
	server._set_block(here, Blocks.PASSAGE_STONE)
	hud.open_places(here)
	t._teleport(player, player.global_position + Vector3(20, 0, 0))
	await t._frames(1)
	t.check(shown.call().is_empty(), "poussé trop loin : elle se ferme")
	# Choisir est une demande.
	hud.open_places(here + Vector3i(0, 40, 0))
	t.check(shown.call().is_empty(), "pas de pierre là : rien ne s'ouvre")
	await t._settle_at(player, Vector3(here) + Vector3(2.5, 0.0, 0.5))
	hud.open_places(here)
	(hud.travel_panel.get_row(mill.id) as Button).pressed.emit()
	t.check(shown.call().is_empty() and player.global_position.distance_to(Vector3(mill.totem)) < 6.0, "un lieu choisi : elle se ferme, on y est")
	_leave()


func _test_bag() -> void:
	if not await _play():
		return
	var game: Node = t._game
	var hud: Hud = game.hud
	var bag := hud.bag_panel
	var server: GameServer = game.server
	var me := server.get_player(WS.SERVER_PEER_ID)
	var mother := server.waystone_keeper.state.mother
	var row := func() -> Array: return Array(bag.get_recipe_texts("passage_stone"))
	var mention := func(text: String) -> bool: return text in row.call()
	var button := func() -> Button: return bag.get_recipe_button("passage_stone", 1)
	var burn := func(lit: bool) -> void:
		mother.lit = lit
		game.receive_mother(mother.to_network(), "")
	var bench := Vector3i(game.local_player.global_position.floor()) + Vector3i(2, 0, 0)
	t.check(Recipes.find("passage_stone")["in"] == {Blocks.CUT_STONE: 8, Blocks.GLOWMOSS: 4, Blocks.GLASS: 2, Blocks.CLAY: 4, Blocks.LOG: 2} and Recipes.find("passage_stone")["n"] == 2, "de quoi en faire deux")
	t._set_inventory(Recipes.find("passage_stone")["in"])
	await t._frames(2)
	t.check(t._count_notifications("Pierre de passage") == 0, "la Mère dort : on ne la dit pas possible")
	hud.open_bag()
	await t._frames(2)
	t.check(mention.call("une fois la Pierre-Mère embrasée") and not mention.call(Recipes.STATION_NEAR[Recipes.STATION_BENCH]) and not button.call().visible, "le sac dit ce qu'elle attend, sans bouton (%s)" % [row.call()])
	server._set_block(bench, Blocks.WORKBENCH)
	await t._frames(40)
	t.check(mention.call("une fois la Pierre-Mère embrasée") and not button.call().visible and bag.is_station_ok(Recipes.STATION_BENCH), "à l'établi non plus")
	# Le même sac, resté ouvert.
	burn.call(true)
	await t._frames(40)
	t.check(not mention.call("une fois la Pierre-Mère embrasée") and button.call().visible and not button.call().disabled, "elle s'embrase : un bouton")
	burn.call(false)
	await t._frames(40)
	t.check(not button.call().visible, "la mention suit l'état du monde")
	burn.call(true)
	server._set_block(bench, Blocks.AIR)
	await t._frames(40)
	t.check(mention.call(Recipes.STATION_NEAR[Recipes.STATION_BENCH]) and not button.call().visible, "loin de l'établi : comme les autres")
	bag.close_bag()
	t._set_inventory({})
	t._set_inventory(Recipes.find("passage_stone")["in"])
	await t._frames(2)
	t.check(t._count_notifications("Nouvelle recette possible : Pierre de passage") == 1, "sans base, c'est le message des recettes qui l'annonce (%s)" % [hud.get_notification_texts()])
	server._set_block(bench, Blocks.WORKBENCH)
	hud.open_bag()
	await t._frames(2)
	button.call().pressed.emit()
	t.check(me.inventory.to_save() == {"waystone:passage_stone": 2} and me.journal.has(Journal.SAVOIR_FAIRE, "waystone:passage_stone"), "deux pierres d'un coup, et le carnet le note (%s)" % me.inventory.to_save())
	server._set_block(bench, Blocks.AIR)
	_leave()


# --- Ce que le jeu en dit --------------------------------------------------------------------

func _test_said() -> void:
	if not await _play():
		return
	var game: Node = t._game
	var hud: Hud = game.hud
	var server: GameServer = game.server
	var me := server.get_player(WS.SERVER_PEER_ID)
	var news := KeyLabels.fill(Hud.PASSAGE_NEWS)
	# La carte de texte qui l'annonce : à venir, dans la file, ou à l'écran.
	var card := PackedStringArray([Hud.PASSAGE_NEWS_TITLE, news])
	var said := func() -> int:
		var h: Hud = t._game.hud
		return h._notes_after_card.filter(func(note: Array) -> bool: return note[0] == news).size() + h.queued_text_cards().count(card) + int(h.text_card() == card)
	# Jusqu'à ce qu'elle se lise : vrai si elle vient, et sans aucun message.
	var read := func() -> bool:
		var start := Time.get_ticks_msec()
		while t._game.hud.text_card() != card and Time.get_ticks_msec() - start < 15000:
			await t.process_frame
		return t._game.hud.text_card() == card and t._count_notifications(news) == 0
	t.check(game.world_rules.waystones_enabled() and said.call() == 0 and hud.passage_piste().is_empty(), "la Mère dort : rien")
	var mother := server.waystone_keeper.state.mother
	mother.lit = true
	game.receive_mother(mother.to_network(), "")
	t.check(said.call() == 0, "elle s'embrase, il n'a pas de base : rien")
	server._broadcast_base(s._house(server, me, s.SKY))
	t.check(said.call() == 1 and hud.passage_piste().is_empty(), "sa première base : l'annonce")
	t.check(await read.call(), "sur une carte de texte, que nul message ne presse (%s)" % [hud.text_card()])
	server.travel_keeper.player_sampled(me)
	t.check(me.passages_told == 1, "le serveur le retient")
	t._set_inventory(Recipes.find("passage_stone")["in"])
	server._broadcast_base(s._house(server, me, s.SKY + s.FAR, "La tour"))
	await t._frames(2)
	t.check(said.call() == 1 and t._count_notifications("Pierre de passage") == 0, "une fois, et elle vaut pour la recette")
	t.check(hud.passage_piste()["text"] == Hud.PASSAGE_CRAFT and hud.current_piste() == hud._guide_piste() and not hud.current_piste().is_empty(), "deux bases : une piste, après les conseils du début")
	server.travel_keeper.player_sampled(me)
	t.check(me.passages_told == 1, "elle ne s'est pas montrée : le serveur ne la croit pas dite")
	# Le même monde, une partie plus tard : elle brûle déjà, et rien ne lui a été dit.
	server.save.store_waystones(server.waystone_keeper.state.to_save())
	me.passages_told = 0
	t._stop_game()
	if not await _play(true):
		return
	game = t._game
	hud = game.hud
	server = game.server
	me = server.get_player(WS.SERVER_PEER_ID)
	t.check(game.waystones.mother.lit and game.passages.told_at_entry == 0 and said.call() == 1, "la Mère brûle quand il arrive : l'annonce aussi (%d)" % said.call())
	t.check(await read.call(), "sur une carte, une fois le pays là")
	# Tous les conseils du début sont faits : celle-ci vient quand même.
	game.journal.pistes_done = true
	server.handle_pistes_done(WS.SERVER_PEER_ID)
	hud.pistes_shown = true
	var homes: Array = server.bases.bases.values()
	t._set_inventory({})
	await t._wait_day_line()
	t.check(hud._piste_key == "waystone:piste.passage_stone" and Journal.piste_recipe(hud.current_piste()) == "passage_stone", "conseils finis : à l'établi (« %s »)" % hud._piste_key)
	hud.open_bag()
	t.check(hud.bag_panel.wanted == "passage_stone" and hud.bag_panel.recipe_order()[0]["key"] == "passage_stone", "et le sac la met en tête")
	hud.bag_panel.close_bag()
	var steps := []
	var step := func() -> void:
		await t._wait_day_line()
		steps.append(hud._piste.get("text", ""))
	t._set_inventory({Blocks.PASSAGE_STONE: 2})
	await step.call()
	s._put_stone(server, homes[0])
	t._set_inventory({Blocks.PASSAGE_STONE: 1})
	await step.call()
	t.check(steps == [Hud.PASSAGE_FIRST, Hud.PASSAGE_SECOND], "la poser, puis l'autre (%s)" % [steps])
	# Une base de moins : la piste s'en va, sans être barrée.
	var struck := [false]
	var watch := func() -> void: struck[0] = struck[0] or hud.is_piste_finishing()
	t.process_frame.connect(watch)
	var tower: BaseManager.BaseData = homes[1]
	game.receive_base_removed(tower.id)
	await t._frames(5)
	t.check(hud.current_piste().is_empty() and hud._piste_key.is_empty() and not struck[0], "plus qu'une base : elle s'en va, sans être barrée")
	server._broadcast_base(tower)
	await t._wait_day_line()
	t.check(hud._piste.get("text", "") == Hud.PASSAGE_SECOND and not struck[0], "elle revient")
	s._put_stone(server, tower)
	t._set_inventory({})
	await t._frames(3)
	t.check(struck[0] and hud.current_piste().is_empty(), "la seconde est posée : faite, et barrée")
	t.process_frame.disconnect(watch)
	# La partie suivante n'en dit plus rien, même les pierres reprises.
	for home: BaseManager.BaseData in homes:
		server._set_block(home.totem + s.BESIDE, Blocks.AIR)
	server.travel_keeper.player_sampled(me)
	t.check(me.passages_told == 2, "le serveur sait que c'est dit")
	t._stop_game()
	if not await _play(true):
		return
	game = t._game
	game.journal.pistes_done = true
	t.check(game.passages.told_at_entry == 2 and game.passages.worth() == 2 and said.call() == 0 and game.hud.current_piste().is_empty(), "une autre partie : plus un mot")
	_leave()


# --- Passer ----------------------------------------------------------------------------------

func _test_look() -> void:
	if not await _play():
		return
	var game: Node = t._game
	var server: GameServer = game.server
	var player: Player = game.local_player
	var me := server.get_player(WS.SERVER_PEER_ID)
	var waited := [0]
	server.travel_keeper.clock = func() -> int:
		waited[0] += 10000
		return Time.get_ticks_msec() + waited[0]
	var here: Vector3i = (await _three_houses())[0]
	var tower: BaseManager.BaseData = s._house(server, me, s.SKY + s.FAR * 2, "La tour")
	var there: Vector3i = s._put_stone(server, tower)
	server._broadcast_base(tower)
	var place := func(id: int) -> Dictionary: return player.passages.base_places(here).filter(func(e: Dictionary) -> bool: return e["id"] == id)[0]
	var cabin: BaseManager.BaseData = server.bases.get_base(player.base_at(here.x, here.z)["id"])
	# Écart entre le regard et l'eau de la pierre `stone`, en degrés.
	var off := func(stone: Vector3i) -> float:
		var way := Vector3(stone) + Blocks.light_place(Blocks.PASSAGE_STONE) - player.camera.global_position
		return rad_to_deg((-player.camera.global_basis.z).angle_to(way))
	var turn := func() -> void:
		me.waits_ashore = false
		player.rotation.y = 1.0
		player.head.rotation.x = 0.25
	var kept := func() -> bool: return is_equal_approx(player.rotation.y, 1.0) and is_equal_approx(player.head.rotation.x, 0.25)
	turn.call()
	player.travel(here, place.call(tower.id))
	t.check(player.landing == there and player.global_position.distance_to(Vector3(there)) < 3.0 and off.call(there) < 0.5, "arrivé, il regarde l'eau d'où il vient (%.1f°)" % off.call(there))
	turn.call()
	player.teleport(player.global_position)
	t.check(player.landing == null and kept.call(), "reposé là par autre chose qu'un passage : le regard gardé")
	# H, vers une maison où il y a une pierre : son regard ne change pas.
	me.home_base = cabin.id
	turn.call()
	player.go_home()
	t.check(player.landing == null and player.global_position.distance_to(Vector3(cabin.totem)) < 3.0 and kept.call(), "H : le regard gardé")
	# Un refus : il ne bouge pas ; et ce qu'il demandait ne compte plus au retour suivant.
	t._teleport(player, Vector3(there) + Vector3(1.5, 0.0, 0.5))
	turn.call()
	s._wall_in(server.world, here)
	var before := player.global_position
	player.travel(there, player.passages.base_places(there).filter(func(e: Dictionary) -> bool: return e["id"] == cabin.id)[0])
	t.check(player.landing == null and player.global_position == before and kept.call(), "un refus : rien ne bouge")
	player.go_home()
	t.check(player.landing == null and player.global_position != before and kept.call(), "H ensuite : gardé aussi")
	# Un second appui que le serveur tait, puis un évanouissement : on se réveille chez soi, tout
	# près de cette même pierre, et ce n'est pas elle qui y a mené.
	s._wall_in(server.world, here, Blocks.AIR)
	t._teleport(player, Vector3(there) + Vector3(1.5, 0.0, 0.5))
	me.waits_ashore = true
	player.travel(there, player.passages.base_places(there).filter(func(e: Dictionary) -> bool: return e["id"] == cabin.id)[0])
	t.check(player._asked_travel == here and player.landing == null, "tu : la demande reste sans réponse")
	turn.call()
	server._send_home(me)
	game.receive_fainted(me.position, cabin.name, before, 0, Vector3.ZERO)
	t.check(player.global_position.distance_to(Vector3(here)) < 3.0 and player.landing == null and kept.call(), "évanoui, réveillé à côté d'elle : ni voile de passage, ni regard tourné (%s)" % [player.landing])
	_leave()


## Une pierre de passage mène au moulin : ce qui disait où l'on était s'en va avec l'endroit, et
## la contrée où l'on arrive, que le voile vient de montrer, ne se redit pas à qui la connaît.
func _test_place_words() -> void:
	if not await _play():
		return
	var game: Node = t._game
	var hud: Hud = game.hud
	var player: Player = game.local_player
	var ground := player.global_position
	var said := func(part: String) -> bool:
		return Array(hud.get_notification_texts()).any(func(text: String) -> bool: return part in text) \
			and hud._notifications.get_children().any(func(l: Label) -> bool: return part in l.text and not l.is_queued_for_deletion())
	# Assez longtemps dans la même contrée pour qu'elle s'annonce, ou non.
	var stay := func() -> void:
		for i in ceili(WS.BIOME_ANNOUNCE_DELAY / WS.BIOME_CHECK_INTERVAL) + 2:
			hud._update_biome(WS.BIOME_CHECK_INTERVAL)
	hud.set_process(false)
	hud.clear_notifications()
	var here: String = game.world.region_at(ground)
	hud._biome_announced = -1
	stay.call()
	t.check(said.call("on y trouve"), "à pied : la contrée s'annonce (%s)" % [hud.get_notification_texts()])
	game.journal.note(Journal.CONTREES, here, {})
	hud.notify("Autre chose.")
	player.landing = Vector3i(ground.floor()) # comme après un passage (Player.teleport)
	game.receive_teleport(ground, 0, Vector3.ZERO)
	t.check(player.landing == null and said.call("on y trouve"), "replacé par autre chose qu'un passage : rien ne s'en va")
	player._asked_travel = Vector3i(ground.floor())
	game.receive_teleport(ground, 0, Vector3.ZERO)
	t.check(player.landing != null and not said.call("on y trouve") and said.call("Autre chose."), "un passage : les mots de l'endroit d'avant s'en vont, eux seuls")
	player.waiting_for_terrain = false
	hud._biome_announced = -1
	stay.call()
	t.check(not said.call("on y trouve") and hud._biome_announced >= 0, "une contrée du carnet ne se redit pas à l'arrivée")
	hud._biome_announced = -1
	stay.call()
	t.check(said.call("on y trouve"), "la fois d'après, à pied, comme avant")
	hud.clear_notifications()
	game.journal.entries[Journal.CONTREES].erase(here)
	player._asked_travel = Vector3i(ground.floor())
	game.receive_teleport(ground, 0, Vector3.ZERO)
	player.waiting_for_terrain = false
	hud._biome_announced = -1
	stay.call()
	t.check(said.call("on y trouve"), "une contrée nouvelle s'annonce, même au bout d'un passage")
	hud.set_process(true)
	_leave()


## Une vraie partie : deux bases sur le sol du pays, une pierre dans chacune, aller et retour.
func _test_play(relief := true) -> void:
	VisualSettings.relief()
	var keep := VisualSettings._relief
	VisualSettings._relief = relief and keep
	await _play_there_and_back()
	VisualSettings._relief = keep


func _play_there_and_back() -> void:
	if not await _play():
		return
	var game: Node = t._game
	var server: GameServer = game.server
	var world: World = game.world
	var player: Player = game.local_player
	var me := server.get_player(WS.SERVER_PEER_ID)
	t.check(game.get_node_or_null("PassageTrial") == null, "partie ordinaire : pas d'essai")
	var bed: Object = load("res://tests/bed_tests.gd")
	var stones: Array[Vector3i] = []
	t._set_inventory({Blocks.PASSAGE_STONE: 3})
	for site: Array in [["Le bas", Vector3(60, 0, 0)], ["Le haut", Vector3(-60, 0, 0)]]:
		var flat: Variant = bed._spot(world, server.spawn_point + site[1], bed._flat)
		if flat == null:
			t.check(false, "une place plate")
			return
		var cell: Vector3i = flat
		await t._settle_at(player, Vector3(cell) + Vector3(-1.5, 0.3, 0.5))
		t.check(server.handle_place(1, cell + Vector3i(0, 0, -1), Blocks.TOTEM) == "", "%s : une base" % site[0])
		var base := server.bases.base_at(cell.x, cell.z)
		base.name = site[0]
		server._broadcast_base(base)
		t.check(player.placement_refusal(Blocks.PASSAGE_STONE, cell) == "" and server.handle_place(1, cell, Blocks.PASSAGE_STONE) == "", "%s : sa pierre" % site[0])
		stones.append(cell)
		await t._relief_settled()
		var said := "Une pierre de passage est déjà là : une par base suffit."
		t.check(player.placement_refusal(Blocks.PASSAGE_STONE, cell + Vector3i.UP) == said and GameServer.refusal_text(server.handle_place(1, cell + Vector3i.UP, Blocks.PASSAGE_STONE)) == said, "%s : pas une de plus" % site[0])
	t.check(me.inventory.get_count(Blocks.PASSAGE_STONE) == 1, "deux posées")
	t.check(game.hud.map_view.linked_bases().size() == 2, "la carte leur met une coupe à toutes les deux")
	# Le voile comme avec un écran : l'aide, E, les mots du voile et les barques se suivent.
	game._settled = true
	game.veils = true
	var boats: PassageBoats = game.passage_boats
	var since := Time.get_ticks_msec() # la seconde posée, sa barque arrive, puis l'attend
	while not is_nan(boats._basins[stones[1]].trip) and Time.get_ticks_msec() - since < 10000:
		await t.process_frame
	for i in 3:
		var from := stones[1 - i % 2]
		var to := stones[i % 2]
		t._look_toward(player, Vector3(from) + Vector3(0.5, 0.6, 0.5))
		await t._frames(3)
		var where: String = ["Le bas", "Le haut"][i % 2]
		t.check(player.targeted_passage() == from and game.hud.hint() == [Hud._gesture(["interact"], "rejoindre « %s »" % where)], "devant elle : « %s »" % game.hud.hint_text())
		t.check(boats.shown(from) == {"afloat": 1, "sails": 1, "ashore": 0}, "une barque l'attend, sa voile levée")
		t.root.push_input(_press_of("interact"))
		t.check(player.waiting_for_terrain and player.landing == to and me.waits_ashore, "E : il est déjà parti pour « %s »" % where)
		game._update_arrival(0.0)
		t.check(game.hud.veil.up and player.veiled and game.hud.loading.text == "Vers « %s »…" % where, "le voile est là : « %s »" % game.hud.loading.text)
		var start := Time.get_ticks_msec()
		while (player.waiting_for_terrain or me.waits_ashore or game.hud.veil.up) and Time.get_ticks_msec() - start < 30000:
			await t.physics_frame
		t.check(not game.hud.veil.up and player.landing == null and boats._basins[to].trip < WS.PASSAGE_BOAT_SECONDS and not boats._basins[to].leaves,
			"il se lève, et la barque de cette pierre accoste")
		await t._relief_settled()
		await t._frames(int(WS.MOVE_REST * Engine.physics_ticks_per_second) + 10)
		var away := player.global_position - Vector3(to) - Vector3(0.5, 0.0, 0.5)
		t.check(player.is_on_floor() and Vector2(away.x, away.z).length() < 1.6 and absf(away.y) < 1.0 and player._has_room(player.global_position), "debout à côté d'elle (%s)" % away)
		t.check(me.position.distance_to(player.global_position) < 0.5 and not me.waits_ashore, "le serveur l'y voit")
		t.check(player.targeted_passage() == to, "et il l'a sous les yeux")
	t.check(me.journal.has(Journal.SAVOIR_FAIRE, Journal.PASS_STONE), "le carnet s'en souvient")
	_leave()


## --essai-passages : un monde à lui, où les pierres de passage se font tout de suite.
func _test_trial() -> void:
	var session := Asked.new()
	var other := PackedStringArray(["--essai-filon", "--essai-passage"])
	t.check(not PassageTrial.launch(session, other) and PassageTrial.number == 0 and session.world == "", "sans l'option : rien")
	t.check(PassageTrial.launch(session, PackedStringArray(["--essai-passages=1234"])) and session.asked_seed == 1234
		and session.world == PassageTrial.WORLD_NAME % PassageTrial.number and not WorldSave.exists(session.world), "un monde neuf, de cette graine (%s)" % session.world)
	var main_script: GDScript = load("res://scenes/main.gd")
	t.check(main_script.last_world(PackedStringArray([session.world, "Ailleurs"])) == "Ailleurs", "jamais proposé à la place du sien")
	t.check(session.kept == session.get_nickname(), "son pseudo tiré au hasard s'écrit : ce monde restera le sien (« %s »)" % session.kept)
	t.check(not PassageTrial.launch(session, PackedStringArray([PassageTrial.OPTION])), "revenu au menu, on y reste")
	PassageTrial._launched = false
	t.check(PassageTrial.launch(session, PackedStringArray([PassageTrial.OPTION])) and session.asked_seed == null, "sans graine : au hasard")
	PassageTrial._launched = false
	var veins := Asked.new()
	t.check(VeinTrial.launch(veins, PackedStringArray([VeinTrial.OPTION])) and veins.kept == veins.get_nickname(), "l'essai du filon l'écrit aussi")
	VeinTrial._launched = false
	VeinTrial.number = 0
	if not await _play():
		return
	var game: Node = t._game
	var server: GameServer = game.server
	await t._frames(3)
	var saved: Variant = server.save.load_waystones()
	t.check(saved is Dictionary and saved["mother"]["lit"] and server.world.get_block(server.waystone_keeper.state.mother.heart()) == Blocks.MOTHER_LIT, "la Pierre-Mère brûle, et c'est écrit")
	var recipe := Recipes.find("passage_stone")
	t.check(Recipes.refusal(game.inventory, recipe, 1, true, Recipes.need_of(recipe, server.rules(), game.waystones)) == "", "de quoi faire deux pierres, tout de suite")
	server._set_block(Vector3i(game.local_player.global_position.floor()) + Vector3i(2, 0, 0), Blocks.TOTEM)
	game.hud.open_bag()
	t.check(game.hud.bag_panel.recipe_order()[0]["key"] == "passage_stone", "près d'un totem, elle est en haut du sac, avant les planches")
	game.hud.close_everything()
	var planks := Recipes.find("planks")
	t.check(server.handle_craft(WS.SERVER_PEER_ID, "planks", WS.CRAFT_BATCH_BUTTON) == "" and Recipes.refusal(game.inventory, recipe, 1, true, Recipes.need_of(recipe, server.rules(), game.waystones)) == "", "des planches, %d fois %d tronc : il reste de quoi faire les pierres" % [WS.CRAFT_BATCH_BUTTON, planks["in"][Blocks.LOG]])
	var told := PackedStringArray([PassageTrial.TITLE, KeyLabels.fill(PassageTrial.NOTICE)])
	t.check(game.hud.queued_text_cards().has(told) or game.hud.text_card() == told, "par quoi commencer, sur une carte : « %s »" % told[1])
	t.check(not server.get_player(WS.SERVER_PEER_ID).journal.has(Journal.SAVOIR_FAIRE, Journal.RELIGHT_STONE), "ce n'est pas lui qui les a rallumées")
	_leave()
	t.check(PassageTrial.number == 0, "la partie finie, l'essai aussi")


## Ce que l'essai demande à la session, sans rien ouvrir.
class Asked extends RefCounted:
	var world := ""
	var asked_seed: Variant = null
	var kept := "" # le pseudo écrit

	func get_nickname() -> String:
		return "Voyageur 296"

	func set_nickname(text: String) -> bool:
		kept = text
		return true

	func start_solo(world_name: String, seed_value: Variant) -> Error:
		world = world_name
		asked_seed = seed_value
		return OK
