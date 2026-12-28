class_name GameSounds
extends Node
## Le son d'une partie (jalon 12) : crée les écouteurs et leur dit ce que la scène
## reçoit. Chez chaque joueur seulement ; rien ne part au serveur, aucune règle n'en
## dépend, et tout ce qui compte se voit aussi à l'écran.

const REFUSE_MS := 700
const CRAFT_MS := 1500 # au-delà, le sac qui change ne vient plus de là
const CLAP := "waystone:clap"
const CLAP_BEAT := 0.4 # une claque par battement (AvatarMotion.CLAP_RATE)

var game: Node
var field: SoundField
var steps: StepSounds
var blocks: BlockSounds
var ambience: Ambience
var stones: StoneChant
var beasts: BeastVoices
var ui: UiSounds
var _refused_ms := -REFUSE_MS
var _crafting_ms := -CRAFT_MS
var _clapping := {} # joueur (null : soi) -> [battements restants, prochain (s)]


func _init(p_game: Node) -> void:
	game = p_game
	name = "GameSounds"
	field = SoundField.new()
	field.name = "SoundField"
	add_child(field)
	ui = UiSounds.new()
	ui.field = field
	add_child(ui)


func _ready() -> void:
	ui.watch(game)


## Le joueur local est là : tout peut s'entendre.
func begin(player: Player) -> void:
	steps = StepSounds.new()
	steps.field = field
	steps.world = game.world
	steps.player = player
	steps.others = game.remote_players
	add_child(steps)
	blocks = BlockSounds.new()
	blocks.field = field
	blocks.watch(game.world, player.interaction)
	add_child(blocks)
	ambience = Ambience.new()
	ambience.field = field
	ambience.game = game
	add_child(ambience)
	stones = StoneChant.new()
	stones.field = field
	stones.game = game
	add_child(stones)
	beasts = BeastVoices.new()
	beasts.field = field
	beasts.game = game
	add_child(beasts)
	player.interaction.selection_changed.connect(func(_slot: int) -> void: ui.say("select"))
	player.interaction.refused.connect(func(_text: String) -> void: refuse())
	player.interaction.action_sent.connect(own_gesture)
	player.emoted.connect(func(key: String) -> void: emote(null, key))
	player.crafting.connect(func() -> void: _crafting_ms = Time.get_ticks_msec())
	player.text_card_requested.connect(func(_title: String, _text: String) -> void: field.play_flat(SoundCatalog.PREFIX + "stone.read"))
	player.camera_rig.photo_taken.connect(ui.say.bind("photo"))
	for panel: Control in [game.hud.bag_panel, game.hud.journal_panel, game.hud.map_view]:
		var page: bool = panel != game.hud.bag_panel
		panel.visibility_changed.connect(func() -> void: ui.say(("page" if page else "open") if panel.visible else "close"))


func _process(delta: float) -> void:
	for who: Variant in _clapping.keys():
		var row: Array = _clapping[who]
		row[1] -= delta
		if who != null and not is_instance_valid(who):
			_clapping.erase(who)
		elif row[1] <= 0.0:
			row[0] -= 1
			row[1] = CLAP_BEAT
			_say_from(who, "body.clap")
			if row[0] <= 0:
				_clapping.erase(who)


func refuse() -> void:
	if Time.get_ticks_msec() - _refused_ms >= REFUSE_MS:
		_refused_ms = Time.get_ticks_msec()
		ui.say("refuse")


## Un geste (WS.GESTURES), le sien (`who` nul) ou celui d'un autre.
func _gesture(who: Variant, gesture: int) -> void:
	match gesture:
		WS.GESTURE_TEND: _say_from(who, "body.tend")
		WS.GESTURE_EAT: _say_from(who, "body.eat")


func own_gesture(gesture: int) -> void:
	_gesture(null, gesture)


func gesture_of(rp: RemotePlayer, gesture: int) -> void:
	_gesture(rp, gesture)


func emote(who: Variant, key: String) -> void:
	_clapping.erase(who)
	if key == CLAP:
		_clapping[who] = [roundi(Emotes.duration(key) / CLAP_BEAT), 0.15]


func _say_from(who: Variant, what: String) -> void:
	if who == null:
		field.play_flat(SoundCatalog.PREFIX + what)
	else:
		field.play(SoundCatalog.PREFIX + what, (who as Node3D).global_position + Vector3.UP * 1.2)


func raft_block(raft: Raft, cell: Vector3i, before: int, after: int) -> void:
	if blocks != null and before != after:
		blocks.say(raft.cells_transform() * (Vector3(cell) + Vector3.ONE * 0.5), before, after)


func tree_falls(before: Felling, way: int) -> void:
	if blocks != null:
		var t := before.tree
		var dir := Vector2.from_angle(TAU * way / Felling.WAYS) if way >= 0 else Vector2.ZERO
		blocks.tree_falls(Vector3(t.x + 0.5, t.z, t.y + 0.5), dir, t.w - t.z)


func stone_wakes(key: String, top: Vector3i) -> void:
	if stones != null:
		stones.wake(key, Vector3(top) + Vector3.ONE * 0.5)


## Le sac a changé : si l'on venait de le demander, c'est fabriqué.
func inventory_received() -> void:
	if Time.get_ticks_msec() - _crafting_ms < CRAFT_MS:
		_crafting_ms = -CRAFT_MS
		ui.say("craft")


func hurt() -> void:
	field.play_flat(SoundCatalog.PREFIX + "body.fall")


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		if SoundSettings.is_on():
			SoundMixer.set_away(what == NOTIFICATION_APPLICATION_FOCUS_OUT)
