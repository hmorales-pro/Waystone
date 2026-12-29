class_name ToolMesh
extends RefCounted
## Outils tenus dans la main en vue subjective (jalon 10, FirstPersonArms) :
## maillages à facettes et à couleurs de sommets, construits par du code comme
## le Passeur, à taille réelle (blocs).
##
## La forme vient de l'icône de l'objet (Items, « icon »), jamais de sa clé :
## l'outil d'un pack en choisit une. Forme inconnue ici : un manche nu. Les mêmes en
## main, chez soi et chez les autres (ItemMesh) ; la longue-vue s'y tient comme un manche.
##
## Repère : le poing à l'origine ; le manche suit X (la tête vers +X, du côté
## du pouce), le coup part vers -Z, les flancs sont de part et d'autre de Y.
## C'est celui de la main d'ArmMesh, au décalage du poing près (ArmMesh.GRIP_AT).

## Manche : bouts (x) et sections (demi-largeur le long de Z, demi-épaisseur le
## long de Y), du talon à la tête ; le talon, un peu évasé, retient la main.
const HANDLE := [
	[-0.075, 0.0125, 0.011], [-0.062, 0.0125, 0.011], [-0.045, 0.0095, 0.0085], [0.08, 0.0085, 0.008],
	[0.205, 0.0095, 0.0085],
]
## Tête de la hache : du dos au fil (z), hauteur (demi, le long de X), demi-épaisseur.
const AXE_AT := 0.17
const AXE_HEAD := [[0.026, 0.016, 0.013], [-0.012, 0.018, 0.015], [-0.05, 0.026, 0.009], [-0.082, 0.047, 0.004],
	[-0.094, 0.05, 0.0008]]
## Tête de la pioche : un arc, d'une pointe à l'autre (z), recourbé vers la main
## (x), demi-hauteur et demi-épaisseur.
const PICK_AT := 0.185
const PICK_HEAD := [[0.115, -0.05, 0.003, 0.003], [0.065, -0.016, 0.011, 0.009], [0.02, 0.0, 0.017, 0.015],
	[-0.02, 0.0, 0.017, 0.015], [-0.065, -0.016, 0.011, 0.009], [-0.115, -0.05, 0.003, 0.003]]
## Ligature qui tient la tête sur le manche, et liseré du fil.
const LASHING := Color("d9c7a2")
const LASHING_HALF := Vector3(0.007, 0.0125, 0.014)
const EDGE_LIGHT := 0.35
const SIDE_SHADE := 0.14

## Longue-vue, sur un tour, de l'œil au grand verre : [distance au poing, rayon, teinte].
enum Barrel { WOOD, BRASS, RIM, GLASS }
const SPYGLASS := [[-0.085, 0.0, Barrel.BRASS], [-0.085, 0.017, Barrel.BRASS], [-0.072, 0.019, Barrel.BRASS], [-0.070, 0.0145, Barrel.WOOD],
	[-0.01, 0.0145, Barrel.WOOD], [-0.008, 0.021, Barrel.BRASS], [0.006, 0.021, Barrel.BRASS], [0.008, 0.0185, Barrel.BRASS], [0.075, 0.0185, Barrel.BRASS],
	[0.077, 0.027, Barrel.RIM], [0.09, 0.027, Barrel.RIM], [0.092, 0.024, Barrel.WOOD], [0.175, 0.029, Barrel.WOOD], [0.177, 0.034, Barrel.RIM],
	[0.2, 0.036, Barrel.RIM], [0.2, 0.028, Barrel.GLASS], [0.194, 0.0, Barrel.GLASS]]
const SPYGLASS_SIDES := 9

## Maillages déjà construits (forme + couleur -> ArrayMesh).
static var _meshes := {}


## Maillage de l'outil `key` (Items) ; partagé, à ne pas modifier.
static func mesh(key: String) -> ArrayMesh:
	var look := ItemIcons.look_of(key)
	var id := str(look)
	if not _meshes.has(id):
		_meshes[id] = build(look["shape"], look["color"])
	return _meshes[id]


## Construit la forme `shape` (WS.ITEM_ICON_SHAPES), sa tête de couleur `color`.
static func build(shape: String, color: Color) -> ArrayMesh:
	if shape == "waystone:spyglass":
		return _spyglass(color)
	var st := PasseurMesh._begin()
	var rings: Array = []
	for s: Array in HANDLE:
		rings.append(_ring(Vector3(s[0], 0.0, 0.0), Vector3(0.0, 0.0, s[1]), Vector3(0.0, s[2], 0.0)))
	_loft(st, rings, ItemIcons.HANDLE, ItemIcons.HANDLE)
	match shape:
		"waystone:axe":
			rings = []
			for s: Array in AXE_HEAD:
				rings.append(_ring(Vector3(AXE_AT, 0.0, s[0]), Vector3(s[1], 0.0, 0.0), Vector3(0.0, s[2], 0.0)))
			_loft(st, rings, color, color.lightened(EDGE_LIGHT))
			_lash(st, AXE_AT - 0.03)
		"waystone:pickaxe":
			rings = []
			for s: Array in PICK_HEAD:
				rings.append(_ring(Vector3(PICK_AT + s[1], 0.0, s[0]), Vector3(s[2], 0.0, 0.0), Vector3(0.0, s[3], 0.0)))
			_loft(st, rings, color, color)
			_lash(st, PICK_AT - 0.028)
	var out := st.commit()
	out.surface_set_material(0, PasseurMesh.material())
	return out


static func _spyglass(brass: Color) -> ArrayMesh:
	var tones := {Barrel.WOOD: ItemIcons.HANDLE, Barrel.BRASS: brass, Barrel.RIM: brass.lightened(0.18), Barrel.GLASS: ItemIcons.LENS}
	var turn: Array = []
	var colors: Array = []
	for p: Array in SPYGLASS:
		turn.append([p[0], p[1]])
		colors.append(tones[p[2]])
	var s := Sculpt.new()
	s.piece()
	s.lathe(turn, colors, SPYGLASS_SIDES)
	s.move(Transform3D(Basis(Vector3.BACK, -PI * 0.5), Vector3.ZERO))
	return s.mesh(PasseurMesh.material())


static func _lash(st: SurfaceTool, x: float) -> void:
	PasseurMesh._box(st, Vector3(x, 0.0, 0.0), LASHING_HALF * 2.0, LASHING, LASHING.darkened(SIDE_SHADE),
		LASHING.darkened(SIDE_SHADE))


## Section rectangulaire : ses quatre coins autour de `center`.
static func _ring(center: Vector3, a: Vector3, b: Vector3) -> Array[Vector3]:
	return [center + a + b, center - a + b, center - a - b, center + a - b]


## Solide qui relie les sections `rings` l'une à l'autre, fermé aux deux bouts ;
## le dernier tronçon de couleur `last` (le fil d'une lame). Chaque tronçon est
## convexe : ses faces tournent le dos à son centre.
static func _loft(st: SurfaceTool, rings: Array, color: Color, last: Color) -> void:
	for i in rings.size() - 1:
		var lo: Array[Vector3] = rings[i]
		var hi: Array[Vector3] = rings[i + 1]
		var center := Vector3.ZERO
		for k in 4:
			center += (lo[k] + hi[k]) / 8.0
		var tone := last if i == rings.size() - 2 else color
		for k in 4:
			var k1 := (k + 1) % 4
			# Flancs (Y) pleins, chants (dos, dessus) un peu plus sombres.
			var c := tone if k % 2 == 0 else tone.darkened(SIDE_SHADE)
			PasseurMesh._tri_out(st, lo[k], lo[k1], hi[k1], c, center)
			PasseurMesh._tri_out(st, lo[k], hi[k1], hi[k], c, center)
		for cap: Array in [[lo, i == 0], [hi, i == rings.size() - 2]]:
			if cap[1]:
				var q: Array[Vector3] = cap[0]
				PasseurMesh._tri_out(st, q[0], q[1], q[2], tone.darkened(SIDE_SHADE), center)
				PasseurMesh._tri_out(st, q[0], q[2], q[3], tone.darkened(SIDE_SHADE), center)
