extends SceneTree
## Voie (b) : SDF rempli en GDScript + VoxelMesherTransvoxel. Coût, et place
## laissée par un trou, une tranchée et une galerie d'un bloc.
const N := 19 # 16 + 1 + 2 de marge

func _initialize() -> void:
	var shape := WorldShape.new(123456789)
	var mesher := VoxelMesherTransvoxel.new()
	var sp := shape.find_spawn_point()
	var fill := []
	var mesh_us := []
	var tris := 0
	var count := 0
	for gz in range(-4, 4):
		for gx in range(-4, 4):
			var ox := (floori(sp.x / 16.0) + gx) * 16
			var oz := (floori(sp.z / 16.0) + gz) * 16
			for oy in [64]:
				var t0 := Time.get_ticks_usec()
				var b := VoxelBuffer.new()
				b.create(N, N, N)
				_fill(shape, b, ox, oy, oz)
				var t1 := Time.get_ticks_usec()
				var m := mesher.build_mesh(b, [], {})
				var t2 := Time.get_ticks_usec()
				fill.append(t1 - t0)
				mesh_us.append(t2 - t1)
				if m != null:
					tris += m.surface_get_array_index_len(0) / 3
					count += 1
	fill.sort()
	mesh_us.sort()
	print("SDF en GDScript : médiane %d µs ; Transvoxel : médiane %d µs ; %d triangles par chunk" % [fill[fill.size() / 2], mesh_us[mesh_us.size() / 2], tris / maxi(count, 1)])
	for solid: float in [-1.0, -0.5, -0.25]:
		_carved(mesher, solid)
	quit()

func _fill(shape: WorldShape, b: VoxelBuffer, ox: int, oy: int, oz: int) -> void:
	b.fill_f(1.0, VoxelBuffer.CHANNEL_SDF)
	for lz in N:
		for lx in N:
			var c := shape.column_f(ox - 1 + lx, oz - 1 + lz)
			var s := c.x + c.w - 0.5
			var lo := clampi(floori(s) - 2 - (oy - 1), 0, N)
			if lo > 0:
				b.fill_area_f(-1.0, Vector3i(lx, 0, lz), Vector3i(lx + 1, lo, lz + 1), VoxelBuffer.CHANNEL_SDF)
			for ly in range(lo, mini(lo + 5, N)):
				b.set_voxel_f(clampf(oy - 1 + ly + 0.5 - s, -1.0, 1.0), lx, ly, lz, VoxelBuffer.CHANNEL_SDF)

## Plein partout sauf une galerie 1 x 2 selon x ; solid : valeur du plein.
func _carved(mesher: VoxelMesher, solid: float) -> void:
	var b := VoxelBuffer.new()
	b.create(N, N, N)
	b.fill_f(solid, VoxelBuffer.CHANNEL_SDF)
	for x in N:
		b.set_voxel_f(1.0, x, 8, 8, VoxelBuffer.CHANNEL_SDF)
		b.set_voxel_f(1.0, x, 9, 8, VoxelBuffer.CHANNEL_SDF)
	var m := mesher.build_mesh(b, [], {})
	var v: PackedVector3Array = m.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var bb := m.get_aabb()
	# coupe : sommets d'un plan x
	var pts := {}
	for p in v:
		if absf(p.x - 8.0) < 0.01:
			pts[Vector2(snappedf(p.z, 0.01), snappedf(p.y, 0.01))] = true
	print("galerie 1 x 2, plein = %.2f : largeur %.2f, hauteur %.2f ; coupe %s" % [solid, bb.size.z, bb.size.y, pts.keys()])
