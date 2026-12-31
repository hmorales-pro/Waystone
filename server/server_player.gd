class_name ServerPlayer
extends RefCounted
## État d'un joueur connu du serveur : c'est lui qui fait foi.

var peer_id: int
var nickname: String
## Clé de sauvegarde (players/<key>.json), tirée du pseudo (Nickname.key_of).
var key: String
## Preuve d'identité du client pour ce monde (PlayerToken.proof) : prouve
## qu'il est le propriétaire du pseudo.
var proof: String
var position := Vector3.ZERO
## Direction du regard (pour afficher le joueur chez les autres).
var yaw := 0.0
var pitch := 0.0
var inventory := Inventory.new()
## Barre de blocs choisie par le joueur (Hotbar.sanitize) : le serveur la
## garde seulement pour la sauvegarder, elle ne décide de rien.
var hotbar := Hotbar.DEFAULT.duplicate()
## Entrées de la barre sauvegardée que ce jeu ne sait pas lire
## (Hotbar.unknown_entries) : jamais montrées, remises à la sauvegarde.
var hotbar_unknown := {}
## Ce qu'il a choisi de porter (Equipment : place -> clé d'objet) ; la pièce reste dans son
## inventaire. `equipment_unknown` : ce que ce jeu ne sait pas porter, gardé tel quel ;
## `equipment_unread` : ce champ, d'une forme inconnue, null sinon.
var equipment := {}
var equipment_unknown := {}
var equipment_unread: Variant = null
## Entrée (bloc ou objet) que le joueur a choisi de tenir en main (request_hold) ; ce que les
## autres voient est held_entry() : seulement s'il l'a vraiment.
var held_choice: Variant = Blocks.AIR
## Radeau sous ses pieds (id, 0 si aucun) et sa position dans le repère de
## ce radeau (pieds), relayés aux autres pour l'y afficher (set_raft_position).
var raft_id := 0
var raft_local := Vector3.ZERO
## Le radeau qu'il vient de quitter de lui-même, et quand (GameServer._see_overboard).
var left_raft := 0
var left_raft_ms := 0
## À qui est ce radeau (clé du propriétaire), et place à bord sauvegardée en
## partant : {"owner", "local"}, {} s'il était à terre. Toujours par la clé, jamais
## par le numéro : GameServer.new_player l'y repose.
var raft_owner := ""
var saved_aboard := {}
## Posé à bord par le serveur (retour chez soi, retour dans la partie), pas encore
## réveillé chez lui : il y suit le radeau, et ses rapports partis d'ailleurs ne
## comptent pas (GameServer._has_joined_aboard).
var waits_aboard := false
## Posé à terre par le serveur, qui n'a pas encore reçu de rapport de là-bas : ceux partis
## de `_left`, l'ancienne place, sont encore en route (is_an_old_report).
var waits_ashore := false
var _left := Vector3.ZERO
var _waits_until_ms := 0
## Dernier déplacement par le serveur (GameServer._move_player_to ; ms, -1 : aucun), pour
## WS.MOVE_REST. Jamais sauvegardé.
var last_move_ms := -1
## Il a fini de charger le pays (premier rapport de position) : avant, il ne compte pas
## parmi les présents dont on attend le sommeil (NightKeeper).
var arrived := false
## Base où le joueur réapparaît (id dans BaseManager), 0 = point d'apparition
## du monde.
var home_base := 0
## Son chez-soi est à bord : clé du propriétaire du radeau, "" s'il est à terre, et la
## couchette choisie (sa case). Il passe avant la base, qui reste le repli
## (GameServer._send_home).
var home_aboard := ""
var home_bed := Vector3i.ZERO
## Le même, sur un véhicule que ce jeu ne connaît pas : gardé tel quel tant qu'il n'en
## choisit pas un autre.
var home_unread: Variant = null
## `home_base` du fichier quand ce n'est pas un nombre : réécrit tel quel, comme s'il
## n'avait pas de base, jusqu'à ce qu'il en choisisse une.
var home_base_unread: Variant = null
## Carnet de route (jalon 8), tenu par le serveur (JournalKeeper).
var journal := Journal.new()
## Vrai si la sauvegarde lue n'avait pas de carnet alors que le joueur avait
## déjà joué ici (une position) : joueur d'avant le carnet, à reprendre
## (JournalKeeper.player_joined).
var journal_missing := false
## Apparence du Passeur (jalon 8) : celle du profil du joueur, envoyée dans
## request_join et rendue valide (Appearance.sanitize) ; jamais sauvegardée
## par le serveur (le profil du joueur fait foi).
var appearance := {}
## Émote en boucle en cours (clé texte, "" : aucune), envoyée aux joueurs qui
## arrivent ; où elle a commencé (repère du radeau `emote_raft` s'il était
## sur son pont, sinon le monde). Elle prend fin au premier déplacement
## (emote_moved), à une action, à la barre ou au retour à la base (clear_emote ;
## GameServer._end_emote l'annonce aux autres).
var emote := ""
var emote_origin := Vector3.ZERO
var emote_raft := 0
## Dernière émote acceptée (ms ; -1 : aucune), pour l'intervalle minimal.
var last_emote_ms := -1
## Corps du Passeur (jalon 10) : forces, appétit, chute suivie. null tant
## qu'il n'en a pas : en Balade, jamais (aucun champ « body » écrit) ; en
## Voyage, créé plein à l'entrée (GameServer.new_player). Relu de la
## sauvegarde s'il y était, et réécrit même si la règle est fausse (un
## réglage changé à la main ne perd rien).
var body: Body = null
## Vrai si le corps vient d'être créé à cette entrée (sa sauvegarde n'en
## avait pas) : world_info["body"]["new"], la carte d'annonce, une fois.
var body_new := false
## Son souffle, compté d'après sa position ; il ne sert qu'à son corps.
var breath := Breath.new()
## Compteur du glanage (Glean : {day, n}), tel qu'il est dans la sauvegarde ;
## null tant que le joueur n'a rien glané (aucun champ « glean » écrit).
var glean: Variant = null
## Présents reçus des bêtes (AnimalGifts) ; aucun champ « animal_gifts » écrit
## tant qu'il n'y en a pas.
var animal_gifts := AnimalGifts.new()
## Ce que les grandes créatures lui ont déjà dit (GreatKeeper) : « breath », et « told »,
## l'annonce de leur option lue ; aucun champ « great » écrit tant qu'il est vide.
var great := {}
var _great_unread: Variant = null
## Bases où il est déjà venu, tenues par TravelKeeper, et ce que le jeu lui a déjà dit des
## pierres de passage (Passages.worth_telling) ; `passages_told_unread` : ce champ, d'une forme
## que cette version ne sait pas lire, réécrit tel quel et compté pour rien.
var visited := VisitedBases.new()
var passages_told := 0
var passages_told_unread: Variant = null
## Vrai si sa sauvegarde ne disait pas où il est venu : un monde d'avant les passages, à
## reprendre (TravelKeeper.settle). Tant que ce n'est pas fait, rien ne s'en écrit.
var visited_unset := false
## Radeaux qu'il a redemandés en entier (id -> true), pas encore envoyés.
var structures_wanted := {}
## Ce qu'il peut encore faire à bord d'ici un instant (takes_raft_turn), et depuis quand
## c'est compté (ms). Jamais sauvegardés.
var _raft_turns: float = WS.RAFT_ACTIONS_BURST
var _raft_turns_ms := 0
## Ce que les autres savent de ce qu'il porte (GameServer.tell_worn), et combien de fois on
## peut encore le leur redire d'ici un instant. Jamais sauvegardés.
var worn_told := {}
var _worn_turns: float = WS.EQUIP_TOLD_BURST
var _worn_turns_ms := 0
## Heures (horloge du gardien des bêtes, secondes) des dernières demandes
## prises en compte : approcher la main d'une bête, la frapper
## (AnimalKeeper.takes_tend_turn, takes_hit_turn). Jamais sauvegardées.
var last_tend := -INF
var last_hit := -INF
## Dernière bouchée (ms ; -1 : aucune), pour WS.BODY_EAT_INTERVAL. Jamais
## sauvegardée.
var last_eat_ms := -1
## Au coin du feu au dernier relevé (GameServer._rests_by_fire), et secondes
## avant le prochain.
var by_fire := false
var by_fire_wait := 0.0
## Champs de la sauvegarde que cette version ne connaît pas (version plus
## récente : carnet, apparence…) : réécrits tels quels (to_dict).
var _extra := {}
var _last_report_ms := 0
## Distance que le joueur a le droit de parcourir d'ici la prochaine position
## (blocs) : elle se remplit avec le temps réel écoulé, pas par message.
var _move_budget := 0.0
## Distance HORIZONTALE que le joueur a le droit de parcourir d'ici la
## prochaine position, dans un monde sans vol libre (blocs) : se remplit à
## walk_speed_max (voir accept_reported_position).
var _walk_budget := 0.0
## Derniers déplacements horizontaux acceptés (ground_speed) : longueur
## (blocs) et temps écoulé depuis la position précédente (ms) de chacun, du
## plus ancien au plus récent, et leurs totaux. Jamais sauvegardés.
var _steps_length := PackedFloat32Array()
var _steps_ms := PackedInt32Array()
var _steps_length_sum := 0.0
var _steps_ms_sum := 0
var _world_step := 0.0 # le dernier, vu du monde


## Champs de la sauvegarde lus par cette version (les autres vont dans
## _extra). « token » (jalon 3) est lu pour être converti en preuve, puis
## n'est plus jamais réécrit : l'hôte ne doit pas garder le jeton.
const KNOWN_KEYS: Array[String] = ["nickname", "proof", "token", "position", "yaw",
	"inventory", "hotbar", "home_base", "journal", "body", "glean", "animal_gifts", "aboard", "home_aboard",
	"visited_bases", "passages_told", "great", "equipment"]


## Deux positions d'un même fichier à moins que ça (blocs) sont la même : un nombre
## relu puis réécrit perd ses dernières décimales.
const SAME_PLACE := 0.01


## Faux si on lui a déjà parlé des grandes créatures de ce monde (`great.told`), ou si ce
## champ ne se lit pas : on ne pourrait pas noter que c'est dit.
func great_can_be_told() -> bool:
	return _great_unread == null and not great.has("told")


func _init(p_peer_id: int, p_nickname: String, p_proof: String) -> void:
	peer_id = p_peer_id
	nickname = Nickname.normalize(p_nickname)
	key = Nickname.key_of(nickname)
	proof = p_proof
	appearance = Appearance.from_nickname(nickname)


## Apparence reçue du joueur (request_join), rendue valide : clés connues
## seulement, valeur hors des choix remplacée par l'allure du pseudo ; rien
## n'est refusé.
func set_appearance(value: Variant) -> void:
	appearance = Appearance.sanitize(value, nickname)


## Émote acceptée (GameServer.handle_emote) à l'heure `now_ms` : une émote en
## boucle est retenue (avec d'où elle part), une autre ne change rien à
## celle en cours (on salue assis).
func start_emote(key: String, now_ms: int) -> void:
	last_emote_ms = now_ms
	if Emotes.is_loop(key):
		emote = key
		emote_raft = raft_id
		emote_origin = raft_local if raft_id != 0 else position


func clear_emote() -> void:
	emote = ""
	emote_raft = 0


## Vrai si le joueur s'est éloigné de plus de WS.EMOTE_LOOP_STOP_DISTANCE de
## là où son émote en boucle a commencé (sur le pont du même radeau : dans
## son repère, le radeau peut avancer ; monté ou descendu d'un radeau :
## déplacé).
func emote_moved() -> bool:
	if emote_raft != raft_id:
		return true
	var here := raft_local if raft_id != 0 else position
	return here.distance_to(emote_origin) > WS.EMOTE_LOOP_STOP_DISTANCE


## Entrée de ce joueur dans la liste envoyée aux autres (world_info["players"],
## receive_player_joined) : {id, nickname, state, appearance, emote}.
func network_entry() -> Dictionary:
	return {"id": peer_id, "nickname": nickname, "state": network_state(), "appearance": appearance,
		"emote": emote, "equipment": worn()}


## Ce qu'il porte sur lui et que tous voient : ce qu'il a choisi, s'il l'a encore.
func worn() -> Dictionary:
	return Equipment.worn(equipment, inventory)


## Vrai si la sauvegarde `data` de ce pseudo peut être reprise avec `p_proof`
## (pas de propriétaire enregistré, ou le même). Les sauvegardes du jalon 3
## gardaient le jeton lui-même : on le convertit en preuve pour comparer.
static func proof_matches(data: Dictionary, p_proof: String, world_uid: String) -> bool:
	var owner := str(data.get("proof", ""))
	if owner.is_empty() and data.has("token"):
		owner = PlayerToken.proof(str(data["token"]), world_uid)
	return owner.is_empty() or owner == p_proof


## Vrai si, à l'heure `now_ms`, il peut encore prendre, poser ou appeler un radeau :
## WS.RAFT_ACTIONS_BURST d'un coup, puis WS.RAFT_ACTIONS_RATE par seconde.
func takes_raft_turn(now_ms: int) -> bool:
	_raft_turns = minf(_raft_turns + maxi(now_ms - _raft_turns_ms, 0) / 1000.0 * WS.RAFT_ACTIONS_RATE, WS.RAFT_ACTIONS_BURST)
	_raft_turns_ms = now_ms
	if _raft_turns < 1.0:
		return false
	_raft_turns -= 1.0
	return true


## Vrai si, à l'heure `now_ms`, on peut redire à tous ce qu'il porte (WS.EQUIP_TOLD_…).
func takes_worn_turn(now_ms: int) -> bool:
	_worn_turns = minf(_worn_turns + maxi(now_ms - _worn_turns_ms, 0) / 1000.0 * WS.EQUIP_TOLD_RATE, WS.EQUIP_TOLD_BURST)
	_worn_turns_ms = now_ms
	if _worn_turns < 1.0:
		return false
	_worn_turns -= 1.0
	return true


## Regard reçu du client (valeurs bornées).
func set_look(p_yaw: float, p_pitch: float) -> void:
	if is_finite(p_yaw) and is_finite(p_pitch):
		yaw = wrapf(p_yaw, -PI, PI)
		pitch = clampf(p_pitch, -PI / 2.0, PI / 2.0)


## Choix de ce qu'il tient, reçu du client : un bloc posable (ou illimité, comme
## le totem), un objet qui se tient, ou AIR ; toute autre valeur vide la main.
func set_held_choice(entry: Variant) -> void:
	held_choice = Hotbar.held_of(entry, inventory.items_registry)


## Ce que les autres voient dans sa main : le bloc (id) ou l'objet (clé) choisi s'il en a
## au moins un (ou s'il est illimité), sinon AIR. Le dernier posé ou mangé, elle se vide.
func held_entry() -> Variant:
	return Hotbar.shown_in_hand(held_choice, inventory)


## Position sur un radeau reçue du client (id, pieds dans son repère), déjà
## vérifiée par le serveur (GameServer.raft_position_valid) ; sinon id 0. `owner` :
## clé du propriétaire du radeau, pour la sauvegarde.
func set_raft_position(id: int, local: Vector3, owner := "") -> void:
	if raft_id != 0:
		var on_deck := Vector2(local.x - raft_local.x, local.z - raft_local.z).length()
		_restate_step(on_deck if id == raft_id else _world_step)
	waits_aboard = false
	waits_ashore = false
	raft_id = id
	raft_local = local if id != 0 else Vector3.ZERO
	raft_owner = owner if id != 0 else ""


## Posé à bord à l'instant : on y attend son premier rapport.
func wait_aboard(now_ms: int) -> void:
	waits_aboard = true
	_waits_until_ms = now_ms + int(WS.BODY_TELEPORT_GRACE * 1000.0)


## Posé à terre à l'instant (`position`), parti de `left` : on y attend son premier rapport.
func wait_ashore(left: Vector3, now_ms: int) -> void:
	waits_ashore = true
	_left = left
	_waits_until_ms = now_ms + int(WS.BODY_TELEPORT_GRACE * 1000.0)


## Vrai si `pos`, où il dit être à l'heure `now_ms`, date d'avant son déplacement : plus près
## d'où il est parti que d'où on l'a posé. Sinon il y est, ou il en vient déjà (en vol, un
## paquet perdu et le premier rapport est loin de l'arrivée) : l'attente finit ici.
func is_an_old_report(pos: Vector3, now_ms: int) -> bool:
	if waits_ashore:
		var off := pos.distance_to(position)
		waits_ashore = off > WS.BODY_TELEPORT_ACK_DISTANCE and pos.distance_to(_left) < off and not has_waited_enough(now_ms)
	return waits_ashore


## Vrai si, après tout ce temps, un rapport parti d'ailleurs n'est plus un ancien.
func has_waited_enough(now_ms: int) -> bool:
	return now_ms >= _waits_until_ms


## État envoyé aux autres joueurs : [peer_id, position, yaw, pitch, ce qu'il tient
## (id de bloc ou clé d'objet),
## radeau sous ses pieds (0 : aucun), position dans le repère du radeau].
func network_state() -> Array:
	return [peer_id, position, yaw, pitch, held_entry(), raft_id, raft_local]


## Position des yeux (pour la portée).
func eye_position() -> Vector3:
	return position + Vector3.UP * WS.PLAYER_EYE_HEIGHT


## Boîte englobante du corps (pour interdire de poser un bloc dans un joueur).
func body_aabb() -> AABB:
	var r := WS.PLAYER_RADIUS
	return AABB(position - Vector3(r, 0.0, r), Vector3(r * 2.0, WS.PLAYER_HEIGHT, r * 2.0))


## À appeler quand le serveur fixe la position (entrée dans la partie,
## GameServer._move_player_to) : les positions envoyées ensuite partent
## de là. Le corps oublie la chute en cours et ignore les rapports encore en
## route depuis l'ancienne place (Body.start_wait).
func start_tracking(now_ms: int) -> void:
	_last_report_ms = now_ms
	_move_budget = 0.0
	_walk_budget = 0.0
	_steps_length.clear()
	_steps_ms.clear()
	_steps_length_sum = 0.0
	_steps_ms_sum = 0
	breath.refill()
	if body != null:
		body.start_wait(position, now_ms / 1000.0, raft_id, raft_local)


## Vitesse horizontale du joueur (blocs/s), estimée d'après les positions
## acceptées : chemin parcouru divisé par le temps, sur les
## WS.ANIMAL_SPEED_WINDOW dernières secondes. Les bêtes s'y fient (un joueur
## est calme à WS.ANIMAL_CALM_SPEED ou moins). Un repositionnement par le
## serveur (start_tracking) n'est pas un déplacement : il repart de 0 ; sans
## nouvelle position, elle retombe d'elle-même. Le client envoie au plus
## WS.POSITION_REPORT_RATE positions par seconde : des rapports arrivés plus
## serrés (la latence varie) valent quand même ce temps-là, sinon un joueur au
## pas ou sur un radeau passerait par moments pour un coureur.
func ground_speed(now_ms: int) -> float:
	var ms := _steps_ms_sum + maxi(now_ms - _last_report_ms, 0)
	var seconds := maxf(ms / 1000.0, _steps_ms.size() / WS.POSITION_REPORT_RATE)
	return _steps_length_sum / maxf(seconds, WS.ANIMAL_SPEED_WINDOW)


## Longueur du dernier déplacement noté, une fois sue la place à bord.
func _restate_step(length: float) -> void:
	if not _steps_length.is_empty():
		_steps_length_sum += length - _steps_length[-1]
		_steps_length[-1] = length


## Note un déplacement horizontal de `length` blocs en `ms` millisecondes, et
## oublie les plus anciens dès que les suivants couvrent la fenêtre à eux
## seuls (des rapports arrivés d'un coup, après un silence, ne comptent
## jamais sans ce silence : pas de fausse course).
func _note_step(length: float, ms: int) -> void:
	_steps_length.append(length)
	_steps_ms.append(ms)
	_steps_length_sum += length
	_steps_ms_sum += ms
	var window := int(WS.ANIMAL_SPEED_WINDOW * 1000.0)
	var old := 0
	while old < _steps_ms.size() - 1 and _steps_ms_sum - _steps_ms[old] >= window:
		_steps_ms_sum -= _steps_ms[old]
		_steps_length_sum -= _steps_length[old]
		old += 1
	if old > 0:
		_steps_ms = _steps_ms.slice(old)
		_steps_length = _steps_length.slice(old)


## Vrai si la vitesse horizontale du joueur est bridée : monde sans vol libre
## (`rules`), et ni passager d'un radeau (`raft_id` ≠ 0) ni à sa barre.
static func horizontal_limited(rules: WorldRules, p_raft_id: int, at_helm: bool) -> bool:
	return rules != null and not rules.free_flight() and p_raft_id == 0 and not at_helm


## Vitesse horizontale permise à pied sans vol libre (blocs/s) :
## WS.VOYAGE_MAX_HORIZONTAL_SPEED, et WS.BODY_HUNGRY_MAX_SPEED le ventre vide
## (le client, prévenu par receive_body, ne court plus). `no_sprint` : voir
## Body.too_hungry_to_run.
func walk_speed_max(rules: WorldRules, no_sprint := WS.BODY_HUNGRY_NO_SPRINT) -> float:
	if body != null and rules != null and rules.appetite_enabled() and Body.too_hungry_to_run(body.appetite, no_sprint):
		return WS.BODY_HUNGRY_MAX_SPEED
	return WS.VOYAGE_MAX_HORIZONTAL_SPEED


## Met à jour la position envoyée par le client. Un déplacement trop rapide
## (téléportation, triche) n'est pas pris d'un coup : la position du serveur
## avance vers la valeur reçue à WS.MAX_REPORTED_SPEED au plus, en temps réel
## (envoyer beaucoup de messages d'un coup n'avance pas plus vite). Elle finit
## donc toujours par rejoindre le joueur (pas de blocage après un
## repositionnement légitime). La réserve de déplacement est plafonnée à
## WS.MAX_REPORT_GAP secondes : se taire un moment ne donne pas le droit de
## sauter loin d'un coup. La première position n'a pas de passe-droit : le
## serveur a déjà fixé le point de départ (start_tracking).
## Garde-fou des règles (jalon 8) : dans un monde sans vol libre (`rules`), à
## pied (ni passager, ni à la barre : `at_helm`), le déplacement HORIZONTAL
## est en plus bridé de la même façon à walk_speed_max : voler ne fait pas
## voyager plus vite qu'en courant, et l'on ne court pas le ventre vide. La
## composante verticale (une chute) n'est jamais bridée par ce garde-fou. Pas
## de remise au sol, pas de message : la position du serveur avance seulement
## moins vite. Le ventre vide, la réserve se remplit moins vite, mais son
## plafond ne baisse pas : la bride vise la course, pas la marche, et un trou
## du réseau en marchant se rattrape d'un coup.
## Renvoie false si la valeur a été bridée ou rejetée.
func accept_reported_position(p: Vector3, now_ms: int, rules: WorldRules = null, at_helm := false) -> bool:
	if not p.is_finite():
		return false
	var target := WorldShape.clamp_to_world(p)
	var elapsed_ms := maxi(now_ms - _last_report_ms, 0)
	var elapsed := elapsed_ms / 1000.0
	_last_report_ms = maxi(now_ms, _last_report_ms)
	var cap := WS.MAX_REPORTED_SPEED * WS.MAX_REPORT_GAP
	_move_budget = minf(_move_budget + WS.MAX_REPORTED_SPEED * elapsed, cap)
	_walk_budget = minf(_walk_budget + walk_speed_max(rules) * elapsed,
		WS.VOYAGE_MAX_HORIZONTAL_SPEED * WS.MAX_REPORT_GAP)
	var accepted := position.distance_to(target) <= _move_budget
	var next := target if accepted else position.move_toward(target, _move_budget)
	if horizontal_limited(rules, raft_id, at_helm):
		var flat := Vector2(next.x - position.x, next.z - position.z)
		var flat_len := flat.length()
		if flat_len > _walk_budget:
			flat *= _walk_budget / flat_len
			next = Vector3(position.x + flat.x, next.y, position.z + flat.y)
			accepted = false
		_walk_budget = maxf(_walk_budget - flat.length(), 0.0)
	_move_budget = maxf(_move_budget - position.distance_to(next), 0.0)
	# À bord, ce qu'il marche sur le pont se saura par set_raft_position : le chemin
	# du radeau n'est pas le sien.
	_world_step = Vector2(next.x - position.x, next.z - position.z).length()
	_note_step(0.0 if raft_id != 0 else _world_step, elapsed_ms)
	position = next
	return accepted


## Sauvegarde du joueur : les champs inconnus lus (_extra), puis les champs
## connus par-dessus.
func to_dict() -> Dictionary:
	var d := _extra.duplicate(true)
	d.merge({
		"nickname": nickname,
		"proof": proof,
		"position": [position.x, position.y, position.z],
		"yaw": yaw,
		# Blocs et objets par clé texte (format 2) ; les entrées inconnues
		# lues restent.
		"inventory": inventory.to_save(),
		"hotbar": Hotbar.to_save(hotbar, hotbar_unknown),
		"home_base": home_base if home_base_unread == null else home_base_unread,
		"journal": journal.to_save(),
		"passages_told": passages_told if passages_told_unread == null else passages_told_unread,
	}, true)
	if not visited_unset:
		d["visited_bases"] = visited.to_save()
	var on_me := equipment_unknown.merged(equipment, true)
	if equipment_unread != null and on_me.is_empty():
		d["equipment"] = equipment_unread
	elif not on_me.is_empty():
		d["equipment"] = on_me
	if body != null:
		d["body"] = body.to_save()
	if glean != null:
		d["glean"] = glean
	if _great_unread != null or not great.is_empty():
		d["great"] = great if _great_unread == null else _great_unread
	var gifts: Variant = animal_gifts.to_save()
	if gifts != null:
		d["animal_gifts"] = gifts
	# Une version d'avant la vie à bord garde ces deux champs sans les lire : la position
	# et la base du moment, notées avec eux, disent s'ils valent encore (load_dict).
	if raft_owner != "":
		d["aboard"] = {"kind": VehicleSave.KIND_RAFT, "owner": raft_owner, "local": [raft_local.x, raft_local.y, raft_local.z],
			"at": d["position"]}
	elif raft_id == WS.ABOARD_TURTLE:
		d["aboard"] = {"kind": GreatBeasts.TURTLE, "local": [raft_local.x, raft_local.y, raft_local.z], "at": d["position"]}
	if home_aboard != "":
		d["home_aboard"] = {"kind": VehicleSave.KIND_RAFT, "owner": home_aboard, "bed": [home_bed.x, home_bed.y, home_bed.z],
			"base": home_base}
	elif home_unread != null:
		d["home_aboard"] = home_unread
	return d


## Place à bord lue dans une sauvegarde : {"owner", "local"}, ou {"turtle", "local"} sur le
## dos de la tortue-île ; {} si l'on n'était pas à bord, sur un véhicule que ce jeu ne
## connaît pas, ou si l'on a été ailleurs depuis (`position`, celle du fichier, n'est plus
## celle notée en partant : une version plus ancienne du jeu) ; la position dans le monde
## sert alors.
static func aboard_of(v: Variant, position: Variant = null) -> Dictionary:
	var on_turtle: bool = v is Dictionary and v.get("kind") is String and v["kind"] == GreatBeasts.TURTLE
	if not on_turtle and (not v is Dictionary or v.get("kind") != VehicleSave.KIND_RAFT or not v.get("owner") is String) \
			or not SaveData.is_numbers(v.get("local"), 3):
		return {}
	var left: Variant = v.get("at")
	if SaveData.is_numbers(left, 3) and SaveData.is_numbers(position, 3) \
			and SaveData.vector_of(left).distance_to(SaveData.vector_of(position)) > SAME_PLACE:
		return {}
	var local := SaveData.vector_of(v["local"])
	return {"turtle": true, "local": local} if on_turtle else {"owner": v["owner"], "local": local}


## Chez-soi à bord lu dans une sauvegarde : {"owner", "bed"}, {} s'il est à terre, sur un
## véhicule que ce jeu ne connaît pas, ou si une version plus ancienne a choisi depuis
## une autre base (`base`, celle du fichier) ; la même, on ne peut pas le savoir.
static func home_aboard_of(v: Variant, base: int) -> Dictionary:
	if not v is Dictionary or v.get("kind") != VehicleSave.KIND_RAFT or not v.get("owner") is String \
			or not SaveData.is_numbers(v.get("bed"), 3):
		return {}
	if base != 0 and base != SaveData.int_of(v.get("base")):
		return {}
	return {"owner": v["owner"], "bed": Vector3i(SaveData.vector_of(v["bed"]))}


func load_dict(d: Dictionary) -> void:
	_extra = SaveData.unknown_fields(d, KNOWN_KEYS)
	var p: Array = d.get("position", [])
	if p.size() == 3:
		position = WorldShape.clamp_to_world(Vector3(float(p[0]), float(p[1]), float(p[2])))
	set_look(float(d.get("yaw", 0.0)), 0.0)
	var inv: Variant = d.get("inventory", {})
	if inv is Dictionary:
		inventory.load_dict(inv)
	hotbar_unknown = {}
	if d.has("hotbar"):
		hotbar = Hotbar.sanitize(d["hotbar"], inventory.items_registry)
		hotbar_unknown = Hotbar.unknown_entries(d["hotbar"], inventory.items_registry)
	else:
		# Joueur d'avant la barre réglable : barre par défaut, complétée par
		# ce qu'il possède déjà.
		var bar := Hotbar.new()
		bar.auto_fill(inventory)
		hotbar = bar.slots
	var on_me: Variant = d.get("equipment")
	equipment_unread = null if on_me == null or on_me is Dictionary else SaveData.as_read(on_me)
	equipment_unknown = Equipment.unknown_entries(on_me, inventory.items_registry)
	equipment = {}
	if on_me is Dictionary:
		for slot: Variant in on_me:
			if not equipment_unknown.has(slot):
				equipment[slot] = on_me[slot]
	home_base = maxi(SaveData.int_of(d.get("home_base")), 0)
	home_base_unread = null if SaveData.is_number(d.get("home_base")) else SaveData.as_read(d.get("home_base"))
	saved_aboard = aboard_of(d.get("aboard"), d.get("position"))
	var home := home_aboard_of(d.get("home_aboard"), home_base)
	home_aboard = home.get("owner", "")
	home_bed = home.get("bed", Vector3i.ZERO)
	var elsewhere: bool = d.get("home_aboard") is Dictionary and d["home_aboard"].get("kind") != VehicleSave.KIND_RAFT
	home_unread = SaveData.as_read(d["home_aboard"]) if elsewhere else null
	journal.load_save(d.get("journal"))
	journal_missing = not d.has("journal") and d.has("position")
	body = Body.from_save(d["body"]) if d.has("body") else null
	glean = SaveData.as_read(d.get("glean"))
	if d.get("great") is Dictionary:
		great = (d["great"] as Dictionary).duplicate(true)
	else:
		_great_unread = d.get("great")
	animal_gifts.load_save(d.get("animal_gifts"))
	visited.load_save(d.get("visited_bases"))
	visited_unset = not d.has("visited_bases")
	passages_told = maxi(SaveData.int_of(d.get("passages_told")), 0)
	passages_told_unread = null if SaveData.is_number(d.get("passages_told")) else SaveData.as_read(d.get("passages_told"))
