extends SceneTree
## Planche de ce qui se tient et se porte (à l'écran) :
##   godot --path . --resolution 1600x900 -s tools/objets.gd -- --out=DOSSIER
## passeurs.png : un Passeur par objet, de près ; dix_blocs.png : les mêmes à dix blocs,
## en couleurs puis en gris ; sur_soi.png : lanterne et bottes ; bras.png : la vue subjective ; icones.png. À regarder si on
## touche à ItemMesh, ToolMesh ou à la façon de les tenir.

const FOND := Color("9db8b0")
const PAS := 1.25
const DE_BIAIS := 0.7

var out := "/tmp"
var _camera: Camera3D
var _passeurs: Array[Passeur] = []


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(out)
	_jouer.call_deferred()


func _jouer() -> void:
	var objets: Array[String] = []
	for k in Items.keys():
		if Items.goes_in_bar(k):
			objets.append(k)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = FOND
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.55
	root.add_child(env)
	var soleil := DirectionalLight3D.new()
	soleil.rotation = Vector3(-0.9, 0.7, 0.0)
	root.add_child(soleil)
	_camera = Camera3D.new()
	root.add_child(_camera)
	for i in objets.size():
		var p := Passeur.new()
		p.setup(Appearance.from_nickname("Passeur %d" % i))
		p.set_held(objets[i])
		var place := Node3D.new() # le corps se tourne de lui-même dans son parent
		root.add_child(place)
		place.position = Vector3((i - (objets.size() - 1) * 0.5) * PAS, 0.0, 0.0)
		place.rotation.y = PI + DE_BIAIS
		place.add_child(p)
		_passeurs.append(p)
	for i in 10:
		for p in _passeurs:
			p.update_motion(0.05, {"velocity": Vector3.ZERO, "on_ground": true, "look_yaw": PI + DE_BIAIS})
	_camera.fov = 40.0
	_camera.position = Vector3(0.0, 1.4, objets.size() * PAS * 0.8)
	_camera.look_at(Vector3(0.0, 0.85, 0.0))
	var pres := await _prise()
	pres.get_region(Rect2i(0, pres.get_height() / 4, pres.get_width(), pres.get_height() / 2)).save_png(out + "/passeurs.png")
	# À dix blocs, l'image du jeu (focale 80), recadrée en son milieu.
	_camera.fov = WS.FP_VIEW_FOV
	_camera.position = Vector3(0.0, 1.6, 10.0)
	_camera.look_at(Vector3(0.0, 0.9, 0.0))
	var loin := await _prise()
	var bande := loin.get_region(Rect2i(0, loin.get_height() * 2 / 5, loin.get_width(), loin.get_height() / 4))
	var gris := bande.duplicate() as Image
	gris.convert(Image.FORMAT_L8)
	gris.convert(bande.get_format())
	var deux := Image.create(bande.get_width(), bande.get_height() * 2, false, bande.get_format())
	deux.blit_rect(bande, Rect2i(Vector2i.ZERO, bande.get_size()), Vector2i.ZERO)
	deux.blit_rect(gris, Rect2i(Vector2i.ZERO, gris.get_size()), Vector2i(0, bande.get_height()))
	deux.save_png(out + "/dix_blocs.png")
	for p in _passeurs:
		p.visible = false
	# Ce qui se porte : de face, de trois quarts, de côté, de dos, en marche ; et sans rien.
	for i in mini(_passeurs.size(), 6):
		var p := _passeurs[i]
		p.visible = true
		p.set_held(Blocks.AIR)
		p.set_worn({} if i == 5 else {WS.EQUIP_BELT: "waystone:pocket_lantern", WS.EQUIP_FEET: "waystone:walking_boots"})
		var tourne: float = PI + [0.0, 0.8, 1.6, PI, 0.6, 0.6][i]
		(p.get_parent() as Node3D).rotation.y = tourne
		(p.get_parent() as Node3D).position = Vector3((i - 2.5) * PAS, 0.0, 0.0)
		for j in 14:
			p.update_motion(0.05, {"velocity": Basis(Vector3.UP, tourne) * Vector3(0, 0, -4.0) if i == 4 else Vector3.ZERO, "on_ground": true, "look_yaw": tourne})
	_camera.fov = 26.0
	_camera.position = Vector3(0.0, 1.1, 8.6)
	_camera.look_at(Vector3(0.0, 0.8, 0.0))
	(await _prise()).save_png(out + "/sur_soi.png")
	for p in _passeurs:
		p.visible = false
	# Les bras : une vue par objet.
	var bras := FirstPersonArms.new()
	bras.setup(Appearance.from_nickname("Passeur 1"))
	_camera.add_child(bras)
	var planche: Image = null
	for i in objets.size():
		bras.set_held(objets[i])
		for j in 12:
			bras.update_motion(0.05, {"on_ground": true})
		var vue := await _prise()
		vue.resize(vue.get_width() / 3, vue.get_height() / 3, Image.INTERPOLATE_LANCZOS)
		if planche == null:
			planche = Image.create(vue.get_width() * 3, vue.get_height() * ceili(objets.size() / 3.0), false, vue.get_format())
		planche.blit_rect(vue, Rect2i(Vector2i.ZERO, vue.get_size()), Vector2i(i % 3 * vue.get_width(), i / 3 * vue.get_height()))
	planche.save_png(out + "/bras.png")
	var icones := Image.create(Items.keys().size() * 100, 100, false, Image.FORMAT_RGBA8)
	icones.fill(Color("f7eedc"))
	for i in Items.keys().size():
		var look := ItemIcons.look_of(Items.keys()[i])
		var img := ItemIcons.build_image(look["shape"], look["color"])
		img.clear_mipmaps()
		img.resize(88, 88, Image.INTERPOLATE_LANCZOS)
		icones.blend_rect(img, Rect2i(0, 0, 88, 88), Vector2i(i * 100 + 6, 6))
	icones.save_png(out + "/icones.png")
	quit()


func _prise() -> Image:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()
