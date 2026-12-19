class_name ServerPlayer
extends RefCounted
## État d'un joueur connu du serveur : c'est lui qui fait foi.

var peer_id: int
## Identifiant stable pour la sauvegarde (players/<key>.json).
## Provisoire : l'hôte est « hote », les autres « joueur_<jeton> » (jeton
## aléatoire gardé par le client, voir Session.get_player_token), ou
## « invite_<n° de connexion> » sans jeton valide. Le jalon 3
## remplacera ça par un pseudo choisi par le joueur.
var key: String
var position := Vector3.ZERO
var inventory := Inventory.new()
var _last_report_ms := 0
## Distance que le joueur a le droit de parcourir d'ici la prochaine position
## (blocs) : elle se remplit avec le temps réel écoulé, pas par message.
var _move_budget := 0.0


func _init(p_peer_id: int, p_key: String) -> void:
	peer_id = p_peer_id
	key = p_key


## Clé de sauvegarde d'un joueur. Le jeton vient du client : il n'est accepté
## que s'il est sûr comme nom de fichier, sinon on se rabat sur le n° de
## connexion (qui change à chaque connexion).
static func key_for(p_peer_id: int, token: String) -> String:
	if p_peer_id == WS.SERVER_PEER_ID:
		return "hote"
	if PlayerToken.is_valid(token):
		return "joueur_" + token
	# Préfixe différent : ne peut pas croiser la clé d'un jeton.
	return "invite_%d" % p_peer_id


## Position des yeux (pour la portée).
func eye_position() -> Vector3:
	return position + Vector3.UP * WS.PLAYER_EYE_HEIGHT


## Boîte englobante du corps (pour interdire de poser un bloc dans un joueur).
func body_aabb() -> AABB:
	var r := WS.PLAYER_RADIUS
	return AABB(position - Vector3(r, 0.0, r), Vector3(r * 2.0, WS.PLAYER_HEIGHT, r * 2.0))


## À appeler quand le serveur fixe la position (entrée dans la partie) : les
## positions envoyées ensuite partent de là.
func start_tracking(now_ms: int) -> void:
	_last_report_ms = now_ms
	_move_budget = 0.0


## Met à jour la position envoyée par le client. Un déplacement trop rapide
## (téléportation, triche) n'est pas pris d'un coup : la position du serveur
## avance vers la valeur reçue à WS.MAX_REPORTED_SPEED au plus, en temps réel
## (envoyer beaucoup de messages d'un coup n'avance pas plus vite). Elle finit
## donc toujours par rejoindre le joueur (pas de blocage après un
## repositionnement légitime). La réserve de déplacement est plafonnée à
## WS.MAX_REPORT_GAP secondes : se taire un moment ne donne pas le droit de
## sauter loin d'un coup. La première position n'a pas de passe-droit : le
## serveur a déjà fixé le point de départ (start_tracking).
## Renvoie false si la valeur a été bridée ou rejetée.
func accept_reported_position(p: Vector3, now_ms: int) -> bool:
	if not p.is_finite():
		return false
	var target := WorldShape.clamp_to_world(p)
	var elapsed := maxf((now_ms - _last_report_ms) / 1000.0, 0.0)
	_last_report_ms = maxi(now_ms, _last_report_ms)
	var cap := WS.MAX_REPORTED_SPEED * WS.MAX_REPORT_GAP
	_move_budget = minf(_move_budget + WS.MAX_REPORTED_SPEED * elapsed, cap)
	var dist := position.distance_to(target)
	if dist <= _move_budget:
		_move_budget -= dist
		position = target
		return true
	position = position.move_toward(target, _move_budget)
	_move_budget = 0.0
	return false


func to_dict() -> Dictionary:
	return {
		"position": [position.x, position.y, position.z],
		"inventory": inventory.to_dict(),
	}


func load_dict(d: Dictionary) -> void:
	var p: Array = d.get("position", [])
	if p.size() == 3:
		position = WorldShape.clamp_to_world(Vector3(float(p[0]), float(p[1]), float(p[2])))
	var inv: Variant = d.get("inventory", {})
	if inv is Dictionary:
		inventory.load_dict(inv)
