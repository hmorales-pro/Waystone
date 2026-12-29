class_name ItemMesh
extends RefCounted
## Ce qu'on tient quand ce n'est pas un bloc (jalon 11, lot 11c) : le même maillage dans sa
## main et dans celle des autres, reconnaissable à sa silhouette, sans sa couleur.
##
## La forme vient de l'icône de l'objet (Items, « icon »), jamais de sa clé : l'objet d'un
## pack en choisit une. Deux façons de tenir :
## - dans le poing (IN_FIST) : un manche, ou le fût d'une longue-vue (ToolMesh, dont c'est le
##   repère) ;
## - dans la paume : comme la matière d'un bloc (MatterMesh), dans un cube de côté 1 centré
##   en 0, regardé de +Z et d'un peu au-dessus.
## Une forme inconnue est une bourse nouée, comme son icône.

const IN_FIST: Array[String] = ["waystone:axe", "waystone:pickaxe", "waystone:spyglass"]
## Ce qui est plat : on l'incline vers qui est en face, pour que le dessus se voie.
const FLAT: Array[String] = ["waystone:tart", "waystone:cake", "waystone:baked_egg"]
const CRUST_SIDES := 12

static var _meshes := {}


## Maillage de l'entrée `entry` (bloc ou objet), partagé, à ne pas modifier ; null : rien.
static func of(entry: Variant) -> ArrayMesh:
	if entry is int:
		return MatterMesh.mesh(entry) if entry != Blocks.AIR else null
	return mesh(str(entry))


## Vrai si l'entrée se tient dans le poing (sinon dans la paume).
static func in_fist(entry: Variant) -> bool:
	return entry is String and IN_FIST.has(ItemIcons.look_of(entry)["shape"])


## De combien l'incliner dans la main d'un Passeur (rad).
static func lean(entry: Variant) -> float:
	return -WS.AVATAR_FLAT_LEAN if entry is String and FLAT.has(ItemIcons.look_of(entry)["shape"]) else 0.0


static func mesh(key: String) -> ArrayMesh:
	if in_fist(key):
		return ToolMesh.mesh(key)
	var look := ItemIcons.look_of(key)
	var id := str(look)
	if not _meshes.has(id):
		_meshes[id] = sculpt(look["shape"], look["color"]).mesh(PasseurMesh.material(), PasseurMesh.glow_material())
	return _meshes[id]


## Les pièces de la forme `shape`, de couleur principale `color`. Pure.
static func sculpt(shape: String, color: Color) -> Sculpt:
	var s := Sculpt.new()
	var low := color.darkened(0.3)
	match shape:
		"waystone:berries":
			# Trois grosses baies, leurs deux feuilles.
			for b: Array in [[Vector3(-0.21, -0.17, 0.09), 0.23], [Vector3(0.20, -0.19, 0.12), 0.22], [Vector3(0.0, 0.08, -0.05), 0.21]]:
				s.piece()
				s.ball(b[0], Vector3.ONE * float(b[1]), color.lightened(0.06), low, 1)
			s.piece()
			s.tube([Vector3(0.0, 0.26, -0.04), Vector3(0.05, 0.42, -0.02)], [0.03, 0.022], [ItemIcons.TIE, ItemIcons.TIE], 5)
			for x: float in [-1.0, 1.0]:
				s.piece()
				s.blade(Vector3(0.03, 0.34, -0.03), Vector3(x * 0.40, 0.30, 0.10), Vector3(0.0, 0.4, 1.0), 0.13, 0.45, 0.03, ItemIcons.LEAF, ItemIcons.LEAF.lightened(0.15))
		"waystone:mushroom":
			for m: Array in [[Vector3(-0.10, -0.44, 0.0), 1.0], [Vector3(0.27, -0.44, 0.12), 0.58]]:
				var from := s.pieces.size()
				s.piece()
				s.lathe([[0.0, 0.13], [0.22, 0.10], [0.46, 0.09]], [ItemIcons.STEM.darkened(0.12), ItemIcons.STEM, ItemIcons.STEM], 8)
				s.piece()
				s.lathe([[0.42, 0.06], [0.40, 0.36], [0.47, 0.38], [0.62, 0.32], [0.75, 0.19], [0.80, 0.0]],
					[ItemIcons.STEM.darkened(0.15), color.darkened(0.25), color, color, color.lightened(0.1), color.lightened(0.14)], CRUST_SIDES)
				for a: float in [0.7, 2.2, 1.45]:
					s.piece(false)
					s.ball(Vector3(cos(a) * 0.27, 0.65, sin(a) * 0.27), Vector3(0.05, 0.03, 0.05), ItemIcons.STEM, ItemIcons.STEM, 0)
				s.move(Transform3D(Basis.from_scale(Vector3.ONE * float(m[1])), m[0]), from)
		"waystone:egg":
			s.piece()
			s.lathe([[-0.40, 0.0], [-0.36, 0.14], [-0.22, 0.27], [-0.04, 0.31], [0.14, 0.26], [0.30, 0.15], [0.39, 0.05], [0.40, 0.0]],
				[low, low, color.darkened(0.12), color, color, color.lightened(0.05), color.lightened(0.08), color.lightened(0.08)], CRUST_SIDES)
		"waystone:baked_egg":
			# Le blanc étalé, le jaune au milieu.
			s.piece()
			s.tube([Vector3(0.0, -0.30, 0.0), Vector3(0.0, -0.22, 0.0), Vector3(0.0, -0.15, 0.0), Vector3(0.0, -0.13, 0.0)],
				[Vector2(0.40, 0.36), Vector2(0.45, 0.40), Vector2(0.36, 0.32), Vector2(0.01, 0.01)], [low, color.darkened(0.08), color, color], 14,
				Vector3.RIGHT, false, false, func(_i: int, a: float) -> float: return 1.0 + 0.09 * sin(a * 3.0 + 0.6) + 0.05 * sin(a * 5.0))
			s.piece()
			s.ball(Vector3(0.03, -0.12, 0.02), Vector3(0.19, 0.13, 0.18), ItemIcons.YOLK, ItemIcons.YOLK.darkened(0.15), 1)
		"waystone:tart":
			# Le bord haut et plissé, la garniture, le croisillon.
			s.piece()
			s.lathe([[-0.34, 0.0], [-0.34, 0.32], [-0.06, 0.44], [0.03, 0.46], [0.05, 0.41], [-0.05, 0.36]],
				[low, low, color.darkened(0.06), color, color.lightened(0.14), color], 18)
			s.piece()
			s.disc(Vector3(0.0, -0.05, 0.0), Vector3.UP, Vector3.RIGHT, 0.37, [[1.0, ItemIcons.FILLING], [0.6, ItemIcons.FILLING.lightened(0.08)]], 14)
			for k in 4:
				s.piece()
				var turned := PI * 0.25 + (PI * 0.5 if k % 2 == 1 else 0.0)
				s.block(Sculpt.place(Basis(Vector3.UP, turned) * Vector3(0.0, -0.02, 0.15 if k < 2 else -0.13), turned), Vector3(0.66, 0.05, 0.075), 0.015,
					color.lightened(0.14), color, low)
		"waystone:cake":
			# Une galette bombée, semée de graines.
			s.piece()
			s.lathe([[-0.30, 0.0], [-0.29, 0.33], [-0.20, 0.44], [-0.08, 0.43], [0.02, 0.32], [0.06, 0.0]],
				[low, low, color.darkened(0.08), color, color.lightened(0.08), color.lightened(0.1)], CRUST_SIDES)
			for g: Array in [[0.12, 0.3], [0.24, 1.5], [0.25, 2.7], [0.27, 4.0], [0.22, 5.2]]:
				s.piece(false)
				s.ball(Vector3(cos(g[1]) * float(g[0]), 0.045 - float(g[0]) * 0.06, sin(g[1]) * float(g[0])), Vector3(0.055, 0.03, 0.035), ItemIcons.STEM, ItemIcons.STEM, 0)
		_:
			# Une bourse nouée.
			s.piece()
			s.lathe([[-0.42, 0.0], [-0.42, 0.24], [-0.28, 0.38], [-0.06, 0.34], [0.12, 0.16], [0.17, 0.11], [0.30, 0.22], [0.31, 0.16], [0.20, 0.05]],
				[low, low, color.darkened(0.08), color, color, color.darkened(0.15), color.lightened(0.1), color, low], CRUST_SIDES)
			s.piece()
			s.lathe([[0.12, 0.17], [0.15, 0.15], [0.19, 0.15]], [ItemIcons.TIE, ItemIcons.TIE.lightened(0.1), ItemIcons.TIE], CRUST_SIDES)
	return s
