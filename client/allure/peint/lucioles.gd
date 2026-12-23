extends MeshInstance3D
## Quelques lucioles au-dessus de la prairie, la nuit : une par carré de
## CARRE blocs au plus, toujours au même endroit (fonction pure de la seed et des
## coordonnées). Affichage seulement ; un appel de dessin, aucun de jour.

const CARRE := 6
const RAYON := 7 # carrés

var jeu: Node
var _ici := Vector2i(1 << 30, 0)


func _ready() -> void:
	jeu.world.block_changed.connect(func(_p: Vector3i, _id: int) -> void:
		if visible:
			_ici = Vector2i(1 << 30, 0)) # un sol creusé ou bâti n'en a plus


func _process(_delta: float) -> void:
	if jeu == null or not is_instance_valid(jeu) or jeu.local_player == null or not is_instance_valid(jeu.local_player):
		return
	visible = DayCycle.night_factor(jeu.sky.time) > 0.3
	if not visible:
		return
	var p: Vector3 = jeu.local_player.global_position
	var c := Vector2i(floori(p.x / CARRE), floori(p.z / CARRE))
	if maxi(absi(c.x - _ici.x), absi(c.y - _ici.y)) > 1:
		_ici = c
		_semer()


func _semer() -> void:
	var pos := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var shape: WorldShape = jeu.world.shape
	var edits: ChunkEdits = jeu.world.edits
	var graine := WorldShape.derive_seed(shape.world_seed, WS.FIREFLY_SALT)
	for z in range(_ici.y - RAYON, _ici.y + RAYON + 1):
		for x in range(_ici.x - RAYON, _ici.x + RAYON + 1):
			var h := WorldFeatures.hash2(graine, x, z)
			if h % 100 > 80:
				continue
			var a := Vector2(x + float((h >> 8) & 0xFF) / 255.0, z + float((h >> 16) & 0xFF) / 255.0) * CARRE
			var col := shape.column(floori(a.x), floori(a.y))
			if col.z != Blocks.GRASS or edits.get_block(Vector3i(floori(a.x), col.x - 1, floori(a.y))) >= 0 \
					or edits.get_block(Vector3i(floori(a.x), col.x, floori(a.y))) >= 0:
				continue
			var sol: float = jeu.world.shown_floor(a.x, a.y, col.x + 1.5) # carrés déjà lus : pas d'à-coup
			if is_nan(sol):
				continue
			var o := Vector3(a.x, sol + 0.6 + float((h >> 24) & 0x7F) / 127.0 * 1.1, a.y)
			for q: Vector2 in [Vector2(-1, -1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1)]:
				pos.append(o)
				uv.append(q)
				uv2.append(Vector2(float(h & 0xFFFF) / 65535.0, 0))
	if pos.is_empty():
		mesh = null
		return
	var t := []
	t.resize(Mesh.ARRAY_MAX)
	t[Mesh.ARRAY_VERTEX] = pos
	t[Mesh.ARRAY_TEX_UV] = uv
	t[Mesh.ARRAY_TEX_UV2] = uv2
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, t)
	mesh = m
