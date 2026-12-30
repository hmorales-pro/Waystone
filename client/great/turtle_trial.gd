class_name TurtleTrial
extends Node
## Essai de la tortue-île : `tools/jouer.sh --essai-tortue` ouvre, sans passer par le menu, un
## monde d'essai neuf, et dépose le joueur le matin sur la rive la plus proche d'elle, tourné
## vers elle, son radeau à côté. `--essai-tortue=1234` : cette graine. Sans l'option, ce nœud
## n'existe pas.
##
## Solo seulement. La règle ne vaut que pour cette partie : rien ne l'écrit dans le monde.

const OPTION := "--essai-tortue"
const WORLD_NAME := "Essai de la tortue %d"
const WORLD_PREFIX := "Essai de la tortue "
const TITLE := "Essai de la tortue"
const NOTICE := "L'un de ces îlots n'est pas sur la carte. Prends ton radeau, va te mettre contre lui, et pose le pied dessus."
const NOTICE_NONE := "Dans ce monde, la tortue n'a pas trouvé de place au large. Relance l'essai : ce sera un autre pays."
## Une terre à moins de soixante blocs d'elle.
const SEED := 2024
const MORNING := 0.4
## La rive se cherche jusqu'à tant de blocs d'elle, au plus à tant de blocs au-dessus de l'eau,
## dans tant de directions.
const SHORE_FAR := 400
const SHORE_HIGH := 4
const SIDES := 64

## Numéro de l'essai en cours, 0 sans essai.
static var number := 0
static var _launched := false

var game: Node


static func is_trial(world_name: String) -> bool:
	return VeinTrial.is_trial(world_name, WORLD_PREFIX)


## Comme DragonTrial.launch.
static func launch(session: Object, args := OS.get_cmdline_user_args()) -> bool:
	var asked: Variant = VeinTrial.option_of(args, OPTION)
	if asked == null or _launched:
		return false
	_launched = true
	number = 1 # le premier essai pas encore joué
	while WorldSave.exists(WORLD_NAME % number):
		number += 1
	if asked != "" and not str(asked).is_valid_int():
		push_warning("%s=%s : ce n'est pas une graine, monde habituel de l'essai" % [OPTION, asked])
	VeinTrial.keep_nickname(session)
	return session.start_solo(WORLD_NAME % number, str(asked).to_int() if str(asked).is_valid_int() else SEED,
		WS.RULES_DEFAULT, false, {WS.RULE_GREAT_BEASTS: true}) == OK


## La terre la plus proche de `at` d'où un radeau se met à l'eau ; Vector3.ZERO s'il n'y en a pas.
static func shore(shape: WorldShape, waters: RaftWaters, at: Vector3) -> Vector3:
	for r in range(WS.GREAT_TURTLE_ROOM, SHORE_FAR):
		for k in SIDES:
			var p := at + Vector3.FORWARD.rotated(Vector3.UP, TAU * k / SIDES) * r
			var c := Vector2i(floori(p.x), floori(p.z))
			if not WorldShape.is_inside(c.x, c.y):
				continue
			var on := Vector3(c.x + 0.5, shape.surface_height(c.x, c.y), c.y + 0.5)
			if on.y > WS.SEA_LEVEL and on.y <= WS.SEA_LEVEL + SHORE_HIGH and not GreatSites.has_tree(shape, c, 1) and waters.has_room_near(RaftShape.original(), on, WS.RAFT_SHORE_REACH):
				return on
	return Vector3.ZERO


func _exit_tree() -> void:
	number = 0


## À l'arrivée du joueur : au bord de l'eau, le matin, elle devant lui.
func begin() -> void:
	var server: GameServer = game.server
	var keeper := server.great_keeper
	while keeper != null and keeper.status == GreatKeeper.Status.SEARCHING:
		await get_tree().physics_frame
	var p: ServerPlayer = server.players.get(multiplayer.get_unique_id())
	if p == null:
		return
	var her := keeper.turtle.moment().place.origin if keeper != null and keeper.turtle != null else Vector3.ZERO
	var at := shore(game.world.shape, server.vehicles.waters, her) if her != Vector3.ZERO else Vector3.ZERO
	if at == Vector3.ZERO:
		game.hud.queue_text_card(TITLE, NOTICE_NONE)
		return
	server.set_world_time(floorf(server.world_time) + MORNING)
	server.put_player_at(p, at + Vector3.UP * 0.5)
	var ahead := (her - at).slide(Vector3.UP).normalized()
	var yaw := atan2(-ahead.x, -ahead.z)
	server.handle_summon_raft(p.peer_id, at + ahead * WS.RAFT_LENGTH, yaw)
	if game.local_player != null:
		game.local_player.rotation.y = yaw
	game.hud.queue_text_card(TITLE, NOTICE)
