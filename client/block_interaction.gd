class_name BlockInteraction
extends Node3D
## Visée et actions sur les blocs (clic gauche = casser, clic droit = poser,
## 1 à 9 ou molette = choisir la case de la barre, la 9 étant le totem).
## Attaché à la caméra de tête (l'œil) ; en troisième personne, le réticule
## vise le long du rayon de la caméra courante, la portée comptée depuis
## l'œil (aim_ray). Rien n'est visé en mode photo. Porte aussi la barre
## (Hotbar), que le joueur arrange depuis le sac et que le serveur
## sauvegarde.
##
## Ce qu'on tient est un bloc ou un objet (held_entry) ; tout ce qui parle de poser ne
## regarde que le bloc (held_block : AIR avec un objet en main). Clic droit avec un
## objet : il sert (use_item), ou l'on dit pourquoi non ; rien ne se pose.
##
## Le client ne modifie jamais le monde de lui-même : il demande au serveur
## (RPC). Un client distant applique quand même le changement tout de suite
## (prédiction) pour que ce soit fluide ; le serveur le corrige s'il refuse.
##
## Main vide et refus : la case choisie sans bloc à poser suit le bloc qu'on
## vient de prendre (_settle_asked) ; un clic qui ne peut rien faire dit
## pourquoi, une fois par appui (refused).
##
## Rochers des filons (VeinField) : ce ne sont pas des blocs. On les vise, on ne
## les prend pas, on ne pose rien dessus, et l'on ne prend rien au travers.
##
## À bord d'un radeau (jalon 11) : ses blocs se visent dans son propre repère, et le
## plus proche gagne entre lui, le monde et la bête (target_raft). Debout sur le
## pont, on ne voit pas la tranche de ses planches : le rayon qui sort du pont au ras
## de l'eau vise la case voisine, montrée si le bloc tenu le prolongerait. Rien n'est
## prédit : le bloc change à la réponse du serveur.
##
## Bêtes (jalon 10) : la plus proche gagne entre le bloc et la bête sous le
## réticule. Clic gauche la frappe (un clic, un coup), E en approche la main
## (Player.interact) ; rien n'est prédit, le serveur décide.

## Le joueur s'est servi de l'objet qu'il tient (GestureLessons.EAT, LOOK_FAR).
signal item_used(gesture: String)
signal selection_changed(slot: int)
## La barre a changé (bloc ajouté, case réglée depuis le sac, barre reçue).
signal hotbar_changed
## Une action vient d'être demandée au serveur : geste du Passeur (WS.GESTURES),
## joué tout de suite par son ombre (les autres le voient si le serveur accepte).
signal action_sent(gesture: int)
## Un bloc demandé par le joueur est entré dans l'inventaire (pris) ou en est
## sorti (posé) : le serveur a accepté. Jamais pour un présent, une fabrication
## ou l'arrivée dans le monde. `first` : le premier de cet appui (un bouton
## gardé en donne plusieurs).
signal block_taken(id: int, first: bool)
signal block_placed(id: int, first: bool)
## Un clic n'a rien pu faire, et rien n'est parti au serveur : pourquoi, et quoi
## faire. Au plus une fois par appui.
signal refused(text: String)
## Un appui n'a trouvé aucun bloc à portée (pour poser : un bloc en main). Le HUD
## n'y répond que le temps d'apprendre.
signal missed(placing: bool)
## Un bloc vient d'être montré changé avant la réponse du serveur (invité seulement).
signal predicted(pos: Vector3i)

## Ce que la case choisie permet de poser (in_hand) : son bloc ; rien, mais une
## autre case le permet ; rien dans la barre, mais dans le sac ; rien du tout.
enum InHand { READY, OTHER_SLOT, BAG_ONLY, NOTHING }

## Réponses aux clics sans effet (KeyLabels.fill).
const NOTHING_TEXT := "Rien à poser : prends d'abord un bloc ({break_block})."
const OTHER_SLOT_TEXT := "Tu n'as rien en main : choisis un bloc de ta barre ({slot_1} à {slot_9})."
const BAG_ONLY_TEXT := "Rien à poser dans ta barre : ouvre ton sac ({toggle_bag}) et choisis un bloc."
## Clic droit avec un objet en main qui n'a rien à faire là.
## Ce que fait le clic droit avec un objet en main, par usage (Items.act_of).
const USES := {WS.ITEM_ACT_EAT: &"_use_eat", WS.ITEM_ACT_LOOK_FAR: &"_use_look_far"}
const NOT_PLACED_TEXT := "« %s » ne se pose pas : pour bâtir, choisis un bloc ({slot_1} à {slot_9})."
const NO_APPETITE_TEXT := "« %s » : ici, on n'a pas besoin de manger."
## À la suite, pour ce qu'une bête accepte.
const LIKED_TEXT := " Les bêtes, elles, aiment bien ({interact})."
const OWN_PLACE_TEXT := "Tu te tiens là où le bloc irait : recule un peu."
const FULL_TEXT := "Tu portes déjà %d × %s : ton sac n'en prend pas plus."
const BOTTOM_TEXT := "Le fond du monde ne se prend pas."
const ROCK_TAKE_TEXT := "Ce rocher ne se prend pas : un filon affleure ici."
const RAFT_TEXT := "Radeau : %s."
const NOT_ABOARD_TEXT := "« %s » se pose à terre, pas à bord"
## Ce qui empêche un arbre de tomber (tree_word) : il se prend bloc par bloc.
const TREE_CARRIES_TEXT := "Cet arbre porte quelque chose : il ne tombera pas."
const TREE_KEPT_TEXT := "Cet arbre touche un endroit protégé : il ne tombera pas."
const ROCK_PLACE_TEXT := "Rien ne tient sur ce rocher : pose un peu plus loin."
## Réponses du HUD à un clic sans bloc à portée (missed), et pour prolonger un pont.
const NO_DECK_TEXT := "Rien à portée : vise l'eau tout au bord du pont, ou un bloc du radeau."
const NO_BLOCK_TEXT := "Aucun bloc à portée : approche-toi, ou vise le sol près de toi."

var player: Player
## Barre de blocs (WS.HOTBAR_SIZE cases) et case choisie.
var hotbar := Hotbar.new()
var selected_slot := 0
## Bloc visé (position) et case libre devant lui, ou null.
var target: Variant = null
var target_place: Variant = null
## Radeau visé (null : aucun ; jamais avec un bloc du monde), et dans ses cases :
## le bloc visé et la case libre devant lui, ou null. Au bord du pont, il n'y a que
## la case libre.
var target_raft: Raft
var raft_cell: Variant = null
var raft_place: Variant = null
## Case (Vector2i) du jeune arbre que le regard rencontre, ou null. On le traverse : le bloc visé, s'il
## y en a un, est derrière.
var young: Variant = null
## Bêtes affichées, et celle qu'on vise (beast) : jamais avec un bloc.
var animal_field: AnimalField
## Rochers des filons affichés, et vrai si l'on en vise un (jamais avec un bloc ni
## une bête).
var vein_field: VeinField
var aims_rock := false
## Le regard s'arrête sur le dragon couché : rien ne s'y prend ni ne s'y pose.
var aims_great := false

## Action gardée (bouton maintenu) : seule celle dont l'appui est arrivé ici
## (_unhandled_input) se répète. Un clic pris par la roue des émotes ne
## casse ni ne pose rien, même gardé après sa fermeture.
const HELD_NONE := ""
const HELD_BREAK := "break"
const HELD_PLACE := "place"

var _marker: TargetMarker
## Réponses de is_kept_from_me (case -> gardée), et quand les oublier (ms).
var _zones := {}
var _zones_until := 0
## De même pour tree_word : case visée -> ce qui retient son arbre.
var _tree_words := {}
## Réponses de _raft_place_refusal et _raft_take_refusal, et quand les oublier (ms).
var _raft_answers := {}
var _raft_answers_until := 0
var _repeat_timer := 0.0
var _held_action := HELD_NONE
var _inventory: Inventory
## Changement de la barre pas encore envoyé au serveur, et délai avant l'envoi.
var _hotbar_dirty := false
## Dernier bloc incassable dont on a demandé au serveur l'explication du
## refus pendant ce clic (remis à zéro à chaque nouvel appui).
var _explained_block: Variant = null
var _hotbar_sync_timer := 0.0
## Contenu de la case choisie déjà envoyé au serveur (null : rien encore), délai
## avant le prochain envoi permis.
var _held_sent: Variant = null
var _held_timer := 0.0
## Outil du sac qui sert dans le geste qu'on vient d'envoyer ("" : la main) :
## seulement pour le montrer (FirstPersonArms), le serveur décide de son effet.
var gesture_tool := ""
var _looking := false
## Une bouchée demandée par ce clic droit attend la réponse du serveur (ate).
var _eating := false
var _target_beast: AnimalView
var _waters: RaftWaters # l'eau autour des radeaux, pour y bâtir
## Prises et poses demandées au serveur dont l'effet n'est pas encore venu dans
## l'inventaire : {"id", "way" (+1 prise, -1 pose), "count" (nombre avant),
## "pos", "left" (bloc que l'action y laisse), "press", "until" (ms)}. En solo
## et chez l'hôte la réponse vient pendant l'appel ; chez un client distant, un
## peu après.
var _asked: Array[Dictionary] = []
## Numéro de l'appui en cours, du dernier qui a réussi, et ce que l'appui en
## cours a déjà dit ou essayé.
var _press := 0
var _press_done := -1
var _refusal_said := false
var _press_tried := false
var _struck := Vector4i.ZERO # le dernier arbre frappé depuis cet appui (WorldFeatures.tree_cell)
## Dernière demande à bord de cet appui : pas deux fois la même tant que le radeau
## n'a pas changé (le serveur l'a refusée, ou n'a pas encore répondu).
var _raft_sent := []
## Attente (s) avant de pouvoir frapper, ou approcher la main, de nouveau.
var _hit_wait := 0.0
var _tend_wait := 0.0


func _ready() -> void:
	_marker = TargetMarker.new()
	add_child(_marker)


## Barre reçue du serveur à l'arrivée (world_info["hotbar"]), complétée par
## les blocs possédés ; puis complétée à chaque changement de l'inventaire.
func setup_hotbar(slots: Variant, inventory: Inventory) -> void:
	hotbar.slots = Hotbar.sanitize(slots)
	_inventory = inventory
	if not _inventory.changed.is_connected(_on_inventory_changed):
		_inventory.changed.connect(_on_inventory_changed)
	if hotbar.auto_fill(_inventory):
		_mark_hotbar_dirty()
	hotbar_changed.emit()


## Ce que contient la case choisie : AIR, un id de bloc ou une clé d'objet.
func get_selected() -> Variant:
	return hotbar.slots[selected_slot]


## Le bloc de la case choisie, AIR si elle est vide ou contient un objet.
func get_selected_block() -> int:
	var entry: Variant = get_selected()
	return entry if entry is int else Blocks.AIR


func select_slot(slot: int) -> void:
	selected_slot = posmod(slot, WS.HOTBAR_SIZE)
	selection_changed.emit(selected_slot)


## Molette : la place suivante (`way` 1) ou d'avant (-1) où il y a de quoi poser ; les
## autres ne se montrent pas dans la barre. Il y a toujours le totem.
## Un objet que l'on a s'y prend comme un bloc.
func step_slot(way: int) -> void:
	for i in WS.HOTBAR_SIZE:
		var slot := posmod(selected_slot + way * (i + 1), WS.HOTBAR_SIZE)
		if not Hotbar.is_empty_entry(Hotbar.shown_in_hand(hotbar.slots[slot], _inventory)):
			select_slot(slot)
			return


## Met le bloc ou l'objet `entry` (ou AIR pour vider) dans la case choisie (depuis le
## sac). Renvoie false si rien n'a changé (case du totem, bloc non posable, matière…).
func assign_to_selected(entry: Variant) -> bool:
	if not hotbar.assign(selected_slot, entry):
		return false
	_mark_hotbar_dirty()
	hotbar_changed.emit()
	return true


## Envoie tout de suite au serveur un changement de la barre en attente
## (avant de quitter la partie).
func flush_hotbar_sync() -> void:
	if not _hotbar_dirty or player == null or player.server == null:
		return
	var peer := multiplayer.multiplayer_peer
	if peer == null or peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return # connexion perdue : plus rien à envoyer
	_hotbar_dirty = false
	player.server.request_set_hotbar.rpc_id(WS.SERVER_PEER_ID, hotbar.slots)


## Vrai si un changement de la barre attend d'être envoyé au serveur.
func is_hotbar_sync_pending() -> bool:
	return _hotbar_dirty


func _on_inventory_changed() -> void:
	if hotbar.auto_fill(_inventory):
		_mark_hotbar_dirty()
		hotbar_changed.emit()
	_settle_asked()


## Note une prise (`way` 1) ou une pose (-1) du bloc `id` en `pos`, juste avant
## de la demander au serveur. Le totem, sans compte, n'en est pas.
func _ask(id: int, way: int, pos: Vector3i) -> void:
	if not Blocks.is_placeable(id) or Blocks.is_unlimited(id) or _inventory == null:
		return
	_asked.append({"id": id, "way": way, "count": _inventory.get_count(id), "press": _press,
		"pos": pos, "left": Blocks.AIR if way > 0 else id, "until": Time.get_ticks_msec() + int(WS.BLOCK_CONFIRM_SECONDS * 1000.0)})


## De même pour la case `cell` de `raft`.
func _ask_aboard(id: int, way: int, raft: Raft, cell: Vector3i) -> void:
	var before := _asked.size()
	_ask(id, way, cell)
	if _asked.size() > before:
		_asked.back()["raft"] = raft


## Vrai si la case de la demande `a` est dans l'état que l'action devait laisser.
func _is_done(a: Dictionary) -> bool:
	if a.has("raft"):
		return is_instance_valid(a["raft"]) and (a["raft"] as Raft).structure.get_block(a["pos"]) == a["left"]
	return _world().get_block(a["pos"]) == a["left"]


## L'inventaire vient de changer : si c'est l'effet d'une prise ou d'une pose
## demandée, elle est faite. Un bloc pris la main vide (case choisie sans bloc ni objet
## que l'on ait, donc jamais celle du totem) amène sa case dans la main, comme la
## molette le ferait : le clic droit le pose aussitôt.
## Une demande refusée n'attend plus rien : le monde n'est pas dans l'état
## qu'elle devait laisser (en solo, il n'a pas changé ; chez un client distant,
## le serveur a annulé la prédiction). Sans quoi le gain suivant du même bloc
## (une fabrication) passerait pour elle. À bord, rien n'est prédit : une demande
## attend que son bloc ait changé, le temps de WS.BLOCK_CONFIRM_SECONDS.
func _settle_asked() -> void:
	var world := _world()
	if _asked.is_empty() or world == null:
		_asked.clear()
		return
	var now := Time.get_ticks_msec()
	_asked = _asked.filter(func(a: Dictionary) -> bool:
		return now < a["until"] and (a.has("raft") or _is_done(a)))
	var settled := {}
	for a in _asked:
		if _is_done(a) and (_inventory.get_count(a["id"]) - int(a["count"])) * int(a["way"]) > 0:
			settled = a
			break
	_asked.erase(settled)
	for a in _asked:
		a["count"] = _inventory.get_count(a["id"]) # la suite se compte d'ici
	if settled.is_empty():
		return
	var id: int = settled["id"]
	var first: bool = settled["press"] != _press_done
	_press_done = settled["press"]
	if settled["way"] < 0:
		block_placed.emit(id, first)
		return
	if is_hand_empty() and hotbar.find(id) >= 0:
		select_slot(hotbar.find(id))
	block_taken.emit(id, first)


## Ce que la case choisie permet de poser (voir InHand).
func in_hand() -> InHand:
	if held_block() != Blocks.AIR:
		return InHand.READY
	for entry: Variant in hotbar.slots:
		if entry is int and _can_place_from(entry):
			return InHand.OTHER_SLOT
	for id: int in Blocks.PLACEABLE:
		if _can_place_from(id):
			return InHand.BAG_ONLY
	return InHand.NOTHING


func _can_place_from(id: int) -> bool:
	return id != Blocks.AIR and not Blocks.is_unlimited(id) and _inventory != null and _inventory.has(id)


## Vrai si le bloc visé peut se prendre (l'aide sous le viseur le propose) :
## ni incassable, ni protégé par une pierre de chemin ou par la base d'un autre (à
## bord, l'endroit du monde où est le radeau).
func can_take_target() -> bool:
	if raft_cell != null:
		return _raft_take_refusal() == "" and not Blocks.is_unbreakable(target_raft.structure.get_block(raft_cell)) \
			and not is_kept_from_me(Raft.world_cell(target_raft.next_transform, raft_cell))
	if target == null or _world() == null:
		return false
	var pos: Vector3i = target
	return pos.y >= WS.MIN_BREAKABLE_Y and not Blocks.is_unbreakable(_world().get_block(pos)) \
		and not is_kept_from_me(pos)


## Vrai si un bloc peut se poser devant le bloc visé : place ni protégée, ni
## occupée par soi-même ou par un autre.
func can_place_at_target() -> bool:
	if raft_place != null:
		return _goes_in_raft_place(held_block()) and not _is_own_raft_place()
	return target_place != null and not is_kept_from_me(target_place) and _turtle_refusal(target_place) == "" \
		and not _is_own_place(target_place) and not _is_someone_there() and not _is_in_rock(target_place)


## Vrai si `block` irait dans la case visée à bord : ce que dira le serveur.
func _goes_in_raft_place(block: int) -> bool:
	return _raft_place_refusal(block) == "" and not is_kept_from_me(Raft.world_cell(target_raft.next_transform, raft_place)) \
		and not _is_someone_there()


## Vrai si un autre joueur occupe la place visée, à bord ou à terre.
func _is_someone_there() -> bool:
	var on_raft := target_raft.global_transform.affine_inverse() if raft_place != null else Transform3D()
	for id: int in player.others:
		var other: RemotePlayer = player.others[id]
		if not is_instance_valid(other):
			continue
		var feet := other.global_position
		if Raft.body_fills(on_raft * feet, raft_place) if raft_place != null \
				else _world() != null and _world().body_fills(Player.body_box(feet), feet, target_place):
			return true
	return false


## Vrai si ce que l'on tient se poserait là : un bloc qui va à bord, ou à terre ; un
## totem et une pierre de passage demandent davantage (Player.placement_refusal).
func can_place_held() -> bool:
	var id := held_block()
	if id == Blocks.AIR or not can_place_at_target():
		return false
	if raft_place != null:
		return Blocks.goes_aboard(id)
	return Blocks.goes_ashore(id) and not player.raft_fills(target_place) and player.placement_refusal(id, target_place).is_empty()


## Vrai si la case `pos` est gardée par une pierre de chemin ou par la base d'un autre :
## le serveur refuserait. Demandé plusieurs fois par image pour les mêmes cases : la
## réponse sert WS.ZONE_ANSWER_TIME secondes.
func is_kept_from_me(pos: Vector3i) -> bool:
	_forget_zones()
	if not _zones.has(pos):
		var base := player.base_at(pos.x, pos.z)
		_zones[pos] = _is_kept_for_all(pos) or (not base.is_empty() and not player.is_member_of(base))
	return _zones[pos]


## Gardé pour tous : par une pierre de chemin, ou par le dragon couché.
func _is_kept_for_all(pos: Vector3i) -> bool:
	return player.waystones.guard_contains(pos) or (player.great_field != null and player.great_field.keeps(pos))


## Pourquoi rien ne se pose en `pos` à cause de la tortue-île (GreatKeeper.place_refusal), ou "".
## Jamais gardé : elle avance. Prendre un bloc ne la regarde pas.
func _turtle_refusal(pos: Vector3i) -> String:
	return player.great_field.place_refusal(pos) if player.great_field != null else ""


func _forget_zones() -> void:
	var now := Time.get_ticks_msec()
	if now >= _zones_until:
		_zones.clear()
		_tree_words.clear()
		_zones_until = now + int(WS.ZONE_ANSWER_TIME * 1000.0)


## Vrai si l'arbre `f` touche un endroit protégé : le serveur ne le fera pas tomber.
func _keeps_tree(f: Felling) -> bool:
	return f.cells().any(is_kept_from_me)


## Le tronc visé est celui d'un arbre qui ne tombera pas : pourquoi. Il se prend quand même, et sa
## couronne restera en l'air : autant le savoir avant. Sinon, ce qui repousse là (Repousses.mot_de),
## que l'on vise la souche ou que l'on regarde le jeune arbre ; ou "".
func tree_word() -> String:
	var world := _world()
	if world == null:
		return ""
	if target == null or world.get_block(target) != Blocks.LOG:
		return Repousses.de(world).mot_de(young) if young != null and Repousses.de(world) != null else ""
	_forget_zones()
	if not _tree_words.has(target):
		var said := ""
		var t := Felling.tree_at(world.shape, target) if world.edits.get_raw_block(target) < 0 else Vector4i.ZERO
		if t != Vector4i.ZERO:
			var f := Felling.read(world.shape, world.edits, t)
			if not f.leaves.is_empty(): # un tronc nu se prend de toute façon bloc par bloc
				said = TREE_CARRIES_TEXT if f.carries else TREE_KEPT_TEXT if _keeps_tree(f) else ""
			if said.is_empty() and target == Vector3i(t.x, t.z, t.y) and not f.stands() and Repousses.de(world) != null:
				said = Repousses.de(world).mot_de(Entames.cellule_de(t))
		_tree_words[target] = said
	return _tree_words[target]


## Vrai si le Passeur occupe la case `pos`. Sur le relief sans cubes, comme le
## serveur (World.body_fills) : sauter et poser sous soi marche comme sur un cube,
## que le sol montré soit un peu plus haut ou plus bas.
func _is_own_place(pos: Vector3i) -> bool:
	var box := player.body_aabb()
	var world := _world()
	if world != null and world.relief != null:
		return world.body_fills(box, player.global_position, pos)
	return box.intersects(AABB(Vector3(pos), Vector3.ONE))


## Vrai si l'on vise un bloc à portée, du monde ou d'un radeau.
func aims_block() -> bool:
	return target != null or raft_cell != null


## Pourquoi le bloc visé à bord ne peut pas se prendre, "" s'il le peut (le serveur
## vérifie tout de nouveau, et le reste).
func _raft_take_refusal() -> String:
	return _raft_answer(raft_cell, Blocks.AIR, func() -> String:
		return target_raft.shape.break_refusal(raft_cell, target_raft.driver_peer != 0))


## De même pour poser `block` dans la case visée. Ce que dit la forme du radeau se
## garde ; la place qu'il a là où il est se redemande toujours : il avance, et la tortue-île
## aussi.
func _raft_place_refusal(block := held_block()) -> String:
	var refusal := _raft_answer(raft_place, block, func() -> String:
		return target_raft.shape.place_refusal(raft_place, target_raft.driver_peer != 0, block))
	if refusal != "" or _world() == null:
		return refusal
	var at := target_raft.next_transform
	var yaw := at.basis.get_euler().y
	refusal = raft_waters().room_refusal(target_raft.shape, raft_place, block, at.origin, yaw)
	var turtle := player.great_field.turtle if player.great_field != null else null
	if refusal != "" or turtle == null:
		return refusal
	return TurtleRules.raft_refusal(turtle.moment, target_raft.shape, raft_place, at.origin, yaw)


## L'eau autour du joueur, comme la lit le serveur pour les radeaux.
func raft_waters() -> RaftWaters:
	if _waters == null or _waters.world != _world():
		_waters = RaftWaters.new(_world())
	return _waters


## Réponse de `ask` pour le bloc `block` (AIR : le prendre) dans la case `cell` du radeau
## visé, après les droits à bord. Le repère, l'aide et le clic demandent la même plusieurs
## fois par image, et chacune relit tout le radeau : elle sert WS.ZONE_ANSWER_TIME
## secondes, tant qu'aucun bloc du radeau n'a changé. Rien de ce qui dépend de l'endroit
## où il est ne se demande ici. Un nouvel appui en demande une neuve.
func _raft_answer(cell: Vector3i, block: int, ask: Callable) -> String:
	var now := Time.get_ticks_msec()
	if now >= _raft_answers_until:
		_raft_answers.clear()
		_raft_answers_until = now + int(WS.ZONE_ANSWER_TIME * 1000.0)
	var key := [target_raft.raft_id, target_raft.revision, target_raft.driver_peer != 0, cell, block]
	if not _raft_answers.has(key):
		_raft_answers[key] = ask.call() if player.is_crew_of(target_raft) else RaftShape.NOT_CREW % [target_raft.owner_name, target_raft.owner_name]
	return _raft_answers[key]


## Vrai si l'on vise le bord du pont, là où des planches le prolongeraient.
func aims_deck_edge() -> bool:
	return raft_place != null and raft_cell == null and _goes_in_raft_place(Blocks.PLANKS)


## Case de la barre d'où prolonger un pont, -1 s'il n'y en a pas.
func deck_slot() -> int:
	for i in hotbar.slots.size():
		if hotbar.slots[i] is int and Blocks.is_deck(hotbar.slots[i]) and _can_place_from(hotbar.slots[i]):
			return i
	return -1


## Vrai si le Passeur occupe la case visée du radeau.
func _is_own_raft_place() -> bool:
	var feet := target_raft.next_transform.affine_inverse() * player.global_position
	var r := WS.PLAYER_RADIUS
	return AABB(feet + Vector3(-r, WS.SHOWN_TOUCH, -r), Vector3(r * 2.0, WS.PLAYER_HEIGHT - WS.SHOWN_TOUCH, r * 2.0)) \
		.intersects(AABB(Vector3(raft_place) + target_raft.cell_offset(), Vector3.ONE))


## Vrai si un bloc posé en `pos` effacerait un rocher de filon qu'on voit : le
## sol à son pied se vise, la case au-dessus est déjà dans la roche. Le serveur,
## lui, l'accepterait : la place reste libre à qui creuse d'abord le sol.
func _is_in_rock(pos: Vector3i) -> bool:
	return vein_field != null and vein_field.fills_rock(pos) or _is_in_mound(pos)


func _is_in_mound(pos: Vector3i) -> bool:
	return player.great_field != null and player.great_field.fills_mound(pos)


## Dit pourquoi ce clic n'a rien fait, une fois par appui (jamais répété tant
## que le bouton est gardé).
func _refuse(text: String) -> void:
	if not _refusal_said:
		_refusal_said = true
		refused.emit(KeyLabels.fill(text))


func _new_press() -> void:
	_press += 1
	_explained_block = null
	_refusal_said = false
	_press_tried = false
	_struck = Vector4i.ZERO
	_eating = false
	_raft_sent = []
	_raft_answers.clear()


func _mark_hotbar_dirty() -> void:
	if not _hotbar_dirty:
		_hotbar_dirty = true
		_hotbar_sync_timer = WS.HOTBAR_SYNC_DELAY


func _process(delta: float) -> void:
	if _hotbar_dirty:
		_hotbar_sync_timer -= delta
		if _hotbar_sync_timer <= 0.0:
			flush_hotbar_sync()
	_held_timer -= delta
	if _held_timer <= 0.0 and not Items.same_entry(get_selected(), _held_sent):
		_send_held()


## Ce qu'on voit dans la main de son Passeur : le bloc (id) ou l'objet (clé) de la case
## choisie si on en a, sinon AIR ; même règle que le serveur (ServerPlayer.held_entry).
func held_entry() -> Variant:
	return Hotbar.shown_in_hand(get_selected(), _inventory)


## Le bloc en main ; AIR si elle est vide, ou si elle tient un objet.
func held_block() -> int:
	var entry: Variant = held_entry()
	return entry if entry is int else Blocks.AIR


## L'objet en main (clé), "" si elle est vide, ou si elle tient un bloc.
func held_item() -> String:
	var entry: Variant = held_entry()
	return entry if entry is String else ""


func is_hand_empty() -> bool:
	return Hotbar.is_empty_entry(held_entry())


## Envoie au serveur la case choisie (au plus une fois par WS.HELD_SYNC_DELAY) :
## les autres verront ce bloc ou cet objet en main, si on l'a.
func _send_held() -> void:
	if player == null or player.server == null or _inventory == null:
		return
	var peer := multiplayer.multiplayer_peer
	if peer == null or peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return
	_held_sent = get_selected()
	_held_timer = WS.HELD_SYNC_DELAY
	player.server.request_hold.rpc_id(WS.SERVER_PEER_ID, _held_sent)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_released("break_block") and _held_action == HELD_BREAK \
			or event.is_action_released("place_block") and _held_action == HELD_PLACE:
		_held_action = HELD_NONE
	if player == null or not player.takes_game_input():
		return
	for i in WS.HOTBAR_SIZE:
		if event.is_action_pressed("slot_%d" % (i + 1)):
			select_slot(i)
	if event.is_action_pressed("hotbar_next"):
		step_slot(1)
	elif event.is_action_pressed("hotbar_prev"):
		step_slot(-1)
	elif event.is_action_pressed("break_block") and beast() != null:
		hit_beast()
		# Un clic, un coup : le bouton gardé ne répète rien, pas même sur le
		# bloc derrière elle quand elle s'enfuit.
		_held_action = HELD_NONE
	elif event.is_action_pressed("break_block"):
		# Appuyé sur un rocher (ou sur une grande créature), le bouton gardé ne
		# prend ni ne pose rien à côté :
		# le rocher s'effacerait sans que personne l'ait voulu. Gardé avant le coup :
		# l'arbre qu'il abat le fait oublier (tree_fell).
		_held_action = HELD_NONE if aims_rock or aims_great else HELD_BREAK
		press_break()
		_repeat_timer = WS.BLOCK_ACTION_REPEAT
	elif event.is_action_pressed("place_block"):
		# Pris par un objet (manger, regarder au loin), l'appui ne pose rien ensuite, même
		# si l'on passe à un bloc sans relâcher. Lu avant : la dernière bouchée vide la main.
		var with_item := held_entry() is String
		press_place()
		_held_action = HELD_NONE if aims_rock or aims_great or with_item else HELD_PLACE
		_repeat_timer = WS.BLOCK_ACTION_REPEAT


func _physics_process(delta: float) -> void:
	_hit_wait -= delta
	_tend_wait -= delta
	_update_target()
	if player == null or not player.takes_game_input():
		# Roue des émotes, panneau, mode photo : un bouton gardé ne fait rien,
		# ni pendant, ni après (il faut cliquer de nouveau).
		_held_action = HELD_NONE
		_repeat_timer = WS.BLOCK_ACTION_REPEAT
		return
	# Bouton maintenu (appui reçu ici) : on répète l'action à intervalle régulier.
	var holding_break := _held_action == HELD_BREAK and Input.is_action_pressed("break_block")
	var holding_place := _held_action == HELD_PLACE and Input.is_action_pressed("place_block")
	if not holding_break and not holding_place:
		_held_action = HELD_NONE
	else:
		_repeat_timer -= delta
		if _repeat_timer <= 0.0:
			_repeat_timer = WS.BLOCK_ACTION_REPEAT
			if holding_break:
				try_break()
			else:
				try_place()


func _update_target() -> void:
	target = null
	target_place = null
	target_raft = null
	raft_cell = null
	raft_place = null
	aims_rock = false
	aims_great = false
	young = null
	var aimed_beast: AnimalView = null
	var shown_on: ReliefMesh = null # carré de sol montré dont on vise un bloc
	var touched_from: Variant = null # case d'où le rayon touche le bloc visé
	var world := _world()
	var cam := get_viewport().get_camera_3d()
	if world != null and cam != null and not player.waiting_for_terrain and not player.is_photo_mode() and not player.is_resting():
		# Le réticule (centre de l'écran) vise le long du rayon de la caméra
		# courante ; la portée se mesure depuis l'œil (la caméra de tête), comme
		# sur le serveur. En première personne, la caméra est l'œil.
		var eye := player.camera.global_position
		var forward := -cam.global_transform.basis.z
		var ray := aim_ray(cam.global_position, forward, eye)
		var hit: VoxelRaycastResult = null
		var ground := {}
		var leaf := {} # feuillage dessiné sur le rayon (ForetView.aim)
		var hidden_from := INF # au-delà, le sol ou un bloc cache ce qu'on vise
		if float(ray[1]) > 0.0:
			if world.relief != null:
				ground = world.relief.aim(ray[0], forward, ray[1])
				hit = world.get_voxel_tool().raycast(ray[0], forward, ray[1], BlockLibrary.SOLID_MASK)
				leaf = world.relief.aim_foliage(ray[0], forward, ray[1])
			else:
				hit = world.get_voxel_tool().raycast(ray[0], forward, ray[1])
		if not leaf.is_empty() and (hit == null or block_distance(ray[0], forward, hit.position) > leaf["distance"]) \
				and (ground.is_empty() or ground["distance"] > leaf["distance"]):
			hit = null
			ground = {}
			hidden_from = leaf["distance"]
			if within_reach(eye, leaf["position"]):
				target = leaf["position"]
				touched_from = leaf["previous"]
				target_place = world.relief.open_cell(leaf["position"], leaf["previous"], forward)
		elif not ground.is_empty() and (hit == null or block_distance(ray[0], forward, hit.position) > ground["distance"]):
			hit = null
			hidden_from = ground["distance"]
			if within_reach(eye, ground["position"], WS.RELIEF_REACH_MARGIN):
				target = ground["position"]
				touched_from = ground["previous"]
				target_place = ground["previous"]
		if hit != null:
			hidden_from = block_distance(ray[0], forward, hit.position)
			if within_reach(eye, hit.position):
				target = hit.position
				touched_from = hit.previous_position
				target_place = hit.previous_position if world.relief == null \
					else world.relief.open_cell(hit.position, hit.previous_position, forward)
		if hit == null:
			shown_on = ground.get("relief")
		hidden_from = _aim_aboard(ray, forward, eye, hidden_from)
		var rock_at := vein_field.aim(ray[0], forward, ray[1]) if vein_field != null and float(ray[1]) > 0.0 else INF
		aims_rock = rock_at < hidden_from
		aimed_beast = _beast_along(ray, forward, minf(hidden_from, rock_at))
		if aimed_beast != null:
			aims_rock = false
		var great := player.great_field
		if great != null and aimed_beast == null and float(ray[1]) > 0.0:
			aims_great = great.aim(ray[0], forward, ray[1]) < minf(hidden_from, rock_at)
			aims_rock = aims_rock and not aims_great
		if aimed_beast != null or aims_rock or aims_great:
			target = null
			target_place = null
			target_raft = null
			raft_cell = null
			raft_place = null
		elif world.relief != null and Repousses.de(world) != null and float(ray[1]) > 0.0:
			young = Repousses.de(world).jeune_vise(ray[0], forward, minf(ray[1], hidden_from))
	_aim_at(aimed_beast)
	_show_marker(touched_from, shown_on, -cam.global_transform.basis.z if cam != null else Vector3.FORWARD)


## Montre ce que fera le prochain clic (TargetMarker), à terre comme à bord, où le repère
## se tient dans celui du radeau et le suit. `touched_from` : la case d'où le regard
## `forward` touche le bloc ; `shown_on` : le carré de sol montré où on le vise.
func _show_marker(touched_from: Variant, shown_on: ReliefMesh, forward: Vector3) -> void:
	if target != null:
		# Sur un tronc entaillé, pas de lavis : le bloc qu'on vient d'y prendre est en main, et il
		# cacherait l'encoche.
		_marker.show_target(target, TargetMarker.side_of(target, touched_from, forward), can_take_target(),
			target_place if can_place_held() and not _aims_notch() else null, shown_on)
	elif raft_cell != null:
		_marker.show_target(raft_cell, TargetMarker.side_of(raft_cell, raft_place, target_raft.next_transform.basis.inverse() * forward),
			can_take_target(), raft_place if can_place_held() else null, null, target_raft.cells_transform())
	elif raft_place != null and can_place_held():
		_marker.show_edge(raft_place, target_raft.cells_transform())
	else:
		_marker.visible = false


## Vrai si l'on vise un tronc où l'on voit une encoche.
func _aims_notch() -> bool:
	var relief := _world().relief if _world() != null else null
	return relief != null and is_instance_valid(relief.forest) and relief.forest.entames.est_entaille(target)


## Cherche le radeau sur le rayon de visée `ray`, plus près que `hidden_from` (là où
## le monde l'arrête). S'il y en a un, il remplace le bloc du monde. Rend la distance
## au-delà de laquelle tout est caché.
func _aim_aboard(ray: Array, forward: Vector3, eye: Vector3, hidden_from: float) -> float:
	var length: float = ray[1]
	if length <= 0.0:
		return hidden_from
	var edge := {}
	for id: int in player.rafts:
		var raft: Raft = player.rafts[id]
		if not is_instance_valid(raft) \
				or eye.distance_to(raft.next_transform.origin) > WS.PLAYER_REACH + raft.shape.radius + WS.RAFT_GRID_MAX.y + 1.0:
			continue
		var to_raft := (raft.next_transform * raft.sway).affine_inverse() # tel qu'on le voit
		var from := to_raft * (ray[0] as Vector3) - raft.cell_offset()
		var dir := to_raft.basis * forward
		var hit := raft.structure.raycast(from, dir, minf(length, hidden_from))
		if not hit.is_empty():
			if hit["distance"] < hidden_from:
				hidden_from = hit["distance"]
				target = null
				target_place = null
				target_raft = raft
				raft_cell = hit["cell"]
				raft_place = hit["cell"] + hit["normal"] if hit["normal"] != Vector3i.ZERO else null
		elif dir.y < 0.0 and raft.shape.is_aboard(raft.next_transform.affine_inverse() * player.global_position):
			var at := (from.y - WS.RAFT_DECK_HEIGHT) / -dir.y
			var cell := Vector3i((from + dir * at).floor()) * Vector3i(1, 0, 1)
			if at > 0.0 and at <= length and raft.shape.prolongs_deck(cell):
				edge = {"raft": raft, "cell": cell, "distance": at}
	if not edge.is_empty() and edge["distance"] < hidden_from:
		target = null
		target_place = null
		target_raft = edge["raft"]
		raft_cell = null
		raft_place = edge["cell"]
	return hidden_from


## Bête sur le rayon de visée `ray` (aim_ray), à moins de `hidden_from` blocs (là
## où un bloc ou le sol cache la suite ; INF : rien), ou null.
func _beast_along(ray: Array, forward: Vector3, hidden_from: float) -> AnimalView:
	if animal_field == null or float(ray[1]) <= 0.0:
		return null
	var found := animal_field.ray_hit(ray[0], forward, ray[1])
	if found.is_empty():
		return null
	if hidden_from < float(found["distance"]):
		return null
	return found["view"]


## Distance (blocs) le long du rayon jusqu'à la face touchée du bloc `pos`,
## INF s'il le manque.
static func block_distance(origin: Vector3, dir: Vector3, pos: Vector3i) -> float:
	return AnimalAim.ray_distance(origin, dir, Vector3(pos) + Vector3(0.5, 0.0, 0.5), 0.0, Vector3.ONE)


func _aim_at(v: AnimalView) -> void:
	var before := _target_beast if is_instance_valid(_target_beast) else null
	_target_beast = v
	if before == v:
		return
	if before != null:
		before.set_aimed(false)
	if v != null:
		v.set_aimed(true)


## Bête visée, ou null (aucune, ou elle vient de s'effacer).
func beast() -> AnimalView:
	return _target_beast if is_instance_valid(_target_beast) and _target_beast.can_be_aimed() else null


## Frappe la bête visée : le geste et la bouffée de poils tout de suite, sa
## réaction quand le serveur l'accepte. Faux s'il n'y en a pas, ou si le coup
## d'avant est trop récent (le serveur l'ignorerait).
func hit_beast() -> bool:
	var v := beast()
	if v == null or _hit_wait > 0.0:
		return false
	_hit_wait = WS.ANIMAL_HIT_INTERVAL
	player.server.request_hit_animal.rpc_id(WS.SERVER_PEER_ID, v.net_id, v.generation, player.global_position)
	animal_field.puff(v)
	_send_gesture(WS.GESTURE_DIG)
	return true


## Approche la main de la bête visée : le geste tout de suite, le reste (elle
## est contente, un présent, un refus) vient du serveur. Vrai si une bête
## était visée : E est à elle, même trop tôt.
func tend_beast() -> bool:
	var v := beast()
	if v == null:
		return false
	if _tend_wait <= 0.0:
		_tend_wait = WS.ANIMAL_TEND_INTERVAL
		player.server.request_tend_animal.rpc_id(WS.SERVER_PEER_ID, v.net_id, v.generation, player.global_position)
		_send_gesture(WS.GESTURE_TEND)
	return true


## Rayon de visée pour une caméra en `cam_pos` qui regarde vers `cam_dir`, la
## portée comptée depuis l'œil `eye` : [origine, longueur]. L'origine est le
## point du rayon de la caméra le plus proche de l'œil (rien entre la caméra
## et le joueur n'est visé) ; la longueur s'arrête où le rayon sort de la
## sphère de portée (WS.PLAYER_REACH autour de l'œil). En première personne
## (caméra à l'œil) : [l'œil, WS.PLAYER_REACH], comme avant.
static func aim_ray(cam_pos: Vector3, cam_dir: Vector3, eye: Vector3) -> Array:
	var dir := cam_dir.normalized()
	var along := maxf((eye - cam_pos).dot(dir), 0.0)
	var origin := cam_pos + dir * along
	var off := eye.distance_squared_to(origin)
	var reach := WS.PLAYER_REACH
	return [origin, sqrt(reach * reach - off) if off < reach * reach else 0.0]


## Vrai si le bloc `pos` est à portée de l'œil `eye` : son point le plus
## proche à au plus WS.PLAYER_REACH, et `margin` (même mesure que le serveur,
## _check_common).
static func within_reach(eye: Vector3, pos: Vector3i, margin := 0.0) -> bool:
	var nearest := eye.clamp(Vector3(pos), Vector3(pos) + Vector3.ONE)
	return eye.distance_to(nearest) <= WS.PLAYER_REACH + margin


## Nouvel appui sur « casser » : l'explication d'un bloc incassable peut être
## redemandée (l'anti-répétition ne vaut que pendant un clic maintenu).
func press_break() -> bool:
	_new_press()
	return try_break()


## Demande au serveur de casser le bloc visé. Renvoie false si rien à casser.
func try_break() -> bool:
	var again := _press_tried
	_press_tried = true
	if aims_great:
		if not again:
			player.great_field.touch()
		_refuse(player.great_field.touch_text())
		return false
	if aims_rock:
		_refuse(ROCK_TAKE_TEXT)
		return false
	if raft_cell != null:
		return _take_aboard(again)
	if target == null:
		if not again:
			missed.emit(false)
		return false
	var pos: Vector3i = target
	if pos.y < WS.MIN_BREAKABLE_Y:
		_refuse(BOTTOM_TEXT)
		return false
	var current := _world().get_block(pos)
	if Blocks.is_unbreakable(current) or _is_kept_for_all(pos):
		# Bloc incassable (bloc inconnu, pierre de chemin) ou zone protégée
		# d'une pierre : refusé par le serveur, qui explique pourquoi (une
		# fois par bloc, pas à chaque répétition du clic maintenu) : rien à
		# prédire.
		return _ask_explanation(pos, func() -> void:
			player.server.request_break.rpc_id(WS.SERVER_PEER_ID, pos, player.global_position))
	if not Blocks.is_breakable(current):
		return false # déjà pris : deux clics avant que la visée soit recalculée
	if not Blocks.is_unlimited(current) and not player.inventory.can_add(Blocks.drop_of(current)):
		# Inventaire plein : le serveur refuserait.
		var drop := Blocks.drop_of(current)
		_refuse(FULL_TEXT % [player.inventory.get_count(drop), Blocks.get_display_name(drop)])
		return false
	var tool := ToolEffects.tool_for(player.inventory, current)
	var blow := Felling.guess(_world().shape, _world().edits, pos,
		0 if tool.is_empty() else int(Items.tool_of(tool, player.inventory.items_registry).get("extra", 0)),
		WS.STACK_MAX - player.inventory.get_count(Blocks.LOG), _keeps_tree)
	var first: Vector3i = blow["first"]
	_ask(Blocks.drop_of(current), 1, first)
	if blow["tree"] != null:
		_struck = (blow["tree"] as Felling).tree
		_show_strike()
		if blow["falls"]:
			let_go() # sans attendre la réponse : le tronc parti, le coup suivant creuserait derrière
	_predict(first, Blocks.AIR) # ce que l'outil prend en plus, le serveur le dira
	player.server.request_break.rpc_id(WS.SERVER_PEER_ID, pos, player.global_position)
	_send_gesture(WS.GESTURE_DIG, tool)
	return true


## Chez un invité, un coup sur un arbre se voit tout de suite, comme le bloc qui s'en va :
## son encoche s'ouvre déjà du bon côté (Entames.frapper).
func _show_strike() -> void:
	var relief := _world().relief
	if not multiplayer.is_server() and relief != null and is_instance_valid(relief.forest):
		relief.forest.entames.frapper(Entames.cellule_de(_struck), Felling.side(_struck, player.global_position), true)


## L'arbre `t` vient de tomber, abattu par lui ou par un autre : s'il y tenait le bouton,
## il faudra cliquer de nouveau, et rien de ce qui était derrière ne se creuse.
func tree_fell(t: Vector4i) -> void:
	if _held_action == HELD_BREAK and (_struck == t or target != null and _world() != null and Felling.tree_at(_world().shape, target) == t):
		let_go()


## Oublie le bouton gardé : il faudra cliquer de nouveau.
func let_go() -> void:
	_held_action = HELD_NONE


## Clic droit avec l'objet `key` en main. Il ne se pose pas : une provision se mange
## (le serveur décide, et dit pourquoi non) ; le reste dit ce qu'il fait. Toujours une
## réponse, une fois par appui. Vrai si une demande est partie.
func use_item(key: String) -> bool:
	var act := Items.act_of(key)
	if not USES.has(act):
		_refuse(NOT_PLACED_TEXT % Items.display_name(key))
		return false
	return call(USES[act], key)


func _use_eat(key: String) -> bool:
	if not player.rules.appetite_enabled():
		var liked := player.rules.animals_enabled() and Animals.is_liked(key)
		_refuse(NO_APPETITE_TEXT % Items.display_name(key) + (LIKED_TEXT if liked else ""))
		return false
	_eating = true
	player.eat(key)
	return true


## Le serveur a accepté une bouchée (Player.play_eat_gesture) ; d'un clic droit, c'est un
## geste réussi. Refusée, le ventre plein, elle n'apprend rien.
func ate() -> void:
	if _eating:
		_eating = false
		item_used.emit(GestureLessons.EAT)


## La longue-vue : tant que le bouton est gardé (looks_far), chez soi seulement. Le geste est
## réussi une fois qu'elle est à l'œil (CameraRig) : un appui trop bref ne montre rien.
func _use_look_far(_key: String) -> bool:
	_looking = true
	return false


## Vrai tant que l'on regarde au loin : bouton gardé, longue-vue toujours en main.
func looks_far() -> bool:
	_looking = _looking and Input.is_action_pressed("place_block") and player != null and player.takes_game_input() \
		and Items.act_of(held_item()) == WS.ITEM_ACT_LOOK_FAR
	return _looking


## Demande au serveur de poser le bloc choisi devant le bloc visé. Rien à poser
## (case vide, ou son bloc à 0 : la case le garde, grisé) : on le dit, même sans
## rien viser. Bouton gardé, plus rien n'est dit : on vient de poser son dernier
## bloc, ou l'on bâtit en reculant et la place se libère d'elle-même.
func try_place() -> bool:
	var again := _press_tried
	_press_tried = true
	var block := held_block()
	if not held_item().is_empty():
		return not again and use_item(held_item()) # bouton gardé : une bouchée par appui
	if block == Blocks.AIR:
		if not again:
			_refuse({InHand.OTHER_SLOT: OTHER_SLOT_TEXT, InHand.BAG_ONLY: BAG_ONLY_TEXT}.get(in_hand(), NOTHING_TEXT))
		return false
	if aims_great:
		_refuse(player.great_field.touch_text(true))
		return false
	if aims_rock:
		_refuse(ROCK_PLACE_TEXT)
		return false
	if raft_place != null:
		return _place_aboard(block, again)
	if target_place == null:
		if not again:
			missed.emit(true)
		return false
	var pos: Vector3i = target_place
	if _is_in_rock(pos):
		if not again:
			_refuse(GreatField.MOUND_TEXT if _is_in_mound(pos) else ROCK_PLACE_TEXT)
		return false
	if _is_own_place(pos):
		if not again: # on ne s'emmure pas soi-même
			_refuse(OWN_PLACE_TEXT)
		return false
	if _is_kept_for_all(pos):
		# Zone protégée d'une pierre de chemin : refusé et expliqué par le
		# serveur, rien à prédire ni à retirer de l'inventaire.
		return _ask_explanation(pos, func() -> void:
			player.server.request_place.rpc_id(WS.SERVER_PEER_ID, pos, block, player.global_position))
	if not is_kept_from_me(pos): # chez un autre, c'est le serveur qui répond
		var refusal := player.placement_refusal(block, pos)
		if not refusal.is_empty():
			if not again: # la première pierre posée, le bouton gardé n'en demande pas une autre
				_refuse(refusal)
			return false
		refusal = _turtle_refusal(pos)
		if not refusal.is_empty():
			if not again:
				_refuse(GameServer.refusal_text(refusal))
			return false
	_ask(block, -1, pos)
	_predict(pos, block)
	player.server.request_place.rpc_id(WS.SERVER_PEER_ID, pos, block, player.global_position)
	_send_gesture(WS.GESTURE_PLACE)
	return true


## Demande de prendre le bloc visé à bord. `again` : bouton gardé, on ne dit plus
## rien (les refus de forme se disent ici, le serveur dit les autres).
func _take_aboard(again: bool) -> bool:
	var refusal := _raft_take_refusal()
	if refusal != "":
		if not again:
			_refuse(RAFT_TEXT % refusal)
		return false
	var cell: Vector3i = raft_cell
	var id := target_raft.structure.get_block(cell)
	var drop := Blocks.drop_of(id)
	if Blocks.is_breakable(id) and not player.inventory.can_add(drop):
		_refuse(FULL_TEXT % [player.inventory.get_count(drop), Blocks.get_display_name(drop)])
		return false
	if not _is_new_aboard([target_raft.raft_id, target_raft.revision, cell, HELD_BREAK]):
		return false
	_ask_aboard(drop, 1, target_raft, cell)
	player.server.request_raft_break.rpc_id(WS.SERVER_PEER_ID, target_raft.raft_id, cell, player.global_position)
	_send_gesture(WS.GESTURE_DIG)
	return true


## Demande de poser `block` dans la case visée à bord.
func _place_aboard(block: int, again: bool) -> bool:
	var refusal := _raft_place_refusal()
	if refusal == "" and not Blocks.goes_aboard(block):
		refusal = NOT_ABOARD_TEXT % Blocks.get_display_name(block)
	if refusal != "" or _is_own_raft_place():
		if not again:
			_refuse(RAFT_TEXT % refusal if refusal != "" else OWN_PLACE_TEXT)
		return false
	var cell: Vector3i = raft_place
	if not _is_new_aboard([target_raft.raft_id, target_raft.revision, cell, HELD_PLACE]):
		return false
	_ask_aboard(block, -1, target_raft, cell)
	player.server.request_raft_place.rpc_id(WS.SERVER_PEER_ID, target_raft.raft_id, cell, block, player.global_position)
	_send_gesture(WS.GESTURE_PLACE)
	return true


func _is_new_aboard(asked: Array) -> bool:
	if asked == _raft_sent:
		return false
	_raft_sent = asked
	return true


## Annonce le geste d'une action qui vient de partir, faite avec l'outil `tool`
## ("" : à la main ; jamais d'outil contre une bête).
func _send_gesture(gesture: int, tool: String = "") -> void:
	gesture_tool = tool
	action_sent.emit(gesture)


## Demande (`send`) qu'on sait refusée, pour son explication : une fois par
## case et par appui (pas à chaque répétition du clic maintenu), sans
## prédiction ni geste. Le joueur se lève (son émote prend fin), comme le
## serveur le fait aussi (GameServer._end_emote).
func _ask_explanation(pos: Vector3i, send: Callable) -> bool:
	if _explained_block == pos:
		return false
	_explained_block = pos
	if player.avatar != null:
		player.avatar.stop_emote()
	send.call()
	return true


## Nouvel appui sur « poser » : l'explication d'une case protégée peut être
## redemandée.
func press_place() -> bool:
	_new_press()
	return try_place()


## Prédiction locale. Sur le serveur (solo, hôte) on ne prédit pas : le
## serveur modifie lui-même ce monde, immédiatement.
func _predict(pos: Vector3i, block: int) -> void:
	if not multiplayer.is_server():
		_world().apply_block_change(pos, block)
		predicted.emit(pos)


func _world() -> World:
	if player == null or player.world == null or not player.world.is_ready_for_play():
		return null
	return player.world
