class_name ServerPlayer
extends RefCounted
## État d'un joueur connu du serveur : c'est lui qui fait foi.

var peer_id: int
## Identifiant stable pour la sauvegarde (players/<key>.json).
## Provisoire : l'hôte est « hote », les autres « joueur_<peer> ». Le jalon 3
## remplacera ça par un pseudo choisi par le joueur.
var key: String
var position := Vector3.ZERO
var inventory := Inventory.new()
var _last_report_ms := 0


func _init(p_peer_id: int, p_key: String) -> void:
	peer_id = p_peer_id
	key = p_key


static func key_for_peer(p_peer_id: int) -> String:
	return "hote" if p_peer_id == WS.SERVER_PEER_ID else "joueur_%d" % p_peer_id


## Position des yeux (pour la portée).
func eye_position() -> Vector3:
	return position + Vector3.UP * WS.PLAYER_EYE_HEIGHT


## Boîte englobante du corps (pour interdire de poser un bloc dans un joueur).
func body_aabb() -> AABB:
	var r := WS.PLAYER_RADIUS
	return AABB(position - Vector3(r, 0.0, r), Vector3(r * 2.0, WS.PLAYER_HEIGHT, r * 2.0))


## Met à jour la position envoyée par le client. Un déplacement trop rapide
## (téléportation, triche) n'est pas pris d'un coup : la position du serveur
## avance vers la valeur reçue à WS.MAX_REPORTED_SPEED au plus. Elle finit donc
## toujours par rejoindre le joueur (pas de blocage après un repositionnement
## légitime). Renvoie false si la valeur a été bridée ou rejetée.
func accept_reported_position(p: Vector3, now_ms: int) -> bool:
	if not p.is_finite():
		return false
	var target := WorldShape.clamp_to_world(p)
	var first := _last_report_ms == 0
	var dt := maxf((now_ms - _last_report_ms) / 1000.0, 1.0 / WS.POSITION_REPORT_RATE)
	_last_report_ms = now_ms
	var max_step := WS.MAX_REPORTED_SPEED * dt
	if first or position.distance_to(target) <= max_step:
		position = target
		return true
	position = position.move_toward(target, max_step)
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
