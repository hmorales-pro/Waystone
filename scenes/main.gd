extends Control
## Menu principal : Solo, Héberger, Rejoindre.

const GAME_SCENE := "res://scenes/game.tscn"

@onready var world_name_edit: LineEdit = %WorldName
@onready var seed_edit: LineEdit = %Seed
@onready var address_edit: LineEdit = %Address
@onready var status_label: Label = %Status


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	world_name_edit.text = WS.DEFAULT_WORLD_NAME
	address_edit.text = "127.0.0.1"
	world_name_edit.text_changed.connect(func(_t: String) -> void: _refresh_status())
	%SoloButton.pressed.connect(_on_solo)
	%HostButton.pressed.connect(_on_host)
	%JoinButton.pressed.connect(_on_join)
	%QuitButton.pressed.connect(func() -> void: get_tree().quit())
	_refresh_status()


func _world_name() -> String:
	var n := world_name_edit.text.strip_edges().validate_filename()
	return n if not n.is_empty() else WS.DEFAULT_WORLD_NAME


func _refresh_status() -> void:
	if WorldSave.exists(_world_name()):
		status_label.text = "Le monde « %s » existe : il sera repris (la seed saisie est ignorée)." % _world_name()
	else:
		status_label.text = "Nouveau monde. Seed vide = aléatoire."


func _on_solo() -> void:
	Session.start_solo(_world_name(), SeedUtil.parse(seed_edit.text))
	get_tree().change_scene_to_file(GAME_SCENE)


func _on_host() -> void:
	var err := Session.start_host(_world_name(), SeedUtil.parse(seed_edit.text))
	if err != OK:
		status_label.text = "Impossible d'ouvrir le port %d (erreur %d)." % [WS.DEFAULT_PORT, err]
		return
	get_tree().change_scene_to_file(GAME_SCENE)


func _on_join() -> void:
	var err := Session.join(address_edit.text.strip_edges())
	if err != OK:
		status_label.text = "Connexion impossible (erreur %d)." % err
		return
	get_tree().change_scene_to_file(GAME_SCENE)
