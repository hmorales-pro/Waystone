class_name GiantTrial
extends Node
## Essai du géant de mousse : `tools/jouer.sh --essai-geant` ouvre, sans passer par le menu,
## un monde d'essai neuf, et dépose le joueur en forêt à la tombée de la nuit, celle où il
## passe. `--essai-geant=1234` : cette graine. Sans l'option, ce nœud n'existe pas, et tant
## que le géant n'est pas annoncé (GreatBeasts.MET_HERE), c'est la seule façon de le voir.
##
## Solo seulement. La règle ne vaut que pour cette partie : rien ne l'écrit dans le monde.

const OPTION := "--essai-geant"
const WORLD_NAME := "Essai du géant %d"
const WORLD_PREFIX := "Essai du géant "
const TITLE := "Essai du géant"
const NOTICE := "Cette nuit, quelqu'un de très grand traverse la forêt. Attends un peu, une ou deux minutes, et regarde entre les arbres : ses mains sont pleines de lumière. Va vers lui, puis ne bouge plus."
const NOTICE_NONE := "Dans ce monde, il n'y a pas de grande forêt. Relance l'essai avec une autre graine."
const SEED := 2024
const EVENING := 0.80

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
	GreatBeasts.early = [GreatBeasts.GIANT]
	return session.start_solo(WORLD_NAME % number, str(asked).to_int() if str(asked).is_valid_int() else SEED,
		WS.RULES_DEFAULT, false, {WS.RULE_GREAT_BEASTS: true}) == OK


func _exit_tree() -> void:
	number = 0
	GreatBeasts.early = []


## À l'arrivée du joueur : en forêt, le soir.
func begin() -> void:
	var server: GameServer = game.server
	var keeper := server.great_keeper
	while keeper != null and keeper.status == GreatKeeper.Status.SEARCHING:
		await get_tree().physics_frame
	var p: ServerPlayer = server.players.get(multiplayer.get_unique_id())
	if p == null:
		return
	var at := GiantNight.clearing(game.world.shape, server.spawn_point)
	if keeper == null or keeper.giant == null or at == Vector3.ZERO:
		game.hud.queue_text_card(TITLE, NOTICE_NONE)
		return
	server.set_world_time(floorf(server.world_time) + EVENING)
	server.put_player_at(p, at + Vector3.UP * 0.5)
	game.hud.queue_text_card(TITLE, NOTICE)
