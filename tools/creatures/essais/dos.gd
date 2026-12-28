extends SceneTree
## Essai 1 (docs/plan_creatures.md §8) : marcher sur la tortue. Le corps du Passeur,
## la vraie physique, un dos qui avance à 1 bloc/s d'après une horloge reçue avec
## 150 ms de retard et recalée sans jamais reculer. Rien n'est branché dans le jeu.
##   godot --headless --fixed-fps 60 --path . -s tools/creatures/essais/dos.gd
## Code 1 si une condition n'est pas tenue. On continue si : debout, il ne glisse
## pas de plus de 0,1 bloc par minute ; il n'est jamais à plus de 0,25 bloc dans le
## dos ni au travers ; un saut sur place retombe à moins de 0,1 bloc.

const DEMI := Vector3(6.0, 2.7, 7.6) # la mère (tools/creatures/retenues.gd)
const VITESSE := 1.0
const TOUR := 60.0 # rayon de virage, bien plus serré que sa boucle
const MINUTES := 5.0


class Dos extends AnimatableBody3D:
	var horloge := 0.0 # ce que le client croit
	var place := Transform3D.IDENTITY
	var vit := Vector3.ZERO
	var tourne := 0.0
	var tard := Vector3.ZERO
	var tard_tourne := 0.0
	var pris := false

	func _init() -> void:
		sync_to_physics = true
		process_physics_priority = -1
		var c := CollisionShape3D.new()
		var s := ConvexPolygonShape3D.new()
		var p := PackedVector3Array()
		for i in 9:
			for j in 28:
				var f := PI * 0.62 * i / 8.0
				p.append(Vector3(sin(f) * cos(TAU * j / 28), cos(f), sin(f) * sin(TAU * j / 28)) * DEMI - Vector3(0, 0.3, 0))
		s.points = p
		c.shape = s
		add_child(c)

	static func a(t: float) -> Transform3D:
		var u := t * VITESSE / TOUR
		return Transform3D(Basis(Vector3.UP, -u - PI / 2), Vector3(cos(u), 0, sin(u)) * TOUR)

	func va(t: float, dt: float) -> void:
		var but := a(t)
		tard = vit
		tard_tourne = tourne
		if pris:
			vit = (but.origin - place.origin) / dt
			tourne = angle_difference(place.basis.get_euler().y, but.basis.get_euler().y) / dt
		pris = true
		place = but
		global_transform = but

	func vitesse_en(p: Vector3, dt: float) -> Vector3:
		var bras := p - (place.origin - vit * dt)
		return vit + (bras.rotated(Vector3.UP, tourne * dt) - bras) / dt

	func retard_en(p: Vector3, dt: float) -> Vector3:
		return vitesse_en(p, dt) - tard - Vector3(0, tard_tourne, 0).cross(p - place.origin)


func _initialize() -> void:
	_run.call_deferred()


static func haut(l: Vector3) -> float:
	var k := 1.0 - l.x * l.x / (DEMI.x * DEMI.x) - l.z * l.z / (DEMI.z * DEMI.z)
	return -0.3 + DEMI.y * sqrt(maxf(k, 0.0))


func _run() -> void:
	var dos := Dos.new()
	root.add_child(dos)
	var corps := CharacterBody3D.new()
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = WS.PLAYER_RADIUS
	cap.height = WS.PLAYER_HEIGHT
	cs.shape = cap
	cs.position.y = WS.PLAYER_HEIGHT * 0.5
	corps.add_child(cs)
	corps.floor_max_angle = deg_to_rad(WS.RELIEF_FLOOR_ANGLE)
	corps.floor_snap_length = WS.RELIEF_FLOOR_SNAP
	root.add_child(corps)
	var dt := 1.0 / 60.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 19
	dos.va(0.0, dt)
	corps.global_position = Dos.a(0.0) * Vector3(1.0, 2.6, 1.0)
	var vrai := 0.0
	var cible := 0.0 # dernière horloge reçue, avancée depuis
	var glisse := 0.0 # pire glissade debout, blocs par minute
	var saut := 0.0
	var dedans := 0.0
	var vole := 0.0
	var tombe := 0
	var recule := 0
	var sauts := 0
	var phase := 0
	var reste := 0.0
	var depart := Vector3.ZERO
	var dir := Vector3.ZERO
	var en_saut := false
	var n := int(MINUTES * 60.0 / dt)
	for i in n:
		await physics_frame
		vrai += dt
		cible += dt
		if i % 300 == 0: # toutes les 5 s, avec retard et gigue
			cible = vrai - 0.15 - rng.randf() * 0.1
		var avant := dos.horloge
		dos.horloge += dt * clampf(1.0 + (cible - dos.horloge) * 0.5, 0.9, 1.1)
		recule += int(dos.horloge < avant)
		dos.va(dos.horloge, dt)
		var l := dos.place.affine_inverse() * corps.global_position
		reste -= dt
		if reste <= 0.0:
			if phase == 0 and i > 60:
				glisse = maxf(glisse, Vector2(l.x - depart.x, l.z - depart.z).length() * 60.0 / 8.0)
			phase = (phase + 1) % 3 # 0 debout, 1 marche, 2 sauts sur place
			reste = [8.0, 6.0, 4.0][phase]
			depart = l
		if phase == 1:
			if i % 40 == 0 or Vector2(l.x / 4.6, l.z / 6.0).length() > 0.75: # revient vers le milieu au bord
				var but := Vector3(rng.randf_range(-3, 3), 0, rng.randf_range(-4, 4))
				dir = (dos.place.basis * (but - Vector3(l.x, 0, l.z))).normalized()
		else:
			dir = Vector3.ZERO
		var v := corps.velocity
		var pas := WS.PLAYER_SPRINT_SPEED if i % 1200 > 800 else WS.PLAYER_WALK_SPEED
		v.x = dir.x * pas
		v.z = dir.z * pas
		var sol := corps.is_on_floor()
		if sol:
			if en_saut:
				en_saut = false
				if phase == 2:
					saut = maxf(saut, Vector2(l.x - depart.x, l.z - depart.z).length())
			if phase == 2 or (phase == 1 and i % 90 == 0):
				v.y = WS.PLAYER_JUMP_VELOCITY
				en_saut = true
				sauts += 1
				if phase == 2:
					depart = l
		else:
			v.y -= WS.PLAYER_GRAVITY * dt
		var porte := dos.retard_en(corps.global_position, dt) if sol else dos.vitesse_en(corps.global_position, dt)
		corps.velocity = v + Vector3(porte.x, 0, porte.z)
		corps.move_and_slide()
		var y := corps.velocity.y
		corps.velocity = Vector3(0, y, 0)
		l = dos.place.affine_inverse() * corps.global_position
		var e := l.y - haut(l)
		if i > 60 and absf(l.x) < 5.0 and absf(l.z) < 6.5:
			dedans = maxf(dedans, -e)
			if corps.is_on_floor():
				vole = maxf(vole, e)
		if l.y < 0.0:
			tombe += 1
			corps.global_position = dos.place * Vector3(1.0, 2.8, 1.0)
	var tenu := glisse <= 0.1 and saut <= 0.1 and dedans <= 0.25 and vole <= 0.25 and tombe == 0 and recule == 0
	print("ESSAI 1 : %.0f min, %d sauts. Glissade debout %.3f bloc/min ; retombée d'un saut à %.3f ; enfoncé %.3f, au-dessus %.3f ; passé au travers %d fois ; horloge en arrière %d fois. %s" % [
		MINUTES, sauts, glisse, saut, dedans, vole, tombe, recule, "TENU" if tenu else "PAS TENU"])
	quit(0 if tenu else 1)
