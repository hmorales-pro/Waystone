class_name ArmMesh
extends RefCounted
## Le bras droit du Passeur en vue subjective (FirstPersonArms) : une manche
## ample à revers et une main aux doigts ronds, aux couleurs de l'apparence.
## Formes douces (Sculpt), à taille réelle (blocs).
##
## Repère d'une main : le poignet à l'origine, les doigts vers -Z, la paume vers
## +Y, le pouce vers +X. La manche va du poignet (y = -SLEEVE) au coude (y = 0).
## Une main ne change que par la courbe de ses doigts (FINGERS, THUMBS).

## Mains (clés de build) : ouverte sous ce qu'elle tient, au repos, fermée sur le
## manche d'un outil.
const HOLD := "hand_hold"
const REST := "hand_rest"
const GRIP := "hand_grip"
const HANDS: Array[String] = [HOLD, REST, GRIP]
const SLEEVE := "sleeve"

## Longueur de la manche : elle sort de l'écran dans toutes les poses.
const LENGTH := 0.34
const SIDES := 10
## Profil de la manche, du poignet au coude : [distance au poignet, demi-largeur,
## teinte]. Teintes : l'intérieur du revers, le revers, le galon (la couleur de
## l'écharpe, comme au bas de la cape), l'étoffe à l'ombre du revers, l'étoffe,
## l'étoffe vers le coude.
enum Tone { INSIDE, CUFF, BRAID, FOLD, COAT, ELBOW }
const PROFILE := [[0.0, 0.025, Tone.INSIDE], [0.001, 0.035, Tone.INSIDE], [0.006, 0.0395, Tone.CUFF], [0.027, 0.0400, Tone.CUFF],
	[0.0271, 0.0402, Tone.BRAID], [0.036, 0.0392, Tone.BRAID], [0.0361, 0.0355, Tone.FOLD], [0.050, 0.0430, Tone.COAT],
	[0.062, 0.0408, Tone.FOLD], [0.082, 0.0452, Tone.COAT], [0.096, 0.0436, Tone.FOLD], [0.125, 0.0480, Tone.COAT],
	[LENGTH, 0.060, Tone.ELBOW]]
## Plis de l'étoffe qui bouffe sous le galon (part de la demi-largeur).
const FOLDS := 0.05
const INSIDE_SHADE := 0.45
const FOLD_SHADE := 0.20
const ELBOW_SHADE := 0.14
## Manteau mêlé à l'écharpe : le galon de la cape peinte (habit.gd).
const BRAID_COAT := 0.35

## Paume, du dedans de la manche aux jointures : [z, demi-largeur, demi-épaisseur].
const PALM := [[0.014, 0.0190, 0.0160], [0.002, 0.0210, 0.0165], [-0.030, 0.0325, 0.0180], [-0.064, 0.0345, 0.0150]]
const WRIST_SHADE := 0.16
## Doigts, de l'auriculaire à l'index : écart (x), longueur ; demi-épaisseur à la
## base et au bout. Le pouce : demi-épaisseurs.
const FINGER_X: Array[float] = [-0.0262, -0.0088, 0.0088, 0.0262]
const FINGER_LENGTH: Array[float] = [0.80, 0.95, 1.0, 0.92]
const FINGER_THICK := Vector2(0.0100, 0.0078)
const THUMB_THICK := Vector2(0.0118, 0.0088)
## Courbe d'un doigt depuis sa jointure (y vers la paume, z vers l'avant).
const KNUCKLE_Z := -0.064
const FINGERS := {
	HOLD: [Vector2(0.0, 0.0), Vector2(0.002, -0.028), Vector2(0.015, -0.050), Vector2(0.036, -0.060)],
	REST: [Vector2(0.0, 0.0), Vector2(0.004, -0.025), Vector2(0.018, -0.043), Vector2(0.034, -0.046)],
	GRIP: [Vector2(0.0, 0.0), Vector2(0.004, -0.028), Vector2(0.027, -0.038), Vector2(0.046, -0.024), Vector2(0.044, -0.006)],
}
const THUMBS := {
	HOLD: [Vector3(0.024, 0.002, -0.010), Vector3(0.050, 0.014, -0.028), Vector3(0.060, 0.038, -0.044), Vector3(0.055, 0.058, -0.054)],
	REST: [Vector3(0.024, 0.002, -0.010), Vector3(0.041, 0.010, -0.034), Vector3(0.037, 0.021, -0.058), Vector3(0.027, 0.028, -0.074)],
	GRIP: [Vector3(0.024, 0.002, -0.010), Vector3(0.043, 0.022, -0.032), Vector3(0.037, 0.046, -0.056), Vector3(0.018, 0.052, -0.074)],
}
## Un doigt sur deux un peu plus sombre : ils se lisent un à un.
const FINGER_SHADE := 0.05
## Axe du manche d'un outil (ToolMesh) au creux du poing GRIP.
const GRIP_AT := Vector3(0.0, 0.026, -0.078)


## Pièces du bras pour l'apparence `a` : {SLEEVE, HOLD, REST, GRIP : maillage}.
static func build(a: Dictionary) -> Dictionary:
	var t: float = PasseurMesh.BUILD_THICKNESS.get(a.get("build", ""), 1.0)
	var c := Appearance.colors_of(a)
	var out := {SLEEVE: _sleeve(t, tones(a))}
	for hand in HANDS:
		out[hand] = _hand(t, c["skin"], hand)
	return out


## Couleurs de la manche, par Tone.
static func tones(a: Dictionary) -> Array[Color]:
	var c := Appearance.colors_of(a)
	var coat: Color = c["coat"]
	var cuff := Appearance.cuff_color(coat, c["skin"], PasseurMesh.CUFF_SHADE)
	return [cuff.darkened(INSIDE_SHADE), cuff, (c["scarf"] as Color).lerp(coat, BRAID_COAT).lightened(0.05), coat.darkened(FOLD_SHADE), coat,
		coat.darkened(ELBOW_SHADE)]


static func _sleeve(t: float, tint: Array[Color]) -> ArrayMesh:
	var axis: Array = []
	var radii: Array = []
	var colors: Array = []
	for p: Array in PROFILE:
		axis.append(Vector3(0.0, float(p[0]) - LENGTH, 0.0))
		radii.append(float(p[1]) * t)
		colors.append(tint[p[2]])
	var s := Sculpt.new()
	s.piece()
	s.tube(axis, radii, colors, SIDES, Vector3.RIGHT, false, false, func(i: int, a: float) -> float:
		return 1.0 + (FOLDS * sin(a * 3.0 + i * 0.9) if int(PROFILE[i][2]) >= Tone.FOLD else 0.0))
	# Le fond de la manche, derrière le poignet.
	s.disc(Vector3(0.0, 0.003 - LENGTH, 0.0), Vector3.DOWN, Vector3.RIGHT, 0.036 * t, [[1.0, tint[Tone.INSIDE]]], SIDES)
	return s.mesh(null)


static func _hand(t: float, skin: Color, hand: String) -> ArrayMesh:
	var s := Sculpt.new()
	s.piece()
	var axis: Array = []
	var radii: Array = []
	for p: Array in PALM:
		axis.append(Vector3(0.0, 0.0, p[0]))
		radii.append(Vector2(p[1], p[2]) * t)
	var wrist := skin.darkened(WRIST_SHADE)
	s.tube(axis, radii, [wrist, wrist, skin, skin.lightened(0.03)], 8)
	for i in 4:
		var line: Array = []
		var thick: Array = []
		var tint: Array = []
		var curve: Array = FINGERS[hand]
		for k in curve.size():
			var u := float(k) / (curve.size() - 1)
			var p: Vector2 = curve[k] * FINGER_LENGTH[i]
			line.append(Vector3(FINGER_X[i] * t * (1.0 + 0.10 * sin(PI * u)), p.x, KNUCKLE_Z + p.y))
			thick.append(lerpf(FINGER_THICK.x, FINGER_THICK.y, u) * t)
			tint.append(skin.darkened(FINGER_SHADE * (i % 2)).lightened(0.06 * u))
		s.tube(line, thick, tint, 6)
	var line: Array = []
	var thick: Array = []
	for k in 4:
		line.append((THUMBS[hand][k] as Vector3) * Vector3(t, 1.0, 1.0))
		thick.append(lerpf(THUMB_THICK.x, THUMB_THICK.y, k / 3.0) * t)
	s.tube(line, thick, [skin, skin, skin.lightened(0.03), skin.lightened(0.07)], 6)
	return s.mesh(null)
