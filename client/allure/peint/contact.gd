extends RefCounted
## Ombres de contact (contact.gdshader) : de petites nappes rondes qui épousent
## le sol. On en réunit autant qu'on veut dans un seul maillage. Threads.

const COTES := 12

var pos := PackedVector3Array()
var uv := PackedVector2Array()
var idx := PackedInt32Array()


## Nappe ovale autour de `c` (monde), demi-axes `axes`, tournée de `tour` ;
## `sol` : Callable(x, z) -> hauteur. `o` : origine du maillage.
func nappe(c: Vector2, axes: Vector2, tour: float, sol: Callable, o := Vector3.ZERO) -> void:
	var debut := pos.size()
	pos.append(Vector3(c.x, float(sol.call(c.x, c.y)) + 0.05, c.y) - o)
	uv.append(Vector2.ZERO)
	for r in 2:
		var k: float = [0.55, 1.0][r]
		for i in COTES:
			var a := TAU * i / COTES
			var d := Vector2(cos(a) * axes.x, sin(a) * axes.y).rotated(-tour) * k
			pos.append(Vector3(c.x + d.x, float(sol.call(c.x + d.x, c.y + d.y)) + 0.05, c.y + d.y) - o)
			uv.append(Vector2(k, 0))
	for i in COTES:
		var j := (i + 1) % COTES
		idx.append_array([debut, debut + 1 + i, debut + 1 + j,
			debut + 1 + i, debut + 1 + COTES + i, debut + 1 + COTES + j, debut + 1 + i, debut + 1 + COTES + j, debut + 1 + j])


func maillage() -> ArrayMesh:
	if pos.is_empty():
		return null
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = pos
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m
