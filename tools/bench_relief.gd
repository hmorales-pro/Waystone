extends SceneTree
## Coût du calcul GDScript d'un carré de relief 16 x 16.
func _initialize() -> void:
	ReliefMesh.prepare()
	var shape := WorldShape.new(123456789)
	var edits := ChunkEdits.new()
	var sp := shape.find_spawn_point()
	print("départ ", sp)
	var all := []
	var tri := 0
	var us := []
	for gz in range(-12, 12):
		for gx in range(-12, 12):
			var k := Vector2i(floori(sp.x / 16.0) + gx, floori(sp.z / 16.0) + gz)
			var r := ReliefMesh.new()
			r.build(shape, edits, k)
			us.append(r.usec)
			tri += r.cells.size()
	us.sort()
	print("sans modification : médiane %d µs, 95e %d µs, max %d µs, %d triangles en moyenne" % [us[us.size() / 2], us[int(us.size() * 0.95)], us[-1], tri / us.size()])
	# montagnes : le carré le plus haut du monde
	var best := Vector2i.ZERO
	var bh := 0
	for z in range(0, 2048, 32):
		for x in range(0, 2048, 32):
			var h := shape.surface_height(x, z)
			if h > bh:
				bh = h
				best = Vector2i(x, z)
	us = []
	tri = 0
	for gz in range(-4, 4):
		for gx in range(-4, 4):
			var r := ReliefMesh.new()
			r.build(shape, edits, Vector2i(best.x / 16 + gx, best.y / 16 + gz))
			us.append(r.usec)
			tri += r.cells.size()
	us.sort()
	print("montagne %s h=%d : médiane %d µs, max %d µs, %d triangles" % [best, bh, us[us.size() / 2], us[-1], tri / us.size()])
	# carré très modifié : maison et trou, 600 modifications
	var o := Vector3i(floori(sp.x / 16.0) * 16, 0, floori(sp.z / 16.0) * 16)
	for i in 600:
		var p := o + Vector3i(i % 12 + 2, 0, (i / 12) % 10 + 2)
		var h := shape.surface_height(p.x, p.z)
		p.y = h - 1 - i / 120 if i % 2 == 0 else h + i / 120
		edits.set_block(p, Blocks.AIR if i % 2 == 0 else (Blocks.PLANKS if i % 3 else Blocks.DIRT), shape.block_at(p.x, p.y, p.z))
	var t := []
	for i in 9:
		var r := ReliefMesh.new()
		r.build(shape, edits, Vector2i(o.x / 16, o.z / 16))
		t.append(r.usec)
	t.sort()
	print("carré de 600 modifications : %d µs" % t[4])
	# collision
	var r := ReliefMesh.new()
	r.build(shape, ChunkEdits.new(), Vector2i(best.x / 16, best.y / 16))
	var t0 := Time.get_ticks_usec()
	for i in 20:
		var sh := ConcavePolygonShape3D.new()
		sh.set_faces(r.pos)
		var b := PhysicsServer3D.body_create()
		PhysicsServer3D.body_set_mode(b, PhysicsServer3D.BODY_MODE_STATIC)
		PhysicsServer3D.body_add_shape(b, sh.get_rid())
		PhysicsServer3D.body_set_space(b, root.world_3d.space)
	print("collision (%d triangles) : %d µs" % [r.cells.size(), (Time.get_ticks_usec() - t0) / 20])
	t0 = Time.get_ticks_usec()
	for i in 1000:
		shape.column_f(1000 + i % 30, 1000 + i / 30)
	print("column_f : %.2f µs" % ((Time.get_ticks_usec() - t0) / 1000.0))
	t0 = Time.get_ticks_usec()
	for i in 1000:
		shape.column(1000 + i % 30, 1000 + i / 30)
	print("column : %.2f µs" % ((Time.get_ticks_usec() - t0) / 1000.0))
	quit()
