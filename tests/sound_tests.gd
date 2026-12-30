extends RefCounted
## Tests du son (jalon 12, client/sound/), appelés par tests/run_tests.gd dont ils emploient
## les outils (`t`). Sans écran, le jeu tient un journal (SoundField.heard) au lieu de jouer :
## c'est lui qu'on lit. --only=son :.

const MINE := 1

var t: Object
var trees: Object


func _init(tests: Object) -> void:
	t = tests
	trees = load("res://tests/tree_tests.gd").new(tests)


func run() -> void:
	t._test("son : le catalogue, sans avertissement, et une matière pour chaque bloc", _test_catalog)
	t._test("son : ce qui se calcule est propre, sans trou, sans saut, toujours pareil", _test_synth)
	t._test("son : ce qui est gardé se relit, et se refait s'il est abîmé", _test_cache)
	t._test("son : les volumes, du profil aux bus", _test_settings)
	t._test("son : rien hors de client/, rien dans les règles", _test_borders)
	await t._test_async("son : au premier lancement, le jeu avance et se ferme pendant le calcul ; la fenêtre revenue, il s'entend", _test_launch)
	t._test("son : l'air de chaque contrée, le jour, la nuit, dessous", _test_air)
	t._test("son : la voix d'une bête, jamais un cri", _test_beasts)
	t._test("son : le pas du géant de mousse, un par pied posé, jamais deux", _test_giant)
	t._test("son : le géant de mousse, grave et doux, il ne fait pas sursauter", _test_giant_soft)
	t._test("son : les pierres chantent de plus en plus", _test_stones)
	t._test("son : prendre, poser, une couronne qui part, un refus", _test_blocks)
	await t._test_async("son : l'écran « Son », au clavier et à la souris", _test_panel)
	await t._test_async("son, en partie : marcher, nager, bâtir, abattre, rallumer", _test_play)


func _key(k: String) -> String:
	return SoundCatalog.PREFIX + k


func _test_catalog() -> void:
	var c := SoundCatalog.shared()
	t.check(c.warnings.is_empty(), "aucun avertissement (%s)" % [c.warnings])
	for id in Blocks.COUNT:
		if Blocks.is_solid(id):
			for what: String in ["step.", "place.", "break."]:
				t.check(c.has(_key(what + Blocks.sound_of(id))), "%s : %s%s" % [Blocks.get_display_name(id), what, Blocks.sound_of(id)])
	for key: String in c.sounds:
		var def: Dictionary = c.sounds[key]
		t.check(def["peak"] <= 0.0 and not (def["title"] as String).is_empty(), "%s a un nom et un niveau" % key)
		t.check(def["loop"] > 0.0 or not key.begins_with(_key("step.")) or def["variants"] >= 4, "%s : assez de variantes pour ne pas lasser" % key)
	var wood := Blocks.sound_of(Blocks.PLANKS)
	t.check(wood == "wood" and Blocks.sound_of(Blocks.UNKNOWN) == Blocks.SOUND_NEUTRAL, "planches : bois ; bloc inconnu : neutre")


func _test_synth() -> void:
	SoundSynth.prepare()
	var c := SoundCatalog.shared()
	for key: String in ["step.grass", "break.stone", "tree.chop", "ui.click", "voice.happy", "bed.fire"]:
		var def: Dictionary = c.sounds[_key(key)]
		var s := SoundSynth.render(def, _key(key), 0)
		var top := 0.0
		var ok := true
		for x in s:
			ok = ok and is_finite(x)
			top = maxf(top, absf(x))
		t.check(ok and top > 0.5 and top <= 1.0, "%s : ni trou ni saturation (%.2f)" % [key, top])
		if def["loop"] > 0.0:
			var jump := absf(s[0] - s[s.size() - 1])
			var most := 0.0
			for i in range(1, 4000):
				most = maxf(most, absf(s[i] - s[i - 1]))
			t.check(jump <= most * 1.5 + 0.02, "%s : la boucle se referme sans claquer (%.3f)" % [key, jump])
		else:
			t.check(absf(s[0]) < 0.05 and absf(s[s.size() - 1]) < 0.02, "%s : commence et finit dans le silence" % key)
		if s.size() < 60000:
			t.check(SoundSynth.render(def, _key(key), 0) == s and (def["variants"] < 2 or SoundSynth.render(def, _key(key), 1) != s),
				"%s : le même à chaque calcul, une autre variante est autre" % key)
	var two := SoundSynth.to_bytes(PackedFloat32Array([0.0, 0.5, 1.0, -1.0]), true)
	t.check(two.size() == 16 and two.decode_s16(2) == 32767 and two.decode_s16(4) == 16384, "une boucle étalée : l'oreille droite en est à la moitié")


func _test_cache() -> void:
	var sounds := {"waystone:a": [PackedByteArray([1, 2, 3, 4])]}
	var sign := SoundBank.signature()
	var data := SoundBank.encode(sounds, sign)
	t.check(SoundBank.decode(data, sign) == sounds, "relu tel quel")
	var other := sign.duplicate()
	other[0] ^= 1
	t.check(SoundBank.decode(data, other).is_empty(), "d'autres recettes : à refaire")
	for cut: int in [0, 10, 64, data.size() - 3]:
		t.check(SoundBank.decode(data.slice(0, cut), sign).is_empty(), "coupé à %d : à refaire" % cut)
	data[data.size() - 1] ^= 4
	t.check(SoundBank.decode(data, sign).is_empty(), "un octet changé : à refaire")


func _test_settings() -> void:
	t.check(SoundSettings.mode() == SoundSettings.Mode.JOURNAL and SoundBank.pick(_key("ui.click")) == null, "sans écran : un journal, rien de calculé")
	t.check(SoundSettings.gain(0) == 0.0 and SoundSettings.gain(100) == 1.0 and SoundSettings.gain(50) == 0.25, "du silence au plein, en douceur")
	for bad: Array in [["general", 300, 100], ["general", -5, 0], ["effets", "fort", 100], ["effets", NAN, 100], ["muet", 3, false], ["mono", true, true]]:
		t.check(SoundSettings.clean(bad[0], bad[1]) == bad[2], "%s = %s se lit %s" % bad)
	SoundMixer.ensure()
	SoundMixer.ensure()
	var buses := range(AudioServer.bus_count).map(func(i: int) -> StringName: return AudioServer.get_bus_name(i))
	t.check(buses.count(&"Monde") == 1, "les bus ne se créent qu'une fois (%s)" % [buses])
	for key: String in SoundMixer.BUS:
		var i := AudioServer.get_bus_index(SoundMixer.BUS[key])
		t.check(i > 0 and AudioServer.get_bus_send(i) == (&"Master" if key == "interface" else &"Monde"), "%s a son bus" % key)
	SoundSettings.set_value("betes", 50, false)
	t.check(absf(AudioServer.get_bus_volume_linear(AudioServer.get_bus_index("Betes")) - 0.25) < 0.01, "un volume s'entend tout de suite")
	SoundSettings.set_value("muet", true, false)
	t.check(AudioServer.is_bus_mute(0), "tout se coupe")
	SoundSettings.forget()
	SoundMixer.apply()
	SoundMixer.set_away(true)
	t.check(AudioServer.is_bus_mute(0), "fenêtre derrière une autre : silence")
	SoundMixer.set_away(false)
	t.check(not AudioServer.is_bus_mute(0), "revenue devant : le son revient")
	SoundMixer.follow_water(true, 10.0)
	t.check(AudioServer.is_bus_effect_enabled(AudioServer.get_bus_index("Monde"), 0) and SoundMixer._low.cutoff_hz < 1000.0, "sous l'eau : étouffé")
	SoundMixer.follow_water(false, 10.0)
	t.check(not AudioServer.is_bus_effect_enabled(AudioServer.get_bus_index("Monde"), 0), "dehors : le filtre ne coûte plus rien")


func _test_borders() -> void:
	var words := ["AudioStream", "AudioServer", "SoundField", "SoundBank", "SoundKeeper", "SoundMixer", "GameSounds"]
	for dir: String in ["core", "server", "world", "vehicles"]:
		for path: String in _scripts("res://" + dir):
			var text := FileAccess.get_file_as_string(path)
			t.check(not words.any(func(w: String) -> bool: return text.contains(w)), "%s ne connaît pas le son" % path)


## Un vrai programme, qui calcule ses sons (tests/sound_peer.gd) : rien de gardé dans son
## dossier de données, à lui.
func _test_launch() -> void:
	const PATIENCE := 40.0
	var mine := "sons-%d" % OS.get_process_id()
	var said := OS.get_user_data_dir().path_join("essai_sons.log")
	DirAccess.make_dir_recursive_absolute(OS.get_user_data_dir())
	var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"),
		"--log-file", said, "-s", "tests/sound_peer.gd", "--", "--son=oui", "--donnees=" + mine])
	var start := Time.get_ticks_msec()
	while OS.is_process_running(pid) and Time.get_ticks_msec() - start < PATIENCE * 1000.0:
		await t.create_timer(0.1).timeout
	var closed := not OS.is_process_running(pid)
	var code := OS.get_process_exit_code(pid) if closed else -1
	if not closed:
		OS.kill(pid)
	var text := FileAccess.get_file_as_string(said)
	t.check(text.contains("SONS : il se ferme"), "il va jusqu'au bout (%s)" % text.right(600))
	t.check(closed and code == 0, "et se ferme, le calcul en cours (%s, code %d) : %s" % ["fermé" if closed else "encore là, arrêté de force", code, text.right(600)])
	DirAccess.remove_absolute(said)
	t._remove_dir(OS.get_data_dir().path_join(t.DATA_DIR).path_join(mine))


func _scripts(dir: String) -> Array[String]:
	var out: Array[String] = []
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		out.append_array(_scripts(dir.path_join(d)))
	return out


func _test_air() -> void:
	for region: String in Ambience.AIR:
		for wind: float in [0.0, 1.0]:
			var day := Ambience.air_levels(region, wind, 0.0, false, false)
			t.check(day.size() == Ambience.BEDS.size() and day.all(func(x: float) -> bool: return x >= 0.0 and x <= 1.0) and day.max() > 0.0, "%s : il y a de l'air" % region)
			t.check(day[4] == 0.0, "%s : les insectes attendent la nuit" % region)
			t.check(Ambience.air_levels(region, wind, 0.0, false, true).max() == 0.0, "%s : dessous, rien du dehors" % region)
			t.check(Ambience.air_levels(region, wind, 0.0, true, false).max() < day.max(), "%s : moins fort sous un toit" % region)
	t.check(Ambience.air_levels("plains", 0.0, 1.0, false, false)[4] > 0.5, "la nuit, la plaine chante")
	t.check(Ambience.air_levels("forest", 1.0, 0.0, false, false)[0] > Ambience.air_levels("forest", 0.0, 0.0, false, false)[0], "plus de vent, plus de feuilles")
	var names := func(row: Array) -> Array: return row.map(func(v: Array) -> String: return v[0])
	t.check("air.owl" in names.call(Ambience.visits_for("forest", 1.0, false)) and not "air.owl" in names.call(Ambience.visits_for("forest", 0.0, false)), "la chouette, la nuit seulement")
	t.check(not "air.bird_a" in names.call(Ambience.visits_for("forest", 1.0, false)), "les oiseaux dorment la nuit")
	t.check("air.drip" in names.call(Ambience.visits_for("forest", 0.0, true)) and not "air.bird_a" in names.call(Ambience.visits_for("forest", 0.0, true)), "sous terre : des gouttes, pas d'oiseau")
	for v: Array in Ambience.VISITS:
		t.check(SoundCatalog.shared().has(_key(v[0])), "%s existe" % v[0])
		for where: String in v[1]:
			t.check(Ambience.AIR.has(where), "%s : une contrée connue" % where)
	for key in Ambience.BEDS + (["under", "cave", "shore", "lap", "fire", "raft"] as Array[String]):
		t.check(SoundCatalog.shared().sounds[_key("bed." + key)]["loop"] > 0.0, "%s est une nappe" % key)


func _test_beasts() -> void:
	for key: String in Animals.registry():
		var def: Dictionary = Animals.registry()[key]
		t.check(SoundCatalog.shared().has(def["voice"]) and SoundCatalog.shared().has(def["rustle"]), "%s a sa voix et son froissement" % key)
		var start := BeastVoices.on_change(def, AnimalBrain.Activity.STARTLE)
		t.check(start == def["rustle"] and start.begins_with(_key("rustle.")), "%s effrayée : elle froisse l'herbe, elle ne crie pas" % key)
	var deer: Dictionary = Animals.registry()["waystone:moss_deer"]
	for a: AnimalBrain.Activity in [AnimalBrain.Activity.STARTLE, AnimalBrain.Activity.RUN, AnimalBrain.Activity.LIE]:
		t.check(not BeastVoices.may_call(deer, a, 0.5), "elle n'appelle ni en fuyant, ni en dormant")
	t.check(BeastVoices.may_call(deer, AnimalBrain.Activity.GRAZE, 0.5) and not BeastVoices.may_call(deer, AnimalBrain.Activity.GRAZE, 0.0), "un cerf appelle le jour, pas la nuit")
	t.check(BeastVoices.on_change({}, AnimalBrain.Activity.HAPPY) == _key("voice.happy"), "contente, cela s'entend")


## Ce que l'on entend d'une marche, image par image : [clé, place, heure]. `change` la refait
## à chaque image, comme un message du serveur.
func _listen(g: GiantSounds, walk: GiantWalk, from: float, to: float, change := Callable()) -> Array:
	var out := []
	for k in ceili((to - from) / 0.05):
		var clock := from + k * 0.05
		g.follow(change.call(walk, clock) if change.is_valid() else walk, clock)
		for h: Array in g.field.heard:
			out.append([h[0], h[1], clock])
		g.field.heard.clear()
		g.field._recent.clear() # un pas dit deux fois ne se cache pas là
	return out


func _only(heard: Array, what: String) -> Array:
	return heard.filter(func(h: Array) -> bool: return h[0] == _key("giant." + what))


func _giant_ear() -> GiantSounds:
	var g := GiantSounds.new()
	g.field = SoundField.new()
	return g


func _drop_ear(g: GiantSounds) -> void:
	g.field.free()
	g.free()


func _test_giant() -> void:
	var line := PackedVector3Array()
	for i in 9:
		line.append(Vector3(600, 70, 600 - 6 * i))
	var walk := GiantWalk.make(line, 100.0, {4: 20.0}, {6: 5.0}) # un arrêt, un pied qu'il garde en l'air
	var g := _giant_ear()
	var all := _listen(g, walk, 99.0, 100.0 + walk.duration + 20.0)
	var steps := _only(all, "step")
	t.check(steps.size() == walk.steps() and _only(all, "leaves").size() == steps.size(), "un pas à chaque pied posé, des feuilles à chaque pas (%d pour %d)" % [steps.size(), walk.steps()])
	for i in steps.size():
		var on := false
		for f: Dictionary in walk.feet(walk.moment(steps[i][2])):
			on = on or f["pos"] == steps[i][1] and f["air"] < 0.001
		var before := true
		for f: Dictionary in walk.feet(walk.moment(steps[i][2] - 0.1)):
			before = before and f["pos"] != steps[i][1]
		t.check(on and before and steps[i][1] == walk.spot(i + 2), "pas %d : là où le pied se pose, à l'instant où il se pose" % (i + 1))
	var order := all.filter(func(h: Array) -> bool: return h[0] != _key("giant.leaves")).map(func(h: Array) -> String: return h[0].get_slice(".", 1))
	t.check(order == ["step", "step", "step", "bow", "step", "step", "step", "step", "sit"], "il s'arrête et se penche, repart, s'assied (%s)" % [order])
	t.check(all.all(func(h: Array) -> bool: return h[0].begins_with(_key("giant."))), "jamais une voix")
	# Sa marche refaite à chaque image, plus longue, avec un arrêt de plus : aucun pas n'y gagne.
	_drop_ear(g)
	g = _giant_ear()
	var longer := func(w: GiantWalk, clock: float) -> GiantWalk:
		var now := GiantWalk.from_network(w.to_network())
		if clock > 117.0:
			now.halts[4] = 20.0
		if clock < 130.0:
			now.points = now.points.slice(0, 7)
		now.count()
		return now
	var again := _listen(g, GiantWalk.make(line, 100.0, {}, {6: 5.0}), 99.0, 100.0 + walk.duration + 20.0, longer)
	t.check(again == all, "sa marche change à chaque image : les mêmes sons, aux mêmes instants (%d, %d)" % [again.size(), all.size()])
	# Le pas qu'il reprend : ce pied ne s'entend pas se reposer là d'où il vient.
	_drop_ear(g)
	g = _giant_ear()
	var back := GiantWalk.make(line, 100.0, {3: 12.0}, {}, 0, {3: Vector3(0.4, GiantWalk.TURNS, 0.0)})
	order = _listen(g, back, 99.0, 100.0 + back.duration + 20.0).filter(func(h: Array) -> bool: return h[0] != _key("giant.leaves")).map(func(h: Array) -> String: return h[0].get_slice(".", 1))
	t.check(order == ["step", "step", "bow", "step", "step", "step", "step", "step", "sit"], "un pas repris, puis fait : une seule fois (%s)" % [order])
	# Son passage fermé : debout un instant, il repart sans s'être penché.
	_drop_ear(g)
	g = _giant_ear()
	var stood := GiantWalk.make(line, 100.0, {4: 1.3})
	t.check(_only(_listen(g, stood, 99.0, 100.0 + stood.duration), "bow").is_empty(), "arrêté sans se pencher : rien ne ploie")
	# On arrive au milieu, l'horloge saute : rien de ce qu'on a manqué.
	_drop_ear(g)
	g = _giant_ear()
	var late := _listen(g, walk, 109.0, 116.0)
	t.check(_only(late, "step").size() == 1 and late[0][2] > 111.0, "arrivé au deuxième pas : le suivant seulement (%s)" % [late])
	t.check(_listen(g, walk, 126.0, 127.0).is_empty(), "l'horloge saute en plein arrêt : rien")
	t.check(_listen(g, walk, 100.0 + walk.duration + 30.0, 100.0 + walk.duration + 31.0).is_empty(), "arrivé devant sa butte : rien")
	t.check(_listen(g, null, 300.0, 301.0).is_empty(), "il n'est pas là : rien")
	# La nuit d'après, il se relève de là : ses points n'ont plus le même rang.
	var up := GiantWalk.make(line, 400.0, {1: GiantWalk.SIT}, {}, 1)
	order = _listen(g, up, 400.0, 422.0).map(func(h: Array) -> String: return h[0].get_slice(".", 1))
	t.check(order == ["bow", "step", "leaves", "step", "leaves"], "il se relève, puis marche (%s)" % [order])
	_drop_ear(g)


## Grave, et sans rien de brusque ; son pas s'entend d'aussi loin que le jeu le dit.
func _test_giant_soft() -> void:
	var sounds := SoundCatalog.shared().sounds
	t.check(["step", "leaves", "bow", "sit"].all(func(k: String) -> bool: return sounds.has(_key("giant." + k))), "ses quatre sons")
	for key in SoundCatalog.shared().family("giant."):
		var def: Dictionary = sounds[key]
		for v: int in def["variants"]:
			var s := SoundSynth.render(def, key, v)
			var top := 0.0
			for i in int(def["rate"] * 0.02):
				top = maxf(top, absf(s[i]))
			t.check(top < 0.3 * SoundSynth.PEAK, "%s %d : il monte, il ne claque pas (%.2f)" % [key, v, top])
			if key == _key("giant.step"):
				var all := 0.0
				var turns := 0.0
				for i in range(1, s.size()):
					all += s[i] * s[i]
					turns += pow(s[i] - s[i - 1], 2)
				var hz: float = sqrt(turns / all) * def["rate"] / TAU
				t.check(hz < 320.0, "%s %d : grave (%.0f Hz)" % [key, v, hz])
	t.check(sounds.get(_key("giant.step"), {"range": 0.0})["range"] > WS.GREAT_GIANT_HEARD, "« Un pas lourd, entre les arbres » : on l'entend de là")


func _test_stones() -> void:
	for biome: String in ["mountains", "forest", "marsh", "plains", "beach"]:
		t.check(SoundCatalog.shared().has(_key("stone." + biome)) and StoneChant.key_of("waystone:" + biome, true) == _key("stone." + biome), "%s a sa note" % biome)
	t.check(StoneChant.key_of("waystone:forest", false) == _key("stone.asleep") and SoundCatalog.shared().has(StoneChant.key_of("pack:lune", true)), "endormie : un souffle ; contrée inconnue : une note quand même")
	var before := -1.0
	for n in 12:
		t.check(StoneChant.growth_db(n) > before and StoneChant.growth_db(n) <= WS.SOUND_STONE_GROWTH_DB, "%d rallumées" % n)
		before = StoneChant.growth_db(n)


func _test_blocks() -> void:
	var b := BlockSounds.new()
	b.field = SoundField.new()
	b.world = World.new()
	b.world.shape = WorldShape.new(t.TEST_SEED)
	var said := func() -> Array:
		b._process(0.0)
		var out: Array = b.field.keys_heard()
		b.field.heard.clear()
		b.field._recent.clear()
		return out
	b._on_replaced(Vector3i(0, 200, 0), Blocks.AIR, Blocks.PLANKS)
	t.check(said.call() == [_key("place.wood")], "poser une planche")
	b._on_replaced(Vector3i(0, 200, 0), Blocks.PLANKS, Blocks.AIR)
	t.check(said.call() == [_key("break.wood")], "la prendre")
	b._on_replaced(Vector3i(0, 200, 0), Blocks.WATER, Blocks.AIR)
	t.check(said.call().is_empty(), "l'eau qui s'en va ne casse pas")
	b._on_replaced(Vector3i(0, 200, 0), Blocks.STONE, Blocks.CUT_STONE)
	t.check(said.call().is_empty(), "un bloc qui change d'état, une pierre qui se rallume : pas un bruit de pose")
	for x in 60:
		b._on_replaced(Vector3i(x, 200, 0), Blocks.LEAVES, Blocks.AIR)
	t.check(said.call().is_empty(), "une couronne entière : c'est l'arbre qu'on entend, pas ses feuilles")
	b._on_replaced(Vector3i(5, 200, 5), Blocks.DIRT, Blocks.AIR)
	b._on_predicted(Vector3i(5, 200, 5))
	t.check(said.call() == [_key("break.earth")], "chez l'invité, le coup s'entend tout de suite")
	b._on_replaced(Vector3i(5, 200, 5), Blocks.AIR, Blocks.DIRT)
	t.check(said.call().is_empty(), "refusé : le bloc revient sans bruit de pose")
	var tree: Vector4i = trees.trees(b.world.shape, 1)[0]
	b._on_replaced(trees.log_at(tree, 2), Blocks.LOG, Blocks.AIR)
	t.check(said.call() == [_key("tree.chop")], "un rondin d'arbre : un coup de hache")
	var whole := Felling.read(b.world.shape, ChunkEdits.new(), tree)
	for cell: Vector3i in whole.leaves:
		b._on_replaced(cell, Blocks.AIR, Blocks.LEAVES)
	for i in range(1, whole.log_count()):
		b._on_replaced(trees.log_at(tree, i), Blocks.AIR, Blocks.LOG)
	t.check(said.call().is_empty(), "un arbre qui repousse (%d blocs d'un coup) : pas un bruit de pose" % (whole.leaves.size() + whole.log_count() - 1))
	b._on_replaced(Vector3i(5, 200, 5), Blocks.LOG, Blocks.AIR)
	t.check(said.call() == [_key("break.wood")], "un rondin posé : du bois")
	b.world.free()
	b.field.free()
	b.free()


func _test_panel() -> void:
	SoundSettings.forget()
	var p := SoundPanel.new()
	t.root.add_child(p)
	p.open()
	await t.process_frame
	t.check(p.visible and p.sliders.size() == SoundSettings.VOLUMES.size() and p.checks.size() == SoundSettings.SWITCHES.size(), "un réglage pour chaque volume, une case pour chaque choix")
	for key: String in p.sliders:
		t.check(p.sliders[key].value == SoundSettings.VOLUMES[key], "%s à sa valeur d'origine" % key)
	p.sliders["pierres"].value = 35
	t.check(SoundSettings.value("pierres") == 35, "au clavier : pris")
	SoundSettings.forget()
	t.check(SoundSettings.value("pierres") == 35, "et gardé dans le profil")
	p.checks["mono"].button_pressed = true
	t.check(SoundSettings.value("mono") == true, "la case aussi")
	(p.find_child("ResetButton", true, false) as Button).pressed.emit()
	t.check(p.sliders["pierres"].value == SoundSettings.VOLUMES["pierres"], "remis comme au début")
	p.checks["mono"].button_pressed = false
	(p.find_child("CloseButton", true, false) as Button).pressed.emit()
	t.check(not p.visible, "il se ferme")
	p.free()
	SoundSettings.forget()


func _walk(player: Player, frames: int) -> void:
	Input.action_press("move_forward")
	for i in frames:
		await t.physics_frame
	Input.action_release("move_forward")
	await t._frames(3)


func _test_play() -> void:
	t._cleanup_test_world()
	var player: Player = await t._start_game()
	var game: Node = t._game
	var server: GameServer = game.server
	var world: World = game.world
	var f: SoundField = game.sounds.field
	await t._relief_settled()
	await t._frames(20)
	f.heard.clear()
	await t._frames(30)
	t.check(f.keys_heard("step.").is_empty(), "immobile, pas un pas")
	await _walk(player, 90)
	var steps := f.keys_heard("step.")
	t.check(steps.size() >= 2 and steps.size() <= 8, "marcher : quelques pas (%s)" % [steps])
	# Le géant de mousse n'est pas là ; il passe à vingt blocs, un pied va se poser.
	t.check(game.great_field == null and f.keys_heard("giant.").is_empty(), "pas de géant, pas un bruit de lui")
	var line := PackedVector3Array()
	for i in 6:
		line.append(player.global_position + Vector3(20, 0, 12 - 6 * i))
	game.great_field = GreatField.new()
	game.great_field.world = world
	game.great_field.player = player
	game.add_child(game.great_field)
	game.great_field.receive({"key": GreatBeasts.GIANT, "clock": 50.0 + WS.GREAT_GIANT_STEP * 0.75, "activity": GreatRoute.Activity.MOVING,
		"route": GreatRoute.standing(line[5]).to_network(), "walk": GiantWalk.make(line, 50.0).to_network()})
	await t.create_timer(1.6).timeout
	t.check(f.keys_heard("giant.") == ([_key("giant.step"), _key("giant.leaves")] as Array[String]), "il passe : un pas, des feuilles (%s)" % [f.keys_heard("giant.")])
	game.great_field.free()
	game.great_field = null
	# Un sol à soi : chaque matière s'entend.
	var floor_at := Vector3i(player.global_position.floor()) + Vector3i(0, 12, 0)
	for x in range(-1, 2):
		for z in range(-9, 3):
			world.apply_block_change(floor_at + Vector3i(x, 0, z), Blocks.PLANKS)
	await t._frames(3)
	f.heard.clear()
	t._teleport(player, Vector3(floor_at) + Vector3(0.5, 3.5, 0.5))
	player.rotation.y = 0.0
	await t._frames(70)
	t.check(f.keys_heard("step.") == ([_key("step.wood")] as Array[String]), "retomber sur des planches, une fois (%s)" % [f.keys_heard("step.")])
	f.heard.clear()
	await _walk(player, 60)
	t.check(f.keys_heard("step.").size() >= 2 and f.keys_heard("step.").all(func(k: String) -> bool: return k == _key("step.wood")), "marcher sur des planches")
	# Prendre et poser, par le serveur.
	f.heard.clear()
	var mine := Vector3i(player.global_position.floor()) + Vector3i(1, 0, 0)
	server.get_player(MINE).inventory.add(Blocks.STONE, 5)
	t.check(server.handle_place(MINE, mine, Blocks.STONE) == "", "une pierre posée")
	await t._frames(3)
	t.check(f.keys_heard("place.") == ([_key("place.stone")] as Array[String]), "elle s'entend une fois (%s)" % [f.keys_heard()])
	# Un feu.
	world.apply_block_change(mine + Vector3i.UP, Blocks.CAMPFIRE)
	await t.create_timer(1.2).timeout
	t.check(game.sounds.ambience._fires.any(func(b: SoundField.Nappe) -> bool: return b.level > 0.0 and b.key == _key("bed.fire")), "le feu crépite")
	world.apply_block_change(mine + Vector3i.UP, Blocks.AIR)
	await t.create_timer(1.2).timeout
	t.check(game.sounds.ambience._fires.all(func(b: SoundField.Nappe) -> bool: return b.level == 0.0), "éteint, il se tait")
	# Un arbre, du premier coup à la chute.
	var tree: Vector4i = trees.trees(world.shape, 1)[0]
	player.flying = true
	t._teleport(player, Vector3(tree.x + 2.5, tree.z + 0.5, tree.y + 0.5))
	await t._frames(10)
	while not world.is_area_meshed(AABB(Vector3(tree.x - 6, tree.z - 6, tree.y - 6), Vector3(12, 14, 12))):
		await t.physics_frame
	f.heard.clear()
	for i in 40:
		if world.get_block(trees.log_at(tree, 1)) == Blocks.AIR and f.keys_heard("tree.fall").size() > 0:
			break
		server.handle_break(MINE, trees.log_at(tree, 0))
		await t._frames(4)
	t.check(f.keys_heard("tree.chop").size() >= 3 and f.keys_heard("tree.fall").size() == 1, "des coups, puis il craque (%s)" % [f.keys_heard("tree.")])
	await t.create_timer(WS.SOUND_TREE_LANDS + 0.4).timeout
	t.check(f.keys_heard("tree.land").size() == 1, "et se couche")
	# Pris bloc par bloc, rien ne tombe : le dernier rondin ne craque pas.
	var bare := Felling.read(world.shape, ChunkEdits.new(), trees.trees(world.shape, 2)[1])
	bare.leaves.clear()
	for i in range(1, bare.log_count()):
		bare.logs[i] = false
	f.heard.clear()
	game.receive_tree_fell(bare.to_network(-1, MINE))
	t.check(bare.log_count() == 1 and f.keys_heard("tree.").is_empty(), "un tronc nu qui s'en va ne tombe pas (%s)" % [f.keys_heard("tree.")])
	# L'eau.
	var sea: Vector3 = server.vehicles.find_open_water(server.spawn_point, 6.0)
	t._teleport(player, Vector3(sea.x, WS.SEA_LEVEL + 5.0, sea.z))
	await t._frames(20)
	while not world.is_area_meshed(AABB(Vector3(sea.x - 6, WS.SEA_LEVEL - 6, sea.z - 6), Vector3(12, 12, 12))):
		await t.physics_frame
	f.heard.clear()
	player.flying = false
	await t._frames(120)
	t.check(f.keys_heard("water.splash").size() == 1, "tomber à l'eau (%s)" % [f.keys_heard()])
	f.heard.clear()
	await _walk(player, 120)
	t.check(f.keys_heard("water.stroke").size() >= 1 and f.keys_heard("step.").is_empty(), "nager : des brasses, aucun pas (%s)" % [f.keys_heard()])
	var edge := Vector3i(player.global_position.floor()) # un ponton d'un bloc au-dessus de l'eau
	for x in range(1, 4):
		for z in range(-1, 2):
			for y in 2:
				world.apply_block_change(Vector3i(edge.x + x, WS.SEA_LEVEL - 1 + y, edge.z + z), Blocks.PLANKS)
	await t._frames(3)
	f.heard.clear()
	player.rotation.y = -PI / 2.0
	Input.action_press("move_forward")
	for i in 180:
		await t.physics_frame
		if player.hoist == null and player.is_on_floor():
			break
	Input.action_release("move_forward")
	t.check(player.is_on_floor() and f.keys_heard("water.hoist").size() == 1, "se hisser hors de l'eau, une fois (%s)" % [f.keys_heard()])
	var water: Dictionary = game.sounds.ambience._water
	t.check(water["shore"].level + water["lap"].level > 0.0, "la mer s'entend")
	# Une pierre se rallume.
	var s: Waystones.Stone = null
	for key: String in server.waystone_keeper.state.stones:
		s = server.waystone_keeper.state.stones[key]
		break
	if s != null:
		player.flying = true
		t._teleport(player, Vector3(s.top()) + Vector3(2.5, 0.0, 0.5))
		await t._frames(10)
		while not world.is_area_meshed(AABB(Vector3(s.pos) - Vector3.ONE * 4, Vector3(8, 8, 8))):
			await t.physics_frame
		await t.create_timer(0.7).timeout
		t.check(game.sounds.stones._beds.has(s.key) and game.sounds.stones._beds[s.key].key == _key("stone.asleep"), "endormie, elle respire")
		f.heard.clear()
		server.get_player(MINE).inventory.add(Waystones.offering_id(s), s.amount)
		t.check(server.handle_offer(MINE, s.top()) == "", "l'offrande")
		await t.create_timer(WS.IGNITE_SPIRAL_SECONDS + WS.IGNITE_BEAM_SECONDS + 1.0).timeout
		t.check(f.keys_heard("stone.") == ([_key("stone.rise"), _key("stone.bloom")] as Array[String]), "elle monte, puis s'ouvre (%s)" % [f.keys_heard("stone.")])
		t.check(game.sounds.stones._beds.has(s.key) and game.sounds.stones._beds[s.key].key == StoneChant.key_of(s.biome, true), "et chante")
	t.check(f.get_child_count() == 0, "sans écran, aucun lecteur créé")
	t._stop_game()
	t._cleanup_test_world()
