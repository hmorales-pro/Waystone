extends "res://tools/vues.gd"
## La tortue-île et ses petits dans le jeu qui tourne, à leur mouillage (à l'écran) : endormie,
## la tête qui sort, en route, sa nageoire en quai, vue de dessous, la nuit.
##   godot --path . --resolution 1280x720 -s tools/creatures/tortue.gd -- --out=DOSSIER
##     [--tortue=dort,eveil,route] (seulement celles-là) [--qualite=basse] [--relief=0]
##     [--film=eveil|route|quai] (avec --fixed-fps 10 : NOM_%04d.jpg)
## Rien ne la fait vivre ici que ce fichier : ni serveur, ni règle.

## nom -> [œil, visée (son repère, y depuis la mer), champ, heure, éveil, élan, quai, qui est là]
const TORTUE := {
	"dort": [Vector3(15, 2.2, -17), Vector3(0, 1.0, 1), 50.0, 0.33, 0.0, 0.0, 0.0, false],
	"dort_loin": [Vector3(-44, 2.6, -50), Vector3(0, 2.0, 2), 42.0, 0.40, 0.0, 0.0, 0.0, false],
	"dos": [Vector3(3.4, 4.4, 6.0), Vector3(-0.6, 2.2, -1.5), 66.0, 0.42, 1.0, 0.0, 0.0, false],
	"fremit": [Vector3(13, 3.0, -15), Vector3(0, 0.6, -2), 55.0, 0.36, 0.30, 0.0, 0.0, false],
	"tete": [Vector3(9, 2.3, -16.5), Vector3(-0.5, 1.6, -5), 50.0, 0.36, 0.80, 0.0, 0.0, true],
	"visage": [Vector3(4.8, 2.6, -14.0), Vector3(0.2, 2.3, -9.0), 46.0, 0.36, 1.0, 0.0, 0.0, true],
	"face": [Vector3(5, 2.6, -22), Vector3(0.0, 2.0, -8.0), 34.0, 0.40, 1.0, 0.0, 0.0, false],
	"famille": [Vector3(-23, 7.5, -7), Vector3(-3.5, 0.6, 5), 52.0, 0.42, 1.0, 0.0, 0.0, false],
	"route": [Vector3(12, 6.0, 44), Vector3(-1, 0.4, 8), 46.0, 0.42, 1.0, 1.0, 0.0, false],
	"route_devant": [Vector3(15, 3.2, -25), Vector3(-1, 0.8, 2), 50.0, 0.68, 1.0, 1.0, 0.0, false],
	"route_haut": [Vector3(-14, 26, 14), Vector3(0, 0, 9), 52.0, 0.45, 1.0, 1.0, 0.0, false],
	"quai": [Vector3(20, 4.2, -14), Vector3(6.5, 0.6, -1), 52.0, 0.42, 1.0, 0.0, 1.0, true],
	"quai_dessus": [Vector3(13.6, 2.3, -2.0), Vector3(3.0, 1.0, -1.6), 66.0, 0.42, 1.0, 0.0, 1.0, false],
	"quai_bas": [Vector3(17, -2.6, -9), Vector3(8.5, 0.2, -2), 66.0, 0.42, 1.0, 0.0, 1.0, false],
	"dessous": [Vector3(11, -5.4, -11), Vector3(0, -0.6, 0), 66.0, 0.42, 1.0, 1.0, 0.0, false],
	"dessous_pres": [Vector3(1.5, -6.2, 5.0), Vector3(0, -1.2, -1.5), 72.0, 0.42, 1.0, 0.0, 0.0, false],
	"soir": [Vector3(-20, 2.6, -18), Vector3(0, 1.2, 1), 48.0, 0.72, 1.0, 0.0, 0.0, false],
	"nuit": [Vector3(14, 3.0, -17), Vector3(0, 1.2, -1), 52.0, 0.95, 1.0, 0.0, 0.0, false],
	"loin": [Vector3(120, 12, -170), Vector3(0, 2, 0), 40.0, 0.42, 1.0, 1.0, 0.0, false],
}
const TOUR := 46.0 # rayon de son virage dans les vues en route

var acteur: TurtleActor
var moment := TurtleMoment.new()
var film := ""
var sans_eau := false # --sans-eau : sans l'écume ni l'ombre autour d'elle
var _vues := PackedStringArray()
var _horloge := 40.0
var _la := Transform3D.IDENTITY


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--tortue="):
			_vues = a.trim_prefix("--tortue=").split(",", false)
		elif a == "--sans-eau":
			sans_eau = true
		elif a.begins_with("--film="):
			film = a.trim_prefix("--film=")
	super()
	if film != "":
		_vues = PackedStringArray([film])
	for nom: String in TORTUE:
		if _vues.is_empty() or nom in _vues:
			essais.append(PackedStringArray([nom, "0,0,0", "0,0,0"]))


func _pose(p: Vector3) -> Vector3:
	return p


func _preparer() -> void:
	var tour := GreatSites.loop(shape)
	var i := GreatSites.mooring(shape, server.spawn_point, tour)
	if i < 0:
		printerr("Aucun mouillage pour cette graine.")
		quit(1)
		return
	var va := (tour[(i + 1) % tour.size()] - tour[i]).normalized()
	_la = Transform3D(Basis(Vector3.UP, atan2(-va.x, -va.y)), Vector3(tour[i].x, WS.SEA_LEVEL, tour[i].y))
	print("VUE mouillage en ", tour[i])
	TurtleView.prepare(VisualSettings.quality())
	acteur = TurtleActor.new()
	acteur.field = game.great_field
	acteur.me = player
	if game.great_field == null:
		acteur.field = GreatField.new()
		acteur.field.world = world
	game.add_child(acteur)
	process_frame.connect(_jouer)


func _jouer() -> void:
	if not is_instance_valid(acteur):
		return # on ferme
	var delta := root.get_process_delta_time()
	_horloge += delta
	moment.way += delta * moment.swim
	moment.place = _la
	moment.trail = _derriere
	acteur.play(moment, _horloge, delta)
	if sans_eau:
		acteur.view.fringe.visible = false


## Elle vient de tourner : ses petits suivent la courbe.
func _derriere(loin: float) -> Array:
	var t := loin / TOUR
	return [_la * Vector3(TOUR * (1.0 - cos(t)), 0, TOUR * sin(t)), _la.basis.get_euler().y + t]


func photo(nom: String, oeil: Vector3, vers: Vector3, champ: float, heure: float) -> void:
	if not TORTUE.has(nom):
		return
	var v: Array = TORTUE[nom]
	_regler(v)
	acteur._clock = NAN # une autre scène : tout y est d'un coup
	for id: int in game.remote_players.keys():
		game.remote_players[id].visible = v[7]
	if v[7] and _gens.is_empty():
		passeur("Mael", _la.origin.x, _la.origin.z, _la.origin + _la.basis * Vector3(0, 2, -10), "", Blocks.AIR, WS.SEA_LEVEL + 2.4)
	if moment.side != 0 and not game.rafts.has(902): # arrêté contre son contour
		var bord := _la * Vector3(GreatShape.OUTLINE[2].x + WS.RAFT_WIDTH * 0.5, 0, -2.3)
		radeau(902, bord.x, bord.z, _la.basis.get_euler().y)
	acteur.rafts = game.rafts
	await super(nom, _la * (v[0] as Vector3), _la * (v[1] as Vector3), v[2], v[3])
	if film == nom:
		await _filmer(nom, v)


func _regler(v: Array) -> void:
	moment.awake = v[4]
	moment.swim = v[5]
	moment.quay = v[6]
	moment.bears = moment.quay == 1.0
	moment.side = 1 if moment.quay > 0.0 else 0


func _filmer(nom: String, _v: Array) -> void:
	game.sky.running = false
	for k in 130:
		var t := k / 10.0
		if nom == "eveil" or nom == "fremit":
			moment.awake = clampf((t - 1.0) / 7.0, 0.0, 1.0)
		elif nom == "quai":
			moment.side = 1
			moment.quay = clampf((t - 1.0) / 3.0, 0.0, 1.0)
			moment.bears = moment.quay == 1.0
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg(out.path_join("%s_%04d.jpg" % [nom, k]), 0.92)
