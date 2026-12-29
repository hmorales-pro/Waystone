class_name ImageScene
extends Node3D
## Le lieu de l'essai de l'image : un coin du jeu tel qu'on le voit en partie
## (relief, forêt, prairie, mer, terres lointaines, une cabane et son feu, le
## Passeur), toujours le même. Aucun monde n'est créé, aucun serveur, rien n'est
## sauvegardé : tout vient d'une seed fixe et de quelques blocs en mémoire.
##
## Porte les mêmes champs que scenes/game.gd là où l'allure les demande
## (Allure.preparer_scene).

const PLAYER := preload("res://client/player.tscn")
const WALKER := preload("res://client/image/image_walker.gd")

var world: World
var local_player: Player
var remote_players := {}
var rafts := {}
## La houle qu'une partie donne à l'eau, ici figée : la mesure compte ce qu'elle coûte.
var swell_sea := Swell.waves(0.0, Vector2(0.6, 0.5))
var sky: SkyController
var sun: DirectionalLight3D
var block_lights: BlockLights
var vein_field: VeinField
var animal_field: AnimalField
var allure_data: AllureDonnees
var relief_view: ReliefView
var forest: ForetView
var surface_props: SurfaceProps
var _environment: Environment


func _ready() -> void:
	name = "ImageScene"
	var allure := VisualSettings.allure()
	_light()
	world = World.new()
	world.name = "World"
	add_child(world)
	var shape := WorldShape.new(WS.IMAGE_TRIAL_SEED)
	var look := WS.IMAGE_TRIAL_LOOK
	world.setup(WS.IMAGE_TRIAL_SEED, Prechauffe.cabane(shape, ReliefView.key_of(floori(look.x), floori(look.z))))
	relief_view = ReliefView.new()
	relief_view.name = "ReliefView"
	relief_view.world = world
	relief_view.hurry = true
	world.relief = relief_view
	add_child(relief_view)
	allure.regler_environnement(_environment, sun)
	sky.allure = allure
	allure_data = AllureDonnees.new()
	allure_data.allure = allure
	allure_data.sky = sky
	add_child(allure_data)
	forest = ForetView.new()
	forest.world = world
	forest.allure = allure
	forest.presse = true
	add_child(forest)
	relief_view.forest = forest
	var far_sea: MerLointaine = null
	if allure.matiere_large() != null:
		far_sea = MerLointaine.new()
		far_sea.material_override = allure.matiere_large()
		add_child(far_sea)
	if VisualSettings.props_enabled():
		surface_props = SurfaceProps.new()
		surface_props.world = world
		add_child(surface_props)
	block_lights = BlockLights.new()
	block_lights.world = world
	block_lights.sky = sky
	add_child(block_lights)
	vein_field = VeinField.new()
	vein_field.world = world
	vein_field.sky = sky
	add_child(vein_field)
	animal_field = AnimalField.new()
	add_child(animal_field)
	_place_player()
	for n: Node in [relief_view, forest, allure_data, block_lights, vein_field, far_sea, surface_props]:
		if n != null:
			n.set("player", local_player)
	vein_field.waystones = local_player.waystones
	allure_data.waystones = local_player.waystones
	local_player.camera.far = maxf(local_player.camera.far, MerLointaine.DEHORS)
	var post := allure.post_traitement()
	if post != null:
		local_player.camera.add_child(post)
	sky.sync_time(WS.IMAGE_TRIAL_TIME)
	allure.preparer_scene(self)
	allure.presser(true)


## Le ciel, le soleil et la lune de scenes/game.tscn, puis les réglages de la
## qualité choisie.
func _light() -> void:
	_environment = Environment.new()
	_environment.background_mode = Environment.BG_SKY
	_environment.sky = Sky.new()
	_environment.sky.sky_material = ProceduralSkyMaterial.new()
	var we := WorldEnvironment.new()
	we.environment = _environment
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	add_child(sun)
	var moon := DirectionalLight3D.new()
	moon.visible = false
	add_child(moon)
	sky = SkyController.new()
	sky.sun = sun
	sky.moon = moon
	sky.world_environment = we
	add_child(sky)
	VisualSettings.apply_rendering(sun)
	MidPolyStyle.apply_environment(_environment, sun)


func _place_player() -> void:
	local_player = PLAYER.instantiate()
	local_player.set_script(WALKER)
	local_player.world = world
	local_player.sky = sky
	local_player.inventory = Inventory.new()
	local_player.vehicles_root = self
	add_child(local_player)
	var eye := WS.IMAGE_TRIAL_EYE
	var look := WS.IMAGE_TRIAL_LOOK
	eye.y += ReliefMesh.surface_y(world.shape, eye.x, eye.z)
	look.y += ReliefMesh.surface_y(world.shape, look.x, look.z)
	var d := look - eye
	local_player.global_position = eye - Vector3(0, WS.PLAYER_EYE_HEIGHT, 0)
	local_player.rotation.y = atan2(-d.x, -d.z)
	local_player.head.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())
	local_player.camera.fov = WS.IMAGE_TRIAL_FOV
	local_player.camera.make_current()


## Passe au réglage allégé, sans rien rebâtir : ombres et shaders.
func lighten() -> void:
	VisualSettings.lighten()
	VisualSettings.apply_rendering(sun)
	var allure := VisualSettings.allure()
	allure.regler_environnement(_environment, sun)
	allure.revoir_matieres()
	forest.revoir_distances()


## Part bâtie (0 à 1).
func progress() -> float:
	return (relief_view.shown_part() + forest.avancement()) * 0.5


## Vrai quand tout ce qui se voit est là.
func is_whole() -> bool:
	return progress() >= 1.0 and relief_view.is_idle() and forest.is_idle() and VisualSettings.allure().prete() \
		and (surface_props == null or surface_props.is_idle())


## La scène est bâtie, ou l'on n'attend plus : plus rien ne se presse.
func settle() -> void:
	relief_view.hurry = false
	forest.presse = false
	VisualSettings.allure().presser(false)


## Efface tout, tout de suite. Le terrain d'abord : Voxel Tools y travaille encore
## (voir Game.quit_to_menu).
func clear() -> void:
	process_mode = Node.PROCESS_MODE_DISABLED # plus rien ne lit ce qui s'en va
	local_player.free()
	local_player = null
	world.free()
	queue_free()
