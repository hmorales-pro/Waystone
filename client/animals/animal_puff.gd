class_name AnimalPuff
extends MultiMeshInstance3D
## Bouffée de poils ou de plumes d'une bête qu'on vient de frapper (jalon 10) :
## quelques brins aux couleurs de son pelage, qui s'envolent, tournoient,
## retombent et rapetissent jusqu'à disparaître. Affichage seulement. Pas de
## transparence ni de particules du moteur : pareil dans tous les moteurs de
## rendu. Fonction pure de l'âge et du numéro de la bouffée (piece).

const LIFE := 1.1
const PIECES := 12
## Part de la vie à partir de laquelle les brins rapetissent.
const SHRINK_AT := 0.55
## Chute (blocs/s²) et freinage dans l'air (par seconde).
const GRAVITY := 2.4
const DRAG := 2.6
## Vitesse de départ (blocs/s) : vers l'extérieur et vers le haut.
const SPEED_OUT := Vector2(0.9, 2.0)
const SPEED_UP := Vector2(0.8, 1.9)
const SPIN := 7.0
## Brins selon l'archétype du corps : largeur et longueur (blocs), et part de
## la chute (une plume plane, une goutte tombe). Sans entrée : des poils.
const HAIR := {"size": Vector2(0.035, 0.13), "fall": 0.7}
const SHAPES := {
	"waystone:walker_bird": {"size": Vector2(0.07, 0.2), "fall": 0.35},
	"waystone:hopper": {"size": Vector2(0.05, 0.05), "fall": 1.6},
	"waystone:crawler": {"size": Vector2(0.045, 0.045), "fall": 1.6},
	"waystone:swimmer": {"size": Vector2(0.06, 0.06), "fall": 1.6},
}

var age := 0.0

var _def := {}
var _serial := 0

static var _quad: QuadMesh


## Bouffée numéro `serial` d'une bête de l'espèce `def`, à ses pieds.
func setup(def: Dictionary, serial: int) -> void:
	_def = def
	_serial = serial
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _shared_quad()
	mm.instance_count = PIECES
	multimesh = mm
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in PIECES:
		mm.set_instance_color(i, piece_color(def, i))
	_draw_pieces()


## Fait avancer la bouffée ; faux quand elle est finie.
func advance(delta: float) -> bool:
	age += delta
	_draw_pieces()
	return age < LIFE


func _draw_pieces() -> void:
	for i in PIECES:
		multimesh.set_instance_transform(i, piece(_def, _serial, i, age))


## Couleur du brin `i` : le pelage, le ventre pour un sur trois.
static func piece_color(def: Dictionary, i: int) -> Color:
	return def["look"]["belly" if i % 3 == 2 else "coat"]


static func shape_of(def: Dictionary) -> Dictionary:
	return SHAPES.get(def["body"], HAIR)


## Place du brin `i` de la bouffée `serial`, `t` secondes après le coup, dans
## le repère de la bête (pieds à l'origine, l'avant vers -z).
static func piece(def: Dictionary, serial: int, i: int, t: float) -> Transform3D:
	var size: Vector3 = def["size"]
	var shape := shape_of(def)
	var a := TAU * (i + _roll(serial, i, 0)) / PIECES
	var out := Vector3(cos(a), 0.0, sin(a))
	# Départ : sur les flancs, à mi-hauteur du corps.
	var from := Vector3(out.x * size.x * 0.5, size.y * lerpf(0.45, 0.8, _roll(serial, i, 1)), out.z * size.z * 0.4)
	var speed := out * lerpf(SPEED_OUT.x, SPEED_OUT.y, _roll(serial, i, 2)) \
		+ Vector3.UP * lerpf(SPEED_UP.x, SPEED_UP.y, _roll(serial, i, 3))
	var glide := (1.0 - exp(-DRAG * t)) / DRAG
	var fall: float = GRAVITY * float(shape["fall"]) * 0.5 * t * t
	var pos := from + speed * glide + Vector3.DOWN * fall
	pos.y = maxf(pos.y, 0.02)
	var turn := Vector3(_roll(serial, i, 4), _roll(serial, i, 5), _roll(serial, i, 6)) * TAU + Vector3.ONE * SPIN * glide
	var left := 1.0 - smoothstep(SHRINK_AT, 1.0, t / LIFE)
	var s: Vector2 = shape["size"] * maxf(left, 0.001)
	return Transform3D(Basis.from_euler(turn).scaled_local(Vector3(s.x, s.y, 1.0)), pos)


## Tirage de 0 à 1 du brin `i` (`what` : lequel de ses tirages).
static func _roll(serial: int, i: int, what: int) -> float:
	return float(WorldFeatures.hash2(serial, i, what) & 0xffff) / 65535.0


static func _shared_quad() -> QuadMesh:
	if _quad == null:
		_quad = QuadMesh.new()
		_quad.size = Vector2.ONE
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = true
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.roughness = WS.STYLE_ROUGHNESS
		_quad.material = mat
	return _quad
