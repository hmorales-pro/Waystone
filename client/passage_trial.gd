class_name PassageTrial
extends Node
## Essai des passages : `tools/jouer.sh --essai-passages` ouvre, sans passer par le menu, un
## monde d'essai neuf (jamais un monde déjà là) où la Pierre-Mère brûle, avec dans le sac de
## quoi faire les deux pierres de passage de la recette, et quelques troncs de plus (des
## planches n'y prennent pas ceux des pierres) ; les totems ne se comptent pas.
## `--essai-passages=1234` : cette graine. Sans l'option, ce nœud n'existe pas.
##
## Solo seulement : le serveur est dans ce programme, et c'est lui qui rallume et qui donne.

const OPTION := "--essai-passages"
const WORLD_NAME := "Essai des passages %d"
const WORLD_PREFIX := "Essai des passages "
## Qui a rallumé les pierres de chemin, avant l'arrivée du joueur.
const GIVER := "Léa"
const TITLE := "Essai des passages"
const NOTICE := "La Pierre-Mère brûle déjà, et tu as de quoi tailler deux pierres de passage. Pose d'abord un totem (touche {slot_9}) : la recette sera en haut de ton sac ({toggle_bag})."
const MORE_LOGS := 6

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
	var seed_value: Variant = str(asked).to_int() if str(asked).is_valid_int() else null
	if seed_value == null and asked != "":
		push_warning("%s=%s : ce n'est pas une graine, monde au hasard" % [OPTION, asked])
	VeinTrial.keep_nickname(session)
	return session.start_solo(WORLD_NAME % number, seed_value) == OK


func _exit_tree() -> void:
	number = 0


## Le monde est ouvert, personne n'y est encore : une pierre de chemin par contrée se
## rallume, comme en jouant, et la Pierre-Mère s'embrase.
func light_mother() -> void:
	var keeper: WaystoneKeeper = game.server.waystone_keeper
	if keeper == null or not keeper.is_active():
		return
	var giver := ServerPlayer.new(0, GIVER, "")
	var stones := keeper.state.stones
	var keys := stones.keys()
	keys.sort()
	for region: String in Waystones.land_biome_keys():
		for key: String in keys:
			if (stones[key] as Waystones.Stone).biome == region:
				keeper.relight(key, giver)
				break


## À l'arrivée du joueur.
func begin() -> void:
	var server: GameServer = game.server
	var p: ServerPlayer = server.players.get(multiplayer.get_unique_id())
	if p == null:
		return
	var recipe := Recipes.find("passage_stone")
	for id: int in recipe["in"]:
		p.inventory.add(id, recipe["in"][id])
	p.inventory.add(Blocks.LOG, MORE_LOGS)
	server._send_inventory(p)
	game.hud.queue_text_card(TITLE, KeyLabels.fill(NOTICE))
