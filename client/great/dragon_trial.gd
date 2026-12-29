class_name DragonTrial
extends Node
## Essai du dragon : `tools/jouer.sh --essai-dragon` ouvre, sans passer par le menu, un monde
## d'essai neuf (jamais un monde déjà là) où les grandes créatures existent, et dépose le
## joueur près de la pierre du dragon, le matin, avec l'offrande qu'elle demande : il n'a plus
## qu'à la rallumer. `--essai-dragon=1234` : cette graine. Sans l'option, ce nœud n'existe pas.
##
## Solo seulement. La règle ne vaut que pour cette partie : rien ne l'écrit dans le monde,
## qui, rouvert par le menu, n'a pas de dragon.

const OPTION := "--essai-dragon"
const WORLD_NAME := "Essai du dragon %d"
const WORLD_PREFIX := "Essai du dragon "
const TITLE := "Essai du dragon"
const NOTICE := "La pierre devant toi dort encore, et tu as l'offrande qu'elle demande : approche-toi et donne-la ({interact}). Puis reste dans les parages, et regarde le ciel. L'après-midi, dehors, guette son ombre."
const NOTICE_NONE := "Dans ce monde, le dragon n'a pas trouvé de place près d'une pierre. Relance l'essai : ce sera un autre pays."
## Une graine sûre quand on n'en demande pas : la scène y a été regardée.
const SEED := 2024
const MORNING := 0.4
## Où l'on est déposé : à tant de blocs de la pierre, vers la place du dragon, et de côté.
const AHEAD := 3.0
const ASIDE := 2.0

## Numéro de l'essai en cours, 0 sans essai.
static var number := 0
static var _launched := false

var game: Node


static func is_trial(world_name: String) -> bool:
	return VeinTrial.is_trial(world_name, WORLD_PREFIX)


## Prépare l'essai demandé au lancement (une seule fois : revenu au menu, on y reste) dans
## `session`, l'autoload. Vrai si la partie est à ouvrir.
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


func _exit_tree() -> void:
	number = 0


## À l'arrivée du joueur : dès que le dragon a sa place, on le dépose près de sa pierre.
func begin() -> void:
	var server: GameServer = game.server
	var keeper := server.great_keeper
	while keeper != null and keeper.status == GreatKeeper.Status.SEARCHING:
		await get_tree().physics_frame
	var p: ServerPlayer = server.players.get(multiplayer.get_unique_id())
	if p == null:
		return
	var stone: Waystones.Stone = keeper._stone() if keeper != null and keeper.nest != null else null
	if stone == null:
		game.hud.queue_text_card(TITLE, NOTICE_NONE)
		return
	server.set_world_time(floorf(server.world_time) + MORNING)
	p.inventory.add(Waystones.offering_id(stone), stone.amount)
	server._send_inventory(p)
	var shape: WorldShape = game.world.shape
	var foot := Vector3(stone.pos) + Vector3(0.5, 0, 0.5)
	var to: Vector3 = GreatSites.stage(shape, stone.pos).get("pos", keeper.nest.place.origin)
	var ahead := (to - foot).slide(Vector3.UP).normalized()
	var at := foot + ahead * AHEAD + ahead.cross(Vector3.UP) * ASIDE
	at.y = shape.surface_height(floori(at.x), floori(at.z)) + 0.5
	server.put_player_at(p, at)
	if game.local_player != null:
		game.local_player.rotation.y = atan2(at.x - foot.x, at.z - foot.z) # la pierre devant soi
	game.hud.queue_text_card(TITLE, KeyLabels.fill(NOTICE))
