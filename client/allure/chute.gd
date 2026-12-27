class_name ArbreChute
extends Node3D
## L'arbre qu'on vient d'abattre : il hésite, bascule sur sa souche, se couche là où le
## serveur l'a dit, rebondit un peu, puis ses feuilles partent au vent et son bois s'enfonce
## dans l'herbe. Rien que de l'image : la grille est déjà vide, il n'arrête ni ne blesse
## personne. Préparé dans un fil (Entames) ; il part quand sa souche est prête à se montrer.

const ELAN := 0.15 # vitesse de départ (radians par seconde)
const PESANTEUR := 3.7 # accélération de la bascule (par s²) ; environ 1,8 s jusqu'au sol
const REBOND := 0.17
const FEUILLES := 2.8 # secondes, du choc à la dernière feuille
const BOIS_ATTEND := 0.45
const BOIS_PART := 1.15
const COURONNE := 2.2 # rayon de la couronne, pour savoir quand elle touche
const TASSE := 0.75 # de combien elle s'écrase sur le sol
const PLIE := 0.008 # flèche de la couronne qui traîne, par radian par seconde
const PLIE_MAX := 0.015
const RAIDEUR := 60.0 # du tronc qui se redresse après le choc (par s²)
const AMORTI := 7.0
const SEMEES := 0.22 # secondes entre deux feuilles semées en tombant
const PAS_SOL := 0.25 # blocs entre deux hauteurs du sol qui l'attend
const PAS_BOIS := 0.5 # et entre deux points du tronc : une butte n'a qu'un bloc
const ETAGES := 28 # demi-blocs de haut dont on garde l'envergure (envergure)
const JOUR := 0.06 # blocs : plus haut que cela, on le verrait en l'air
const AU_CHOC := 9 # feuilles qui jaillissent quand il touche

var foret: ForetView
var avant: Felling # l'arbre au moment du dernier coup
var sens := -1 # Felling.way ; -1 : nulle part où tomber, il s'affaisse sur place
var travail := [] # [tâche, résultat] : ce qui se calcule encore
var montee := false # ses maillages sont là
var sols_dessous := PackedFloat32Array() # voir sols()
var envergures := PackedFloat32Array() # voir envergure()
var parti := false
var temps := 0.0
var angle := 0.0
var _vitesse := ELAN
var _fleche := 0.0
var _fleche_v := 0.0
var _arret := PI * 0.5
var _vers := Vector3.RIGHT
var _axe := Vector3.RIGHT
var _pivot := Vector3.ZERO
var _choc := -1.0
var _enfonce := 0.6 # de combien le bois descend à la fin
var _long := 4.0
var _semees := 0.0
var _teinte := Color.WHITE
var _feuille := Color.WHITE
var _bascule := Node3D.new()
var _bois: MultiMeshInstance3D
var _feuilles: MultiMeshInstance3D


func _init() -> void:
	visible = false
	add_child(_bascule) # dès maintenant : la partie quittée avant qu'il ne parte, il s'en va avec lui


func _exit_tree() -> void:
	if not travail.is_empty():
		WorkerThreadPool.wait_for_task_completion(travail[0])
		travail = []


## Le sol montré sous sa chute, tous les PAS_SOL blocs depuis son pied, dont il est compté
## (thread).
static func sols(shape: WorldShape, edits: ChunkEdits, t: Vector4i, p_sens: int) -> PackedFloat32Array:
	var d := Vector2.from_angle(TAU * maxi(p_sens, 0) / Felling.WAYS)
	var out := PackedFloat32Array()
	var pied := Vector2(t.x + 0.5, t.y + 0.5)
	var bout := pied + d * float(t.w - t.z + 4 if p_sens >= 0 else 0)
	var coin := Vector2i(pied.min(bout).floor()) - Vector2i.ONE
	var large := Vector2i(pied.max(bout).floor()) - coin
	var g := ShownGround.new()
	g.read(shape, edits, coin.x, coin.y, maxi(large.x, large.y) + 2)
	g.build_faces()
	for k in ceili(pied.distance_to(bout) / PAS_SOL) + 1:
		var p := pied + d * k * PAS_SOL
		var y := g.floor_below(p.x, p.y, t.z + 6.0)
		out.append(-2.0 if is_nan(y) else y - t.z)
	return out


## Ses maillages, prêts à partir (fil principal). `r` : Entames.preparer_chute.
func monter(r: Dictionary) -> void:
	var t := avant.tree
	position = Vector3(t.x + 0.5, t.z, t.y + 0.5)
	_teinte = r["pose"][2]
	var d_pres := foret.entames.dessin(r["pose"][0], ForetView.PRES)
	_feuille = d_pres.feuille
	var mat := foret.allure.matiere_chute()
	if not (r["bois"] as ArbreTaille).est_vide():
		_bois = foret.entames.poser(_bascule, (r["bois"] as ArbreTaille).maillage(), Transform3D.IDENTITY, _teinte, mat, 0.0, ForetView.PRES)
	if r["feuilles"] == null:
		_feuilles = foret.entames.poser(_bascule, d_pres.maillage_feuilles(), r["la"], _teinte, mat, 0.0, ForetView.PRES)
	elif not (r["feuilles"] as ArbreTaille).est_vide():
		_feuilles = foret.entames.poser(_bascule, (r["feuilles"] as ArbreTaille).maillage(), Transform3D.IDENTITY, _teinte, mat, 0.0, ForetView.PRES)
	var d := Vector2.from_angle(TAU * maxi(sens, 0) / Felling.WAYS)
	_vers = Vector3(d.x, 0.0, d.y)
	_axe = Vector3(d.y, 0.0, -d.x)
	_pivot = (r["charniere"] as Vector3) + _vers * float(r["rayon"]) * 0.5
	_long = t.w - t.z + 1.0 - _pivot.y
	envergures = r["envergures"]
	montee = true


func prete() -> bool:
	return montee and travail.is_empty()


## Sa souche est là : il part.
func partir() -> void:
	parti = true
	visible = true
	if sens < 0: # nulle part où tomber : il s'affaisse sur place
		_arret = 0.0
		_enfonce = _long
		_toucher()
	else:
		_chercher_l_arret()
		_sous_terre()
	avancer(0.0)


## Il s'arrête quand le tronc, ou le gros de la couronne, rencontre le sol montré, et pas
## avant qu'il en touche vraiment quelque chose : une cime étroite passerait au-dessus
## d'une butte.
func _chercher_l_arret() -> void:
	_arret = 0.5
	while _arret < PI * 0.62 and not _touche():
		_arret += 0.02
	while _arret < PI * 0.62 and _en_l_air():
		_arret += 0.02


## Ce qui dépasse de l'arbre debout vers chacun des Felling.WAYS côtés, d'un demi-bloc de
## haut à l'autre : bois et feuilles, puis, dans une seconde moitié, le bois seul (thread).
## `r` : Entames.preparer_chute ; `d` : son dessin.
static func envergure(r: Dictionary, d: DessinArbre) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(Felling.WAYS * ETAGES * 2)
	var bois := (r["bois"] as ArbreTaille).pos
	for points: PackedVector3Array in [bois, (r["la"] as Transform3D) * d.pos if r["feuilles"] == null else (r["feuilles"] as ArbreTaille).pos]:
		for p in points:
			var a := Vector2(p.x, p.z)
			var i := posmod(roundi(a.angle() * Felling.WAYS / TAU), Felling.WAYS) * ETAGES + clampi(roundi(p.y * 2.0), 0, ETAGES - 1)
			out[i] = maxf(out[i], a.length())
		if points == bois:
			for i in Felling.WAYS * ETAGES:
				out[Felling.WAYS * ETAGES + i] = out[i]
	return out


## Couché à `_arret`, son bois s'enfonce jusqu'à ne plus se voir nulle part, au fond d'un
## trou aussi, ses branches dressées vers le ciel comprises.
func _sous_terre() -> void:
	for k in range(2, ceili(_long / PAS_BOIS) + 1):
		var l := k * PAS_BOIS
		_enfonce = maxf(_enfonce, 0.6 + _pivot.y + l * cos(_arret) - _sol(l * sin(_arret)))
	if envergures.is_empty():
		return
	for k in range(2, ETAGES):
		for q: int in [-3, -1, 0, 1, 3]: # du côté du ciel, et un peu à côté
			var s := posmod(sens + Felling.WAYS / 2 + q, Felling.WAYS)
			var e := envergures[(Felling.WAYS + s) * ETAGES + k]
			if e > 0.0:
				var d := Vector2.from_angle(TAU * s / Felling.WAYS) * e
				var p := _couche(Vector3(d.x, k * 0.5 + 0.25, d.y))
				_enfonce = maxf(_enfonce, p.y + JOUR - _sol(p.dot(_vers)))


## Où va le point `p` de l'arbre debout, quand il est penché de `_arret`.
func _couche(p: Vector3) -> Vector3:
	return _pivot + Basis(_axe, _arret) * (p - _pivot)


## Vrai si, penché de `_arret`, rien de lui ne touche le sol, ses feuilles déjà aplaties.
func _en_l_air() -> bool:
	if envergures.is_empty() or _tronc_touche(0.08):
		return false
	var plat := _sous_la_couronne((_long - 1.0) * sin(_arret)) + 0.04
	for k in ETAGES:
		var e := envergures[sens * ETAGES + k]
		if e > 0.0:
			var p := _couche(Vector3(0.0, k * 0.5, 0.0) + _vers * e)
			if maxf(p.y, plat) < _sol(p.dot(_vers)) + JOUR:
				return false
	return true


func _tronc_touche(rayon: float) -> bool:
	for k in range(2, ceili(_long / PAS_BOIS) + 1):
		var x := k * PAS_BOIS
		if _pivot.y + x * cos(_arret) < _sol(x * sin(_arret)) + rayon:
			return true
	return false


## Vrai si, penché de `_arret`, le tronc ou la couronne touche le sol.
func _touche() -> bool:
	if _tronc_touche(0.15):
		return true
	var l := _long - 1.0
	return _pivot.y + l * cos(_arret) - COURONNE * sin(_arret) < _sous_la_couronne(l * sin(_arret)) - TASSE


## Hauteur du sol montré à cette distance du pied, dans le repère de l'arbre.
func _sol(d: float) -> float:
	if sols_dessous.is_empty():
		return 0.0
	var x := clampf(d / PAS_SOL, 0.0, sols_dessous.size() - 1.0)
	return lerpf(sols_dessous[floori(x)], sols_dessous[ceili(x)], fposmod(x, 1.0))


## Le sol qui porte la couronne à cette distance : elle est large, elle ne descend pas dans
## un trou plus étroit qu'elle.
func _sous_la_couronne(d: float) -> float:
	var avant_lui := _sol(d)
	var apres_lui := _sol(d)
	for k in range(1, 5):
		avant_lui = maxf(avant_lui, _sol(d - k * PAS_BOIS))
		apres_lui = maxf(apres_lui, _sol(d + k * PAS_BOIS))
	return minf(avant_lui, apres_lui)


func _toucher() -> void:
	_choc = temps
	_fleche_v = -_vitesse * PLIE * 6.0 # l'élan de la cime
	var ou := _pivot + Basis(_axe, angle) * Vector3(0.0, _long - 1.0, 0.0)
	var sol := position.y + _sous_la_couronne((_long - 1.0) * sin(angle))
	if _feuilles != null:
		_feuilles.set_instance_shader_parameter("sol", sol)
		foret.entames.copeaux.effeuiller(position + ou, 1.9, AU_CHOC, _feuille, _teinte, sol)


func _process(delta: float) -> void:
	if parti:
		avancer(minf(delta, 0.05))


## À part de _process : les essais avancent du temps qu'ils veulent.
func avancer(delta: float) -> void:
	temps += delta
	var avant_v := _vitesse
	if _arret > 0.0 and (_choc < 0.0 or angle < _arret or _vitesse != 0.0):
		_vitesse += PESANTEUR * sin(angle) * delta
		angle += _vitesse * delta
		if angle >= _arret:
			angle = _arret
			if _choc < 0.0:
				_toucher()
			_vitesse = -_vitesse * REBOND if _vitesse > 0.25 else 0.0
	var b := Basis(_axe, angle if _arret > 0.0 else 0.0)
	_bascule.transform = Transform3D(b, _pivot - b * _pivot)
	# La cime traîne derrière le tronc, puis plie en avant quand il s'arrête.
	if _choc < 0.0:
		_fleche = clampf(-_vitesse * PLIE, -PLIE_MAX, PLIE_MAX)
	else:
		_fleche_v += (-_fleche * RAIDEUR - _fleche_v * AMORTI) * delta
		_fleche = clampf(_fleche + _fleche_v * delta, -PLIE_MAX, PLIE_MAX)
	var plie := b * _vers * _fleche
	var tremble := clampf((absf(avant_v) - 0.3) * 0.5, 0.0, 1.0) if _choc < 0.0 else maxf(1.0 - (temps - _choc) * 2.0, 0.0)
	for m in [_bois, _feuilles]:
		if m != null:
			m.set_instance_shader_parameter("charniere", position + _pivot)
			m.set_instance_shader_parameter("fleche", Vector4(plie.x, plie.y, plie.z, tremble))
	if _choc < 0.0:
		_semer(delta)
		return
	var depuis := temps - _choc
	if _feuilles != null:
		_feuilles.set_instance_shader_parameter("vol", depuis)
	if _bois != null:
		var p := clampf((depuis - BOIS_ATTEND) / BOIS_PART, 0.0, 1.0)
		_bois.position = b.inverse() * Vector3(0.0, -_enfonce * p * p, 0.0)
		_bois.visible = p < 1.0
	if depuis > FEUILLES:
		queue_free()


## Il perd quelques feuilles en route.
func _semer(delta: float) -> void:
	_semees += delta if angle > 0.15 else 0.0
	if _semees < SEMEES or _feuilles == null:
		return
	_semees = 0.0
	var ou := _pivot + Basis(_axe, angle) * Vector3(0.0, _long - 1.0, 0.0)
	foret.entames.copeaux.effeuiller(position + ou, 1.8, 1, _feuille, _teinte, position.y + _sol((_long - 1.0) * sin(angle)))
