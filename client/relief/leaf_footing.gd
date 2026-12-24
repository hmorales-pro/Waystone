class_name LeafFooting
extends StaticBody3D
## Ce qui porte et arrête le Passeur dans le feuillage (relief sans cubes ; ici
## seulement, autour de lui seulement). Un arbre entier se voit en couronne, pas
## en cubes : ses feuilles portent qui se tient dessus et laissent passer qui est
## dessous ou à côté, sinon on bute dans des cubes que rien ne montre. Une feuille
## posée, ou le reste d'un arbre entamé, arrête de tous côtés.

const SIDE := 2 # colonnes autour de celle des pieds
const BELOW := 3 # une chute ne passe jamais plus d'un bloc par image
const ABOVE := 3
const TOP_MARGIN := 0.1 # blocs : pieds un peu dans le dessus d'une feuille

var world: World
var _box := BoxShape3D.new()
var _cell := Vector3i(0, -1000, 0)
var _version := -1 # ForetView.montrees de la dernière lecture
var _walls: Array[Vector3i] = [] # arrêtent de tous côtés
var _crowns: Array[Vector3i] = [] # d'un arbre entier
var _held: Array[Vector3i] = []


func _init(p_world: World) -> void:
	name = "Feuillage"
	world = p_world
	collision_layer = ReliefView.LAYER
	collision_mask = 0
	# Le sol montré peut passer un demi-bloc au-dessus de la grille : seule la
	# moitié haute d'une feuille se touche, la tête ne bute pas sous une branche.
	_box.size = Vector3(1.0, 1.0 - WS.RELIEF_HALF_STEP, 1.0)
	world.block_changed.connect(_on_block_changed)


## À appeler avant de bouger le Passeur, pieds en `feet` ; `forest` : null si
## aucune forêt n'est montrée.
func hold(feet: Vector3, forest: ForetView) -> void:
	var cell := Vector3i(feet.floor())
	var version := forest.montrees if forest != null else 0
	if cell != _cell or version != _version:
		_cell = cell
		_version = version
		_read(forest)
	var wanted := _walls.duplicate()
	for p in _crowns:
		if p.y + 1.0 <= feet.y + TOP_MARGIN:
			wanted.append(p)
	if wanted == _held:
		return
	_held = wanted
	PhysicsServer3D.body_clear_shapes(get_rid())
	for p in _held:
		PhysicsServer3D.body_add_shape(get_rid(), _box.get_rid(),
			Transform3D(Basis.IDENTITY, Vector3(p) + Vector3(0.5, (1.0 + WS.RELIEF_HALF_STEP) * 0.5, 0.5)))


func _read(forest: ForetView) -> void:
	_walls.clear()
	_crowns.clear()
	for z in range(-SIDE, SIDE + 1):
		for x in range(-SIDE, SIDE + 1):
			for y in range(-BELOW, ABOVE + 1):
				var p := _cell + Vector3i(x, y, z)
				if world.get_block(p) != Blocks.LEAVES:
					continue
				if forest != null and forest.dans_un_entier(p):
					_crowns.append(p)
				else:
					_walls.append(p)


func _on_block_changed(_pos: Vector3i, _id: int) -> void:
	_version = -1
