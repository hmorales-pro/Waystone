class_name ArbreChute
extends Node3D
## Essai : l'arbre qu'on vient d'abattre bascule sur sa souche, se couche là où le
## serveur l'a dit, puis ses feuilles partent au vent et son bois s'enfonce dans l'herbe. Rien que
## de l'image : la grille est déjà vide, il n'arrête ni ne blesse personne.

const ELAN := 0.16 # vitesse de départ (radians par seconde)
const PESANTEUR := 3.6 # accélération de la bascule (par s²) ; environ 1,8 s jusqu'au sol
const REBOND := 0.20
const FEUILLES := 2.8 # secondes, du choc à la dernière feuille
const BOIS_ATTEND := 0.45
const BOIS_PART := 1.15
const COURONNE := 2.2 # rayon de la couronne, pour savoir quand elle touche
const TASSE := 0.75 # de combien elle s'écrase sur le sol

var foret: ForetView
var cellule := Vector2i.ZERO
var temps := 0.0
var angle := 0.0
var _vitesse := ELAN
var _arret := PI * 0.5
var _axe := Vector3.RIGHT
var _pivot := Vector3.ZERO
var _choc := -1.0
var _enfonce := 1.6 # de combien le bois descend à la fin
var _bascule := Node3D.new()
var _bois: MultiMeshInstance3D
var _feuilles: MultiMeshInstance3D


## `avant` : l'arbre au moment du dernier coup ; `sens` : Felling.way, -1 : sur place.
static func lancer(p_foret: ForetView, avant: Felling, sens: int) -> ArbreChute:
	var c := ArbreChute.new()
	c.foret = p_foret
	c._preparer(avant, sens)
	p_foret.add_child(c)
	return c


func _preparer(f: Felling, sens: int) -> void:
	var t := f.tree
	cellule = Vector2i(WorldFeatures.cell_of(t.x, WS.TREE_CELL), WorldFeatures.cell_of(t.y, WS.TREE_CELL))
	var a := foret.allure
	var pose := ForetView.pose_de(foret.world.shape, a, t, foret.buissons)
	position = Vector3(t.x + 0.5, t.z, t.y + 0.5)
	var la := Transform3D((pose[1] as Transform3D).basis, (pose[1] as Transform3D).origin - position)
	var tranches: Array = ForetView.tranches_de(f).filter(func(x: Array) -> bool: return x[1] > 1.0)
	if not tranches.is_empty() and tranches[0][0] < 1.0: # le pied reste : c'est la souche
		tranches[0] = [1.0, tranches[0][1], ArbreTaille.CREUX_MIN]
	var bas: float = 1.0 if tranches.is_empty() else maxf(tranches[0][0], 1.0)
	var parties := ForetView.centres(f.gone, position)
	var restent := ForetView.centres(f.leaves, position)
	var tab := foret.tableaux_de(pose[0], ForetView.PRES)
	add_child(_bascule)
	_bois = _montrer(ArbreTaille.tailler(tab, la, tranches, parties, restent, ArbreTaille.BOIS), pose[2])
	_feuilles = _montrer(ArbreTaille.tailler(tab, la, tranches, parties, restent, ArbreTaille.FEUILLES, true), pose[2])
	var d := Vector2.from_angle(TAU * maxi(sens, 0) / Felling.WAYS)
	_axe = Vector3(d.y, 0.0, -d.x)
	_pivot = Vector3(0, bas, 0) + Vector3(d.x, 0, d.y) * 0.16
	var long := t.w - t.z + 1.0 - bas
	if sens < 0: # nulle part où tomber : il s'affaisse sur place
		_arret = 0.0
		_enfonce = long
		_toucher()
		return
	# Il s'arrête quand le tronc, ou le gros de la couronne, rencontre le sol montré.
	var sols: Array[float] = []
	for k in ceili(long) + 3:
		sols.append(_sol(Vector2(d.x, d.y) * k) - bas)
	_arret = 0.5
	while _arret < PI * 0.62 and not _touche(sols, long):
		_arret += 0.02
	_enfonce = 0.6 + bas - (sols[mini(2, sols.size() - 1)] + bas)


## Vrai si, penché de `_arret`, le tronc ou la couronne touche le sol (hauteurs
## `sols` à chaque bloc du pied, comptées depuis la charnière).
func _touche(sols: Array[float], long: float) -> bool:
	for k in range(1, ceili(long) + 1):
		if k * cos(_arret) < sols[mini(roundi(k * sin(_arret)), sols.size() - 1)] + 0.15:
			return true
	var l := long - 1.0
	return l * cos(_arret) - COURONNE * sin(_arret) < sols[mini(roundi(l * sin(_arret)), sols.size() - 1)] - TASSE


## Hauteur du sol montré à cette distance du pied, dans le repère de l'arbre.
func _sol(d: Vector2) -> float:
	var y := foret.world.shown_floor(position.x + d.x, position.z + d.y, position.y + 6.0)
	return -2.0 if is_nan(y) else y - position.y


func _montrer(t: ArbreTaille, teinte: Color) -> MultiMeshInstance3D:
	if t.est_vide():
		return null
	var un := {}
	ForetView._ajouter(un, 0, Transform3D.IDENTITY, teinte)
	return foret._instances(_bascule, PackedFloat32Array(un[0]), t.maillage(), foret.allure.matiere_chute(), 0.0, 0.0)


func _toucher() -> void:
	_choc = temps
	if _feuilles != null:
		var m := (_bascule.transform * _feuilles.get_aabb()).get_center()
		_feuilles.set_instance_shader_parameter("sol", position.y + _sol(Vector2(m.x, m.z)))


func _process(delta: float) -> void:
	# Abattu d'un seul coup, il était encore dessiné avec sa région : il attend
	# qu'elle le laisse partir, debout au même endroit.
	if foret._entier_de_region(cellule):
		return
	avancer(minf(delta, 0.05))


## À part de _process : les essais avancent du temps qu'ils veulent.
func avancer(delta: float) -> void:
	temps += delta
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
	if _choc < 0.0:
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
