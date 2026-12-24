extends Player
## Le Passeur de l'essai de l'image (ImageScene) : posé là, il ne prend ni la
## souris, ni les touches, n'a pas de poids et ne charge pas le terrain. Sans
## class_name : personne d'autre ne l'emploie.


func _ready() -> void:
	super()
	$VoxelViewer.free()
	camera_rig.set_preferred(CameraRig.Mode.FIRST)
	camera_rig.set_arms_shown(false)
	interaction.process_mode = Node.PROCESS_MODE_DISABLED
	set_process_unhandled_input(false)


func set_mouse_captured(_captured: bool) -> void:
	pass


func _process(_delta: float) -> void:
	pass


func _physics_process(_delta: float) -> void:
	pass
