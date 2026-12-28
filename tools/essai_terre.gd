extends SceneTree
## Banc de la terre creusée et posée : les mêmes trous, tranchées, marches, galerie,
## falaise, plage, neige, tas et maison, photographiés dans le même monde, pour
## comparer des façons de MONTRER le sol (ShownGround, ReliefMesh et leur matière).
##   godot --path . --resolution 1280x720 -s tools/essai_terre.gd -- --out=DOSSIER
##     [--scenes=a_bloc,f]   celles dont le nom commence ainsi ; toutes sans cette option
##     [--qualite=basse|moyenne|haute] [--heure=0.40] [--champ=66] [--relief=0]
##     [--oeil=a,plafond,b,haut,a,y,b]   un autre œil et sa visée (voir SCENES)
##     [--planche=FICHIER.png]   toutes les images de DOSSIER sur une feuille
## Plusieurs essais côte à côte (une ligne par scène, sans ouvrir le jeu) :
##   godot --path . -s tools/essai_terre.gd -- --planche=FICHIER.png --dossiers=A,B [--noms=avant,après]
## Temps, triangles et formes, sans écran (quelques secondes) :
##   godot --headless --path . -s tools/essai_terre.gd -- --mesure
## Chaque scène change des blocs par World.apply_block_change, comme le fait le serveur,
## puis remet tout en place : lancée seule ou avec les autres, son image est la même, au
## vent près.

const GRAINE := 183137
const NOM := "__terre"

## Lieux : colonne et hauteur de son sol (premier vide), sens « devant » (ce que
## regarde l'œil). Hors des zones de pierre et des rochers de filon (_verifier).
const LIEUX := {
	"pre": [Vector3i(762, 69, 1106), Vector2i(0, 1)], # tout plat, sans arbre
	"grand": [Vector3i(744, 69, 1064), Vector2i(1, 0)],
	"pente": [Vector3i(717, 89, 943), Vector2i(0, -1)], # au pied : huit blocs de haut en six
	"falaise": [Vector3i(619, 99, 722), Vector2i(0, 1)], # un gisement affleure
	"plage": [Vector3i(762, 64, 1168), Vector2i(1, 0)], # l'eau commence trois blocs devant
	"neige": [Vector3i(548, 125, 542), Vector2i(0, -1)], # il n'y en a que sur des sommets raides
	"arbre": [Vector3i(765, 71, 1256), Vector2i(1, 0)], # le pied d'un arbre seul, sur du plat ; il tombe devant
}

## nom -> [lieu, ce qui change, œil, visée, ce que l'on regarde, repère de visée].
## Dans le repère du lieu : à droite, en hauteur, devant (blocs, depuis le milieu de
## sa colonne). Œil : Vector4(droite, plafond, devant, hauteur des yeux) ; ses pieds
## sont sur le sol montré le plus haut sous `plafond`.
const SCENES := {
	"a_bloc": ["pre", "_un_bloc", Vector4(0.5, 9, -2.3, 1.6), Vector3(0.0, -0.6, 0.1), "un bloc d'herbe retiré"],
	"b_trou": ["pre", "_trou", Vector4(0.45, 9, -1.5, 1.7), Vector3(0.0, -1.4, 0.0), "un trou de 1 × 1, trois de fond"],
	"b_trou_dedans": ["pre", "_trou", Vector4(0.0, -2, -0.15, 1.0), Vector3(0.1, -0.5, 0.6), "le même, du fond"],
	"c_fosse_1": ["pre", "_fosse_1", Vector4(0.8, 9, -3.6, 1.7), Vector3(0.0, -0.9, 0.1), "une fosse de 3 × 3, un de fond"],
	"c_fosse_2": ["pre", "_fosse_2", Vector4(0.7, 9, -3.0, 1.9), Vector3(0.0, -1.5, 0.2), "la même, deux de fond"],
	"c_fosse_dedans": ["pre", "_fosse_2", Vector4(-0.8, -1, -0.9, 1.6), Vector3(1.6, -1.1, 1.6), "la même, du dedans"],
	"c_fosse_planches": ["pre", "_fosse_planches", Vector4(1.4, 9, -3.2, 1.8), Vector3(0.0, -1.1, 0.1), "une fosse à moitié couverte de planches"],
	"d_tranchee": ["pre", "_tranchee", Vector4(1.3, 9, -3.9, 1.9), Vector3(0.0, -0.9, 0.4), "une tranchée d'un de large, six de long"],
	"d_tranchee_mur": ["pre", "_tranchee_mur", Vector4(1.7, 9, -2.6, 1.8), Vector3(0.0, -0.4, 1.2), "un mur de planches debout dans une tranchée"],
	"e_marches": ["pente", "_marches", Vector4(1.9, 9, -2.8, 1.7), Vector3(0.4, 1.2, 2.6), "des marches taillées dans une pente"],
	"f_galerie": ["pente", "_galerie", Vector4(0.5, 9, -3.0, 1.6), Vector3(0.0, 0.9, 1.8), "une galerie de deux de haut, du dehors"],
	"f_galerie_dedans": ["pente", "_galerie", Vector4(0.0, 1, 3.2, 1.45), Vector3(0.0, 0.8, 8.0), "la même, du dedans"],
	"f_galerie_jour": ["pente", "_galerie", Vector4(0.0, 1, 7.4, 1.45), Vector3(0.0, 0.9, 0.0), "la même, vers le jour"],
	"g_falaise": ["falaise", "_falaise", Vector4(0.8, 9, -4.0, 1.7), Vector3(0.0, 0.6, 0.6), "une falaise entamée, son charbon à nu"],
	"g_falaise_cote": ["falaise", "_falaise", Vector4(3.4, 9, -3.6, 1.7), Vector3(-0.3, 0.6, 0.6), "la même, de côté"],
	"h_plage": ["plage", "_plage", Vector4(1.6, 9, -2.6, 1.8), Vector3(0.0, -0.7, 1.4), "une fosse dans le sable, un bord à la mer"],
	"i_neige": ["neige", "_neige", Vector4(0.8, 9, -3.4, 3.0), Vector3(0.3, -1.2, 0.5), "une fosse et un trou dans la neige"],
	"j_rangee": ["pre", "_rangee", Vector4(0.6, 9, -3.6, 1.6), Vector3(0.0, 0.1, 0.6), "un bloc de terre posé, une rangée"],
	"j_mur_tas": ["pre", "_mur_tas", Vector4(0.4, 9, -4.8, 1.6), Vector3(0.0, 0.5, 0.8), "un mur de deux de haut, un tas"],
	"k_maison": ["pre", "_maison", Vector4(-2.6, 9, -4.6, 1.7), Vector3(0.0, 0.0, 1.0), "une maison sur un sol creusé"],
	"k_maison_dedans": ["pre", "_maison", Vector4(-0.9, 0, 1.1, 1.5), Vector3(0.9, -1.5, 2.9), "la même, du dedans"],
	"k_totem": ["pre", "_totem", Vector4(3.0, 9, -0.7, 2.0), Vector3(0.0, -1.0, 0.0), "un totem au bord d'un trou, une lanterne au fond"],
	"k_arbre": ["arbre", "_au_pied", Vector4(3.6, 9, -1.4, 1.7), Vector3(0.0, -0.2, 0.7), "un arbre, un trou de deux de fond contre son pied"],
	"k_arbre_abattu": ["arbre", "_abattu", Vector4(6.4, 9, -0.6, 2.2), Vector3(0.0, 0.0, 2.6), "le même, abattu : il se couche en travers du trou"],
	"k_arbre_souche": ["arbre", "_souche", Vector4(3.0, 9, -1.2, 1.7), Vector3(0.0, -0.3, 0.7), "ce qu'il en reste : une souche au bord d'un trou"],
	"l_partout": ["grand", "_partout", Vector4(3.0, 9, -20.0, 6.0), Vector3(0.0, -0.5, 0.0), "vingt trous, vus de 20 blocs"],
	"m_vise_bord": ["pre", "_fosse_1", Vector4(0.6, 9, -4.0, 1.6), Vector3(0.9, -0.5, -1.75), "le bloc visé au bord d'une fosse", true],
	"m_vise_paroi": ["pre", "_fosse_2", Vector4(0.6, 9, -2.9, 1.6), Vector3(0.0, -1.2, 1.6), "le bloc visé dans la paroi", true],
}
const ATTENTE_MS := 1000 # la carte des hauteurs et le décor se refont après un délai
const TROP_LONG_MS := 90000
const APRES_CHOC := 0.35 # secondes : l'arbre abattu est couché, ses feuilles y sont encore
const TROUS := 20
const RAYON_TROUS := 8
## Planche : largeur d'une vignette, colonnes quand il n'y a qu'un dossier.
const VIGNETTE := Vector2i(640, 360)
const COLONNES := 4

var out := "/tmp/essai_terre"
var voulues := PackedStringArray()
var planche := ""
var dossiers := PackedStringArray()
var noms := PackedStringArray()
var heure := 0.40
var champ := 66.0
var autre_oeil := PackedFloat64Array()
var mesure := false
var world: World
var game: Node
var player: Player
## Lieu de la scène en cours.
var _o := Vector3i.ZERO
var _devant := Vector2i(0, 1)
var _changes: Array[Vector3i] = [] # cases touchées par la scène en cours
var _chute: ArbreChute # l'arbre qu'elle fait tomber : il attend la photo pour bouger


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
		elif a.begins_with("--scenes="):
			voulues = a.trim_prefix("--scenes=").split(",", false)
		elif a.begins_with("--planche="):
			planche = a.trim_prefix("--planche=")
		elif a.begins_with("--dossiers="):
			dossiers = a.trim_prefix("--dossiers=").split(",", false)
		elif a.begins_with("--noms="):
			noms = a.trim_prefix("--noms=").split(",", false)
		elif a.begins_with("--heure="):
			heure = float(a.trim_prefix("--heure="))
		elif a.begins_with("--champ="):
			champ = float(a.trim_prefix("--champ="))
		elif a.begins_with("--oeil="):
			autre_oeil = a.trim_prefix("--oeil=").split_floats(",")
		elif a == "--mesure":
			mesure = true
	if mesure:
		_mesurer()
		quit()
	elif not dossiers.is_empty():
		_planche.call_deferred(true)
	else:
		_run.call_deferred()


func _voulue(nom: String) -> bool:
	return voulues.is_empty() or Array(voulues).any(func(v: String) -> bool: return nom.begins_with(v))


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(out)
	var t0 := Time.get_ticks_msec()
	var session: Node = root.get_node("Session")
	session.profile = NOM
	session._nickname = "Terre"
	_vider(ProjectSettings.globalize_path("user://saves/" + NOM))
	session.start_solo(NOM, GRAINE, WS.RULES_DEFAULT, false, {WS.RULE_ANIMALS: false})
	game = load("res://scenes/game.tscn").instantiate()
	root.add_child(game)
	while game.local_player == null:
		await process_frame
	player = game.local_player
	world = game.world
	while player.waiting_for_terrain or game.hud.veil.up:
		await process_frame
	game.hud.visible = false
	player.camera_rig.set_preferred(CameraRig.Mode.FIRST)
	player.camera_rig.set_arms_shown(false)
	player.avatar.visible = false # celle qui prend la photo ne fait pas d'ombre
	player.set_physics_process(false)
	player.interaction.process_mode = Node.PROCESS_MODE_DISABLED
	player.set_process_unhandled_input(false)
	print("ALLURE ", VisualSettings.allure().nom, " relief ", VisualSettings.relief(), " qualité ", VisualSettings.quality(),
		" ; prêt en %.0f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
	for nom: String in SCENES:
		if _voulue(nom):
			await _photo(nom)
	print("ESSAI TERRE : %.0f s en tout" % ((Time.get_ticks_msec() - t0) / 1000.0))
	game.free()
	_vider(ProjectSettings.globalize_path("user://saves/" + NOM))
	if planche != "":
		dossiers = [out]
		await _planche(false)
	quit()


# --- Le repère d'un lieu --------------------------------------------------------------

func _aller(lieu: String) -> void:
	_o = LIEUX[lieu][0]
	_devant = LIEUX[lieu][1]


func _case(a: int, y: int, b: int) -> Vector3i:
	return _o + Vector3i(-_devant.y * a + _devant.x * b, y, _devant.x * a + _devant.y * b)


func _point(p: Vector3) -> Vector3:
	return Vector3(_o) + Vector3(0.5 - _devant.y * p.x + _devant.x * p.z, p.y, 0.5 + _devant.x * p.x + _devant.y * p.z)


## Hauteur (repère du lieu) du premier vide au-dessus du sol de la colonne (a, b).
func _haut(a: int, b: int) -> int:
	var c := _case(a, 0, b)
	var y := world.shape.surface_height(c.x, c.z)
	while y > 0 and not Blocks.is_solid(world.get_block(Vector3i(c.x, y - 1, c.z))):
		y -= 1
	while Blocks.is_solid(world.get_block(Vector3i(c.x, y, c.z))):
		y += 1
	return y - _o.y


func _pose(a: int, y: int, b: int, id: int) -> void:
	var c := _case(a, y, b)
	if not c in _changes:
		_changes.append(c)
	world.apply_block_change(c, id)


## Retire les `n` blocs du dessus de la colonne (a, b), l'un après l'autre.
func _ote(a: int, b: int, n := 1) -> void:
	for i in n:
		_pose(a, _haut(a, b) - 1, b, Blocks.AIR)


## Retire tout ce qui dépasse de la hauteur `y` dans la colonne (a, b).
func _taille(a: int, b: int, y: int) -> void:
	while _haut(a, b) > y:
		_ote(a, b)


# --- Ce qui change ------------------------------------------------------------------------

func _un_bloc() -> void:
	_ote(0, 0)


func _trou() -> void:
	_ote(0, 0, 3)


func _fosse_1() -> void:
	_fosse(1)


func _fosse_2() -> void:
	_fosse(2)


func _fosse(fond: int) -> void:
	for b in range(-1, 2):
		for a in range(-1, 2):
			_ote(a, b, fond)


func _tranchee() -> void:
	for b in range(-2, 4):
		_ote(0, b)


## Des planches au ras du sol sur la moitié du fond, sans rien dessous.
func _fosse_planches() -> void:
	_fosse(2)
	for b in 2:
		for a in range(-1, 2):
			_pose(a, -1, b, Blocks.PLANKS)


func _tranchee_mur() -> void:
	_tranchee()
	for b in range(1, 4):
		for y in range(-1, 1):
			_pose(0, y, b, Blocks.PLANKS)


## Deux de large, une marche par bloc, de plain-pied avec le bas de la pente.
func _marches() -> void:
	for b in range(1, 7):
		for a in 2:
			_taille(a, b, b - 1)


func _galerie() -> void:
	for b in range(1, 11):
		for y in 2:
			_pose(0, y, b, Blocks.AIR)


## Comme un joueur qui tape dans la paroi : à chaque coup, le premier bloc du regard
## part, sauf le charbon, qui reste à nu ; neuf coups, puis quatre de plus.
func _falaise() -> void:
	for coup: Vector2i in [Vector2i(-1, 0), Vector2i(0, 0), Vector2i(1, 0), Vector2i(-1, 1), Vector2i(0, 1), Vector2i(1, 1),
			Vector2i(-1, 2), Vector2i(0, 2), Vector2i(1, 2), Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
		for b in range(-3, 6):
			var id := world.get_block(_case(coup.x, coup.y, b))
			if Blocks.is_solid(id):
				if id != Blocks.COAL_ORE:
					_pose(coup.x, coup.y, b, Blocks.AIR)
				break


func _plage() -> void:
	for b in 3:
		for a in range(-1, 2):
			_ote(a, b)


func _neige() -> void:
	_fosse(1)
	_ote(-3, 0, 2)


func _rangee() -> void:
	_pose(-2, _haut(-2, -1), -1, Blocks.DIRT)
	for a in range(-1, 3):
		_pose(a, _haut(a, 1), 1, Blocks.DIRT)


func _mur_tas() -> void:
	for a in range(-4, -1):
		for i in 2:
			_pose(a, _haut(a, 1), 1, Blocks.DIRT)
	for b in range(0, 3):
		for a in range(1, 4):
			_pose(a, _haut(a, b), b, Blocks.DIRT)
	_pose(2, _haut(2, 1), 1, Blocks.DIRT)


## Cinq sur cinq, le sol creusé d'un bloc : terre nue devant, plancher au fond, deux
## blocs de haut dedans, une porte devant, un toit plat.
func _maison() -> void:
	for b in 5:
		for a in range(-2, 3):
			_taille(a, b, -1)
	for b in 5:
		for a in range(-2, 3):
			var bord := absi(a) == 2 or b == 0 or b == 4
			for y in range(-1, 1):
				if bord and not (a == 0 and b == 0):
					_pose(a, y, b, Blocks.PLANKS)
			if not bord and b == 3:
				_pose(a, -2, b, Blocks.PLANKS)
			_pose(a, 1, b, Blocks.PLANKS)
	_pose(1, 0, 1, Blocks.LANTERN)


func _totem() -> void:
	_ote(0, 0, 2)
	_ote(1, 0, 2)
	_pose(-1, _haut(-1, 0), 0, Blocks.TOTEM)
	_pose(0, _haut(0, 0), 0, Blocks.LANTERN)


## Contre le pied de l'arbre, du côté où il tombera : deux de large, deux de long, deux de fond.
func _au_pied() -> void:
	for b in range(1, 3):
		for a in 2:
			_ote(a, b, 2)


## Abattu comme par des coups de main : ses rondins, du plus haut jusqu'au pied, puis ses
## feuilles (Felling). Rend l'arbre juste avant le dernier coup, comme le serveur.
func _souche() -> Felling:
	_au_pied()
	var t := Felling.tree_at(world.shape, _o)
	for y in range(t.w - 1, t.z + 1, -1):
		_pose(0, y - _o.y, 0, Blocks.AIR)
	var avant := Felling.read(world.shape, world.edits, t)
	_pose(0, 1, 0, Blocks.AIR)
	for p in avant.leaves:
		_changes.append(p)
		world.apply_block_change(p, Blocks.AIR)
	return avant


func _abattu() -> void:
	var avant := _souche()
	if game == null or game.forest == null:
		return # en cubes, il disparaît
	_chute = game.forest.tomber(avant, posmod(roundi(Vector2(_devant).angle() * Felling.WAYS / TAU), Felling.WAYS))
	_chute.set_process(false)


## Deux joueurs ont creusé partout : vingt trous d'un à quatre blocs, un à deux de fond.
func _partout() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	for i in TROUS:
		var a := rng.randi_range(-RAYON_TROUS, RAYON_TROUS)
		var b := rng.randi_range(-RAYON_TROUS, RAYON_TROUS)
		var fond := rng.randi_range(1, 2)
		for k in rng.randi_range(1, 4):
			_ote(a, b, fond)
			if rng.randi() % 2 == 0:
				a += 1 if rng.randi() % 2 == 0 else -1
			else:
				b += 1 if rng.randi() % 2 == 0 else -1


# --- La photo --------------------------------------------------------------------------------

func _photo(nom: String) -> void:
	var t0 := Time.get_ticks_msec()
	var s: Array = SCENES[nom]
	_aller(s[0])
	var au_calme := _point(Vector3(0, 0, -4))
	if player.global_position.distance_to(au_calme) > 24.0:
		_placer(au_calme + Vector3(0, 3, 0), Vector3(_o))
		await _attendre(Vector3(_o), t0)
	call(s[1])
	_verifier(nom)
	var o: Vector4 = s[2]
	var visee: Vector3 = s[3]
	if autre_oeil.size() == 7:
		o = Vector4(autre_oeil[0], autre_oeil[1], autre_oeil[2], autre_oeil[3])
		visee = Vector3(autre_oeil[4], autre_oeil[5], autre_oeil[6])
	var oeil := _point(Vector3(o.x, 0.0, o.z))
	var pieds := world.shown_floor(oeil.x, oeil.z, _o.y + o.y)
	if not VisualSettings.relief():
		pieds = _o.y + _haut(roundi(o.x), roundi(o.z)) if o.y > 2.0 else pieds
	oeil.y = (float(_o.y) if is_nan(pieds) else pieds) + o.w
	var vers := _point(visee)
	_placer(oeil, vers)
	await _attendre(vers, Time.get_ticks_msec())
	while _chute != null and _chute.parti and (_chute._choc < 0.0 or _chute.temps - _chute._choc < APRES_CHOC):
		_chute.avancer(1.0 / 60.0)
	var vise: bool = s.size() > 5 and s[5]
	if vise:
		player.interaction.process_mode = Node.PROCESS_MODE_INHERIT
	game.server.set_world_time(heure)
	if game.allure_data != null:
		game.allure_data.eveiller()
	for i in 6:
		await physics_frame
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_png(out.path_join(nom + ".png"))
	print("SCENE %s : %s ; %d bloc(s) changé(s)%s ; %.1f s" % [nom, s[4], _changes.size(),
		" ; vise %s" % player.interaction.target if vise else "", (Time.get_ticks_msec() - t0) / 1000.0])
	player.interaction.process_mode = Node.PROCESS_MODE_DISABLED
	if player.interaction._marker != null:
		player.interaction._marker.visible = false
	_remettre()


func _placer(oeil: Vector3, vers: Vector3) -> void:
	player.global_position = oeil - Vector3(0, WS.PLAYER_EYE_HEIGHT, 0)
	var d := vers - oeil
	player.rotation.y = atan2(-d.x, -d.z)
	player.head.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())
	player.camera.fov = champ


## Attend, sans dessiner la 3D (beaucoup plus court), que tout soit refait autour.
func _attendre(vers: Vector3, t0: int) -> void:
	game.server.set_world_time(heure)
	root.disable_3d = true
	while Time.get_ticks_msec() - t0 < ATTENTE_MS or not _pret(vers):
		await process_frame
		if Time.get_ticks_msec() - t0 > TROP_LONG_MS:
			print("ATTENTION : chargement trop long")
			break
	root.disable_3d = false


func _pret(vers: Vector3) -> bool:
	if not world.is_area_meshed(AABB(vers - Vector3(24, 8, 24), Vector3(48, 16, 48))):
		return false
	if game.surface_props != null and not game.surface_props.is_idle() or game.trails != null and not game.trails.is_idle():
		return false
	if world.relief == null: # les cubes : aucune allure ne sert
		return true
	var allure := VisualSettings.allure()
	var carte: Variant = allure.get("carte")
	if carte is Node and carte.get("_sale") == true:
		return false
	return allure.prete() and world.relief.is_idle() and game.forest.is_idle()


## Dit si une scène touche à ce qu'un joueur n'aurait pas le droit de toucher, ou à un
## rocher de filon : elle ne montrerait plus ce qu'elle doit montrer.
func _verifier(nom: String) -> void:
	for p in _changes:
		var refus: String = game.server.waystone_keeper.build_refusal(p)
		if refus == "":
			refus = game.server.bases.build_refusal("", p)
		if refus != "":
			print("ATTENTION ", nom, " : ", p, " ", refus)
	if game.vein_field != null and not game.vein_field.rocks_near(Rect2i(_o.x - 6, _o.z - 6, 13, 13)).is_empty():
		print("ATTENTION ", nom, " : un rocher de filon tout près")


## Tout redevient comme avant : le bloc d'origine efface la modification.
func _remettre() -> void:
	if _chute != null:
		_chute.queue_free()
		_chute = null
	for p in _changes:
		world.apply_block_change(p, world.shape.block_at(p.x, p.y, p.z))
	_changes.clear()


# --- La planche --------------------------------------------------------------------------------

## Un dossier : ses scènes, COLONNES de front. Plusieurs : une ligne par scène, un
## dossier par colonne.
func _planche(seule: bool) -> void:
	var cases: Array = [] # [colonne, ligne, fichier, légende]
	var ligne := 0
	for nom: String in SCENES:
		if not _voulue(nom) or not Array(dossiers).any(func(d: String) -> bool: return FileAccess.file_exists(d.path_join(nom + ".png"))):
			continue
		for i in dossiers.size():
			var titre: String = "%s : %s" % [nom, SCENES[nom][4]]
			if dossiers.size() > 1:
				titre = "%s — %s" % [noms[i] if i < noms.size() else dossiers[i].get_file(), titre]
			cases.append([i if dossiers.size() > 1 else ligne % COLONNES, ligne if dossiers.size() > 1 else ligne / COLONNES,
				dossiers[i].path_join(nom + ".png"), titre])
		ligne += 1
	if cases.is_empty():
		print("PLANCHE : aucune image")
		quit(1)
		return
	var vue := SubViewport.new()
	vue.disable_3d = true
	vue.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vue.size = VIGNETTE * Vector2i(cases.map(func(c: Array) -> int: return c[0]).max() + 1, cases.map(func(c: Array) -> int: return c[1]).max() + 1)
	root.add_child(vue)
	for c: Array in cases:
		if not FileAccess.file_exists(c[2]):
			continue
		var image := Image.load_from_file(c[2])
		image.resize(VIGNETTE.x, VIGNETTE.y, Image.INTERPOLATE_LANCZOS)
		var t := TextureRect.new()
		t.texture = ImageTexture.create_from_image(image)
		t.position = Vector2(VIGNETTE * Vector2i(c[0], c[1]))
		vue.add_child(t)
		var l := Label.new()
		l.text = c[3]
		l.position = t.position + Vector2(8, 4)
		l.add_theme_font_size_override("font_size", 17)
		l.add_theme_color_override("font_outline_color", Color.BLACK)
		l.add_theme_constant_override("outline_size", 6)
		vue.add_child(l)
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(planche.get_base_dir())
	vue.get_texture().get_image().save_png(planche)
	print("PLANCHE ", planche)
	vue.queue_free()
	if seule:
		quit()


# --- La mesure (sans écran) -----------------------------------------------------------------------

const TOURS := 15
const DEMANDES := 2000
const RAIDE := 75.0 # degrés : au-delà, une paroi se lit comme un mur
const POINTS := 23 # par côté, dans un carré de AUTOUR blocs de part et d'autre
const AUTOUR := 5.0
const VIVE := 60.0 # degrés entre deux faces : au-delà, une arête vive


func _mesurer() -> void:
	ReliefMesh.prepare()
	world = World.new()
	world.shape = WorldShape.new(GRAINE)
	_temps()
	_demandes()
	_formes()
	world.free()


static func _mediane(l: Array) -> float:
	l.sort()
	return l[l.size() / 2]


## Temps d'un carré de 16 : dessin et rangs éloignés compris (ReliefMesh.build), puis
## la forme que touche la physique.
func _temps() -> void:
	var espace := PhysicsServer3D.space_create()
	print("CARRES : temps médian sur %d tours, en µs ; allure %s, rangs éloignés %s" % [TOURS, VisualSettings.allure().nom, ReliefMesh._alleger])
	var alleger := ReliefMesh._alleger
	for lieu: String in ["pre", "pente", "falaise", "plage", "neige"]:
		_aller(lieu)
		var k := ReliefView.key_of(_o.x, _o.z)
		for n: int in [0, 1, 50]:
			_creuser_carre(k, n)
			var tout := []
			var sans := []
			var corps := []
			var m: ReliefMesh
			for i in TOURS:
				ReliefMesh._alleger = false
				m = ReliefMesh.new()
				m.build(world.shape, world.edits, k)
				sans.append(m.usec)
				ReliefMesh._alleger = alleger
				m = ReliefMesh.new()
				m.build(world.shape, world.edits, k)
				tout.append(m.usec)
				var t0 := Time.get_ticks_usec()
				var forme := ConcavePolygonShape3D.new()
				forme.set_faces(m.pos)
				var c := PhysicsServer3D.body_create()
				PhysicsServer3D.body_set_mode(c, PhysicsServer3D.BODY_MODE_STATIC)
				PhysicsServer3D.body_add_shape(c, forme.get_rid())
				PhysicsServer3D.body_set_space(c, espace)
				corps.append(Time.get_ticks_usec() - t0)
				PhysicsServer3D.free_rid(c)
			print("  %-8s %2d bloc(s) ôté(s) : calcul %5d (sans rangs éloignés %5d) + collision %4d = %5d ; %4d triangles de sol, %d de minerai" % [
				lieu, n, _mediane(tout), _mediane(sans), _mediane(corps), _mediane(tout) + _mediane(corps), m.cells.size(), m.grappe_cells.size()])
			_remettre()
	PhysicsServer3D.free_rid(espace)


## `n` blocs ôtés dans le carré `k`, en trous d'un à trois de fond, toujours les mêmes ;
## un seul : celui du lieu.
func _creuser_carre(k: Vector2i, n: int) -> void:
	if n == 1:
		_ote(0, 0)
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var reste := n
	while reste > 0:
		var c := Vector2i(rng.randi_range(0, 15), rng.randi_range(0, 15)) + k * ReliefMesh.SIZE - Vector2i(_o.x, _o.z)
		# Du monde au repère du lieu.
		var a := -_devant.y * c.x + _devant.x * c.y
		var b := _devant.x * c.x + _devant.y * c.y
		for i in mini(rng.randi_range(1, 3), reste):
			_ote(a, b)
			reste -= 1


## World.shown_floor autour d'un trou : la première demande après un changement
## (fenêtres à refaire), puis les suivantes. Comme sur un serveur sans affichage.
func _demandes() -> void:
	_aller("pre")
	print("DEMANDES : World.shown_floor à un bloc du lieu, en µs")
	for n: int in [0, 1, 9, 50]:
		if n == 50:
			_creuser_carre(ReliefView.key_of(_o.x, _o.z), n)
		else:
			for i in n:
				_ote(i % 3 - 1, i / 3 - 1)
		var froid := []
		for i in TOURS * 4:
			world._shown.clear()
			var a := TAU * i / (TOURS * 4)
			var t0 := Time.get_ticks_usec()
			world.shown_floor(_o.x + 0.5 + cos(a), _o.z + 0.5 + sin(a), INF)
			froid.append(Time.get_ticks_usec() - t0)
		var t1 := Time.get_ticks_usec()
		for i in DEMANDES:
			var a := TAU * i / DEMANDES
			world.shown_floor(_o.x + 0.5 + cos(a), _o.z + 0.5 + sin(a), INF)
		print("  %2d bloc(s) ôté(s) : première %d ; suivantes %.1f" % [n, _mediane(froid), float(Time.get_ticks_usec() - t1) / DEMANDES])
		_remettre()


## Ce qui fait « cube », en chiffres, scène par scène : part de paroi presque droite dans
## l'aire creusée ou posée, arêtes vives le long de ces faces (part de leur longueur) ;
## bords ouverts (une fente, un jour) loin du bord des carrés, et points où la fenêtre
## de 4 (World.shown_floor, celle du serveur) ne donne pas la hauteur des carrés montrés.
func _formes() -> void:
	print("FORMES : faces creusées ou posées ; paroi à plus de %d° ; arête de plus de %d°" % [RAIDE, VIVE])
	for nom: String in SCENES:
		if not _voulue(nom) or SCENES[nom].size() > 5 or nom.contains("_dedans") or nom.ends_with("_jour") or nom.ends_with("_cote"):
			continue
		_aller(SCENES[nom][0])
		call(SCENES[nom][1])
		var aire := 0.0
		var droite := 0.0
		var bords := {} # bord -> [normales, creusé, longueur, milieu]
		var ouvrages := false
		var k0 := ReliefView.key_of(_o.x - 8, _o.z - 8)
		var carres: Array[ReliefMesh] = []
		var coin := Vector3(k0.x, 0, k0.y) * ReliefMesh.SIZE
		for q in 4:
			var m := ReliefMesh.new()
			m.build(world.shape, world.edits, k0 + Vector2i(q & 1, q >> 1))
			carres.append(m)
			for id: int in m.ed.values():
				ouvrages = ouvrages or ShownGround._hides[id] == 1 and not ShownGround.is_relief(id)
			var la := Vector3(m.x0, 0, m.z0) - coin
			for t in m.cells.size():
				var p := [m.pos[t * 3] + la, m.pos[t * 3 + 1] + la, m.pos[t * 3 + 2] + la]
				var n: Vector3 = (p[2] - p[0]).cross(p[1] - p[0])
				var a := n.length() * 0.5
				n = n.normalized()
				var neuf := ReliefMesh.is_worked(m.cu2[t * 3])
				if neuf:
					aire += a
					droite += a if absf(n.y) < cos(deg_to_rad(RAIDE)) else 0.0
				for e in 3:
					var u := Vector3i((p[e] * 1000.0).round())
					var v := Vector3i((p[(e + 1) % 3] * 1000.0).round())
					var bord: Array = bords.get_or_add([u, v] if u < v else [v, u], [[], false, Vector3(u - v).length() / 1000.0, Vector3(u + v) / 2000.0])
					bord[0].append(n)
					bord[1] = bord[1] or neuf
		var longueur := 0.0
		var vive := 0.0
		var ouverts := 0
		for b: Array in bords.values():
			var l: Array = b[0]
			var ici: Vector3 = b[3]
			if l.size() == 1:
				ouverts += int(minf(ici.x, ici.z) > 1.0 and maxf(ici.x, ici.z) < 2 * ReliefMesh.SIZE - 1.0)
			elif b[1]:
				longueur += b[2]
				vive += b[2] if (l[0] as Vector3).angle_to(l[1]) > deg_to_rad(VIVE) else 0.0
		print("  %-12s aire %5.1f, presque droite %3d %% ; arêtes %5.1f blocs, vives %3d %% ; bords ouverts %d%s ; fenêtres en désaccord %d" % [nom, aire,
			roundi(100.0 * droite / maxf(aire, 0.001)), longueur, roundi(100.0 * vive / maxf(longueur, 0.001)), ouverts,
			" (contre un ouvrage : attendus)" if ouvrages else "", _desaccords(carres)])
		_remettre()


## Points autour du lieu où les carrés de 16 et les fenêtres de 4 ne montrent pas la
## même hauteur, vue d'en haut puis sous la première marche.
func _desaccords(carres: Array[ReliefMesh]) -> int:
	var n := 0
	for i in POINTS * POINTS:
		var x := _o.x - AUTOUR + 2.0 * AUTOUR * (i % POINTS + 0.5) / POINTS
		var z := _o.z - AUTOUR + 2.0 * AUTOUR * (i / POINTS + 0.5) / POINTS
		for sous: float in [INF, _o.y - 0.6]:
			var la := NAN
			for m in carres:
				var y := m.floor_below(x, z, sous)
				if not is_nan(y) and (is_nan(la) or y > la):
					la = y
			var ici := world.shown_floor(x, z, sous)
			n += int(is_nan(la) != is_nan(ici) or absf(la - ici) > 0.001)
	return n


func _vider(d: String) -> void:
	if not d.contains(NOM) or not DirAccess.dir_exists_absolute(d):
		return
	for f in DirAccess.get_files_at(d):
		DirAccess.remove_absolute(d.path_join(f))
	for s in DirAccess.get_directories_at(d):
		_vider(d.path_join(s))
	DirAccess.remove_absolute(d)
