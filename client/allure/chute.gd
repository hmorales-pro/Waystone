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
const AU_CHOC := 9 # feuilles qui jaillissent quand il touche

var foret: ForetView
var avant: Felling # l'arbre au moment du dernier coup
var sens := -1 # Felling.way ; -1 : nulle part où tomber, il s'affaisse sur place
var travail := [] # [tâche, résultat] : ce qui se calcule encore
var montee := false # ses maillages sont là
var sols_dessous := PackedFloat32Array() # voir sols()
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
var _enfonce := 1.6 # de combien le bois descend à la fin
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


## Le sol montré sous sa chute, à chaque bloc du pied, compté depuis le pied (thread).
static func sols(shape: WorldShape, edits: ChunkEdits, t: Vector4i, p_sens: int) -> PackedFloat32Array:
	var d := Vector2.from_angle(TAU * maxi(p_sens, 0) / Felling.WAYS)
	var out := PackedFloat32Array()
	for k in (t.w - t.z + 4 if p_sens >= 0 else 1):
		var y := ShownGround.floor_at(shape, edits, t.x + 0.5 + d.x * k, t.y + 0.5 + d.y * k, t.z + 6.0)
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
		# Il s'arrête quand le tronc, ou le gros de la couronne, rencontre le sol montré.
		_arret = 0.5
		while _arret < PI * 0.62 and not _touche():
			_arret += 0.02
		_enfonce = 0.6 + _pivot.y - _sol(2.0)
	avancer(0.0)


## Vrai si, penché de `_arret`, le tronc ou la couronne touche le sol.
func _touche() -> bool:
	for k in range(1, ceili(_long) + 1):
		if _pivot.y + k * cos(_arret) < _sol(k * sin(_arret)) + 0.15:
			return true
	var l := _long - 1.0
	return _pivot.y + l * cos(_arret) - COURONNE * sin(_arret) < _sol(l * sin(_arret)) - TASSE


## Hauteur du sol montré à cette distance du pied, dans le repère de l'arbre.
func _sol(d: float) -> float:
	return sols_dessous[clampi(roundi(d), 0, sols_dessous.size() - 1)] if not sols_dessous.is_empty() else 0.0


func _toucher() -> void:
	_choc = temps
	_fleche_v = -_vitesse * PLIE * 6.0 # l'élan de la cime
	var ou := _pivot + Basis(_axe, angle) * Vector3(0.0, _long - 1.0, 0.0)
	var sol := position.y + _sol((_long - 1.0) * sin(angle))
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
