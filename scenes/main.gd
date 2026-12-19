extends Control
## Menu principal : Solo, Héberger, Rejoindre.

const GAME_SCENE := "res://scenes/game.tscn"

@onready var nickname_edit: LineEdit = %Nickname
@onready var world_name_edit: LineEdit = %WorldName
@onready var seed_edit: LineEdit = %Seed
@onready var address_edit: LineEdit = %Address
@onready var status_label: Label = %Status

var _connecting := false


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	nickname_edit.max_length = WS.NICKNAME_MAX_LENGTH
	nickname_edit.text = Session.get_nickname()
	world_name_edit.text = WS.DEFAULT_WORLD_NAME
	address_edit.text = Session.address
	world_name_edit.text_changed.connect(func(_t: String) -> void: _refresh_status())
	%SoloButton.pressed.connect(_on_solo)
	%HostButton.pressed.connect(_on_host)
	%JoinButton.pressed.connect(_on_join)
	%QuitButton.pressed.connect(func() -> void: get_tree().quit())
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_on_connection_failed)
	_refresh_status()
	if not Session.last_error.is_empty():
		status_label.text = Session.last_error
		Session.last_error = ""


func _world_name() -> String:
	var n := world_name_edit.text.strip_edges().validate_filename()
	return n if not n.is_empty() else WS.DEFAULT_WORLD_NAME


func _refresh_status() -> void:
	if WorldSave.exists(_world_name()):
		status_label.text = "Le monde « %s » existe : il sera repris (la seed saisie est ignorée)." % _world_name()
		var v := WorldSave.stored_worldgen_version(_world_name())
		if v >= 0:
			var notice := WorldSave.version_notice(v)
			if not notice.is_empty():
				status_label.text += "\n" + notice
	else:
		status_label.text = "Nouveau monde. Seed vide = aléatoire."


func _set_buttons_enabled(enabled: bool) -> void:
	for b in [%SoloButton, %HostButton, %JoinButton]:
		b.disabled = not enabled


## Enregistre le pseudo saisi. Renvoie false (avec un message) s'il est invalide.
func _apply_nickname() -> bool:
	if Session.set_nickname(nickname_edit.text):
		nickname_edit.text = Session.get_nickname()
		return true
	status_label.text = "Pseudo invalide : %d à %d caractères (lettres, chiffres, espaces, « - », « _ »)." \
		% [WS.NICKNAME_MIN_LENGTH, WS.NICKNAME_MAX_LENGTH]
	return false


func _on_solo() -> void:
	if not _apply_nickname():
		return
	Session.start_solo(_world_name(), SeedUtil.parse(seed_edit.text))
	get_tree().change_scene_to_file(GAME_SCENE)


func _on_host() -> void:
	if not _apply_nickname():
		return
	var err := Session.start_host(_world_name(), SeedUtil.parse(seed_edit.text))
	if err != OK:
		status_label.text = "Impossible d'ouvrir le port %d (erreur %d)." % [WS.DEFAULT_PORT, err]
		return
	get_tree().change_scene_to_file(GAME_SCENE)


## On reste sur le menu pendant la connexion : la partie ne se charge qu'une
## fois l'hôte joignable.
func _on_join() -> void:
	if not _apply_nickname():
		return
	var address := address_edit.text.strip_edges()
	var err := Session.join(address)
	if err != OK:
		status_label.text = "Connexion impossible (erreur %d)." % err
		return
	_connecting = true
	_set_buttons_enabled(false)
	status_label.text = "Connexion à %s…" % address


func _on_connected() -> void:
	if _connecting:
		_connecting = false
		get_tree().change_scene_to_file(GAME_SCENE)


func _on_connection_failed() -> void:
	if not _connecting:
		return
	_connecting = false
	Session.stop()
	_set_buttons_enabled(true)
	status_label.text = "Impossible de joindre l'hôte (adresse, port %d ou pare-feu ?)." % WS.DEFAULT_PORT
