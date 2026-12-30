extends SceneTree
## Monter sur la tortue-île à pied : le vrai corps du Passeur, la vraie physique, les formes
## que donne GreatShape.hulls. Du pont d'un radeau collé à sa nageoire, du bout de la nageoire,
## et retour ; puis debout, en marchant et en sautant sur son dos, qui avance ou non.
##   godot --headless --fixed-fps 60 --path . -s tools/creatures/essais/quai.gd
## Code 1 si un trajet n'aboutit pas, s'il s'enfonce ou flotte de plus de 0,15 bloc, ou s'il
## glisse debout.

const DT := 1.0 / 60.0

var _corps: CharacterBody3D
var _dos: AnimatableBody3D
var _place := Transform3D.IDENTITY
var _va := Vector3.ZERO # du dos, blocs/s
var _tard := Vector3.ZERO
var _rates := 0


func _initialize() -> void:
	_run.call_deferred()


static func corps() -> CharacterBody3D:
	var out := CharacterBody3D.new()
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = WS.PLAYER_RADIUS
	cap.height = WS.PLAYER_HEIGHT
	cs.shape = cap
	cs.position.y = WS.PLAYER_HEIGHT * 0.5
	out.add_child(cs)
	out.floor_max_angle = deg_to_rad(WS.RELIEF_FLOOR_ANGLE)
	out.floor_snap_length = WS.RELIEF_FLOOR_SNAP
	return out


static func dos(cote: int) -> AnimatableBody3D:
	var out := AnimatableBody3D.new()
	out.sync_to_physics = true
	out.process_physics_priority = -1
	for points in GreatShape.hulls(GreatShape.turtle(cote)):
		var c := CollisionShape3D.new()
		var s := ConvexPolygonShape3D.new()
		s.points = points
		c.shape = s
		out.add_child(c)
	return out


func _run() -> void:
	_corps = corps()
	root.add_child(_corps)
	for cote: int in [1, -1]:
		_dos = dos(cote)
		var par := Vector3(cote * 11.4, 0, -2.3) # on passe par la nageoire, comme on la voit
		root.add_child(_dos)
		await _trajet("du bout de la nageoire au milieu du dos", Vector3(cote * 12.0, 1.3, -2.3), Vector3(0, 0, 0.5), par)
		await _trajet("du dos au bout de la nageoire", Vector3(0, 2.6, 0.5), Vector3(cote * 12.0, 0, -2.3))
		# Un radeau arrêté contre le contour : la nageoire passe au-dessus de ses planches.
		var haut := WS.RAFT_DECK_HEIGHT - WS.RAFT_DRAFT
		var bord := 0.0
		for p in GreatShape.outline(cote):
			bord = maxf(bord, p.x)
		var pont := StaticBody3D.new()
		var c := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = Vector3(3, 1, 4)
		c.shape = b
		pont.add_child(c)
		root.add_child(pont)
		for ecart: float in [0.0, 0.5, 1.0]:
			for long_: float in [0.0, 1.5, -1.5]:
				pont.position = Vector3(cote * (bord + ecart + 1.5), haut - 0.5, -2.3 + long_)
				await physics_frame
				var de := Vector3(cote * (bord + ecart + 2.4), haut + 0.05, -2.3 + long_)
				await _trajet("d'un pont à %.1f du contour, décalé de %.1f" % [ecart, long_], de, Vector3(0, 0, 0.5), par)
				await _trajet("et retour sur ce pont", Vector3(0, 2.6, 0.5), de * Vector3(1, 0, 1), par)
		pont.free()
		_dos.free()
	_dos = dos(0)
	root.add_child(_dos)
	for vite: float in [0.0, 1.0]:
		await _debout(vite)
	print("ESSAI quai : %d raté(s)" % _rates)
	quit(1 if _rates > 0 else 0)


func _pas(vers: Vector3, saute: bool) -> void:
	await physics_frame
	var avant := _tard
	_tard = _va
	_place.origin += _va * DT
	_dos.global_transform = _place
	var v := _corps.velocity
	var sol := _corps.is_on_floor()
	v.x = vers.x
	v.z = vers.z
	if not sol:
		v.y -= WS.PLAYER_GRAVITY * DT
	elif saute:
		v.y = WS.PLAYER_JUMP_VELOCITY
	var porte := _va - avant if sol else _va # comme Player : debout, le moteur porte déjà
	_corps.velocity = v + porte
	_corps.move_and_slide()
	_corps.velocity = Vector3(0, _corps.velocity.y, 0)


func _trajet(nom: String, de: Vector3, vers: Vector3, par := Vector3.INF) -> void:
	_place = Transform3D.IDENTITY
	_va = Vector3.ZERO
	_tard = Vector3.ZERO
	_dos.global_transform = _place
	_corps.velocity = Vector3.ZERO
	_corps.global_position = de
	for i in 20:
		await _pas(Vector3.ZERO, false)
	var t := 0.0
	var bas := INF
	while t < 12.0:
		var to := (par if par.is_finite() else vers) - _corps.global_position
		to.y = 0.0
		if to.length() < 0.3 and par.is_finite():
			par = Vector3.INF # passé par la nageoire : maintenant, tout droit
			continue
		if to.length() < 0.3:
			break
		await _pas(to.normalized() * minf(WS.PLAYER_WALK_SPEED, to.length() / DT), false)
		bas = minf(bas, _corps.global_position.y)
		t += DT
	var bon := t < 12.0 and bas > -0.35
	_rates += int(not bon)
	print("ESSAI %s : %s (%.1f s, au plus bas %.2f)" % [nom, "arrivé" if bon else "PAS ARRIVÉ, à " + str(_corps.global_position), t, bas])


func _debout(vite: float) -> void:
	_place = Transform3D.IDENTITY
	_va = Vector3(0, 0, -vite)
	_tard = _va
	_corps.velocity = Vector3.ZERO
	_corps.global_position = Vector3(1.5, 2.6, 1.0)
	for i in 40:
		await _pas(Vector3.ZERO, false)
	var de := _place.affine_inverse() * _corps.global_position
	for i in 60 * 30:
		await _pas(Vector3.ZERO, false)
	var glisse := (_place.affine_inverse() * _corps.global_position - de).length()
	var saut := 0.0
	for k in 20:
		de = _place.affine_inverse() * _corps.global_position
		await _pas(Vector3.ZERO, true)
		for i in 60:
			await _pas(Vector3.ZERO, false)
		saut = maxf(saut, (_place.affine_inverse() * _corps.global_position - de).length())
	var dedans := 0.0
	var dessus := 0.0
	for i in 60 * 40:
		var a := i * 0.011
		var but := Vector3(4.0 * cos(a), 0, 5.4 * sin(a * 1.37))
		var l := _place.affine_inverse() * _corps.global_position
		await _pas((but - Vector3(l.x, 0, l.z)).limit_length(1.0) * WS.PLAYER_WALK_SPEED, i % 170 == 0)
		l = _place.affine_inverse() * _corps.global_position
		var e := l.y - GreatShape.top(GreatShape.turtle(0), l.x, l.z)
		dedans = maxf(dedans, -e)
		if _corps.is_on_floor():
			dessus = maxf(dessus, e)
	var bon := glisse < 0.05 and saut < 0.05 and dedans < 0.15 and dessus < 0.15
	_rates += int(not bon)
	print("ESSAI à %.0f bloc/s : en 30 s debout, glisse de %.3f ; retombe à %.3f ; enfoncé %.3f, au-dessus %.3f. %s" % [vite, glisse, saut, dedans, dessus, "TENU" if bon else "PAS TENU"])
