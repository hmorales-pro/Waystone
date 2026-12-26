class_name BodyGauges
extends Control
## Jauges du corps du Passeur (jalon 10, Voyage) : au-dessus de la barre de
## blocs, à gauche. Affichage seul : le serveur tient les forces
## (receive_body) ; rien n'est décidé ici.
##
## Une ligne par jauge : son icône dessinée (souffle pour les forces, bol pour
## l'appétit), puis WS.BODY_HEALTH_MAX crans. Un cran plein
## est une forme pleine, un cran vide son contour seul : l'état ne se lit
## jamais par la couleur seule. Visibles seulement avec le corps
## (WorldRules.body_enabled) ; effacées WS.BODY_GAUGES_HIDE_SECONDS après
## que tout est plein, de retour au moindre changement. Une blessure fait
## pulser la jauge et passer un léger voile sombre sur les bords (jamais de
## flash ni de rouge).

## Épaisseur du contour d'un cran vide et de l'ombre des formes.
## Contour de la flamme des forces, en hauteurs de cran.
const FLAME: Array[Vector2] = [Vector2(0.02, -0.12), Vector2(0.12, 0.2), Vector2(0.36, 0.42), Vector2(0.42, 0.7),
	Vector2(0.26, 0.96), Vector2(0.0, 1.05), Vector2(-0.26, 0.96), Vector2(-0.42, 0.7), Vector2(-0.34, 0.44),
	Vector2(-0.2, 0.52), Vector2(-0.12, 0.2)]
const LINE_WIDTH := 1.6
const SHADOW_WIDTH := 4.4
## Largeur réservée à l'icône, devant les crans.
const ICON_WIDTH := 22.0
## Agrandissement d'une jauge qui pulse (blessure).
const PULSE_SCALE := 1.25

## Forces (crans) et appétit, reçus du serveur ; l'appétit se montre en crans
## (Body.appetite_pips).
var health: int = WS.BODY_HEALTH_MAX
var appetite: float = WS.BODY_APPETITE_MAX
## Jauge de l'appétit montrée (WorldRules.appetite_enabled), à régler avant
## setup.
var appetite_shown := false
## Vrai avec le corps du Passeur (Voyage) : sinon rien n'est jamais montré.
var active := false
## Nombre de blessures montrées (tests).
var hurts_shown := 0

## Voile sombre des bords (enfant du HUD, plein écran), posé par le HUD.
var veil: Control
var _since_change := 0.0
var _pulse := 0.0
var _fade_tween: Tween
var _veil_tween: Tween
## Vrai pendant que la jauge est montrée (pas effacée, ni en train de l'être).
var _shown := false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	modulate.a = 0.0
	visible = false


## Taille des jauges (px).
static func gauge_size(rows: int) -> Vector2:
	var w := ICON_WIDTH + WS.BODY_HEALTH_MAX * (WS.BODY_GAUGE_PIP_SIZE + WS.BODY_GAUGE_PIP_GAP)
	var h := rows * WS.BODY_GAUGE_PIP_SIZE + maxi(rows - 1, 0) * WS.BODY_GAUGE_ROW_GAP
	return Vector2(w, h)


## Corps reçu avec le monde (`state` : {health, appetite}, ou null sans
## corps) : jauges actives ou pas du tout.
func setup(state: Variant) -> void:
	active = state is Dictionary
	if active:
		_apply(state)
		_show()
	else:
		visible = false
		modulate.a = 0.0
		_shown = false


## État reçu du serveur (receive_body) : {health, appetite, cause}. Une chute
## fait pulser la jauge et passer le voile. Revient vrai si un cran a changé.
func set_state(state: Dictionary, hurt := false) -> bool:
	if not active:
		return false
	var before := [health, Body.appetite_pips(appetite)]
	_apply(state)
	var changed := before != [health, Body.appetite_pips(appetite)]
	if hurt:
		_hurt()
	if changed or hurt:
		_show()
	return changed


func _apply(state: Dictionary) -> void:
	var h: Variant = state.get("health")
	if (h is int or h is float) and is_finite(float(h)):
		health = clampi(int(h), 0, WS.BODY_HEALTH_MAX)
	var a: Variant = state.get("appetite")
	if (a is int or a is float) and is_finite(float(a)):
		appetite = clampf(float(a), 0.0, WS.BODY_APPETITE_MAX)
	queue_redraw()


## Vrai si tout est plein (la jauge peut s'effacer).
func is_full() -> bool:
	return health >= WS.BODY_HEALTH_MAX \
		and (not appetite_shown or Body.appetite_pips(appetite) >= int(WS.BODY_APPETITE_MAX))


## Vrai si les jauges sont montrées (pas effacées).
func is_shown() -> bool:
	return active and _shown


func _show() -> void:
	_since_change = 0.0
	_shown = true
	visible = true
	if _fade_tween != null:
		_fade_tween.kill()
		_fade_tween = null
	modulate.a = 1.0


func _hurt() -> void:
	hurts_shown += 1
	_pulse = 1.0
	if veil != null:
		if _veil_tween != null:
			_veil_tween.kill()
		veil.visible = true
		veil.modulate.a = 0.0
		_veil_tween = veil.create_tween()
		_veil_tween.tween_property(veil, "modulate:a", WS.BODY_HURT_VEIL_ALPHA, WS.BODY_HURT_SECONDS * 0.5)
		_veil_tween.tween_property(veil, "modulate:a", 0.0, WS.BODY_HURT_SECONDS * 0.5)
		_veil_tween.tween_callback(func() -> void: veil.visible = false)


func _process(delta: float) -> void:
	if not active:
		return
	if _pulse > 0.0:
		_pulse = maxf(_pulse - delta / WS.BODY_HURT_SECONDS, 0.0)
		queue_redraw()
	if not _shown or not is_full():
		_since_change = 0.0 if not is_full() else _since_change
		return
	_since_change += delta
	if _since_change >= WS.BODY_GAUGES_HIDE_SECONDS and _fade_tween == null:
		_shown = false
		_fade_tween = create_tween()
		_fade_tween.tween_property(self, "modulate:a", 0.0, WS.BODY_GAUGES_FADE_SECONDS)
		_fade_tween.tween_callback(func() -> void:
			visible = false
			_fade_tween = null)


func _draw() -> void:
	var rows := 2 if appetite_shown else 1
	var pip := WS.BODY_GAUGE_PIP_SIZE
	var grow := 1.0 + (PULSE_SCALE - 1.0) * sin(_pulse * PI)
	_draw_flame(Vector2(0.0, 0.0), pip)
	for i in WS.BODY_HEALTH_MAX:
		var c := Vector2(ICON_WIDTH + i * (pip + WS.BODY_GAUGE_PIP_GAP) + pip * 0.5, pip * 0.5)
		_draw_pip(c, pip * 0.5 * grow, i < health)
	if rows > 1:
		var y := pip + WS.BODY_GAUGE_ROW_GAP
		var filled := Body.appetite_pips(appetite)
		_draw_bowl(Vector2(0.0, y), pip)
		for i in WS.BODY_HEALTH_MAX:
			var c := Vector2(ICON_WIDTH + i * (pip + WS.BODY_GAUGE_PIP_GAP) + pip * 0.5, y + pip * 0.5)
			_draw_pip(c, pip * 0.5, i < filled)


## Un cran : losange plein (cran plein) ou son contour seul (cran vide).
func _draw_pip(c: Vector2, r: float, full: bool) -> void:
	var pts := PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)])
	var closed := pts.duplicate()
	closed.append(pts[0])
	draw_polyline(closed, UiStyle.OUTLINE, SHADOW_WIDTH, true)
	if full:
		draw_colored_polygon(pts, UiStyle.CREAM)
	else:
		draw_polyline(closed, UiStyle.CREAM, LINE_WIDTH, true)


## Icône des forces : une petite flamme (les bulles, elles, sont au souffle : BreathGauge).
func _draw_flame(at: Vector2, h: float) -> void:
	var pts := PackedVector2Array()
	for p in FLAME:
		pts.append(at + Vector2((ICON_WIDTH - 4.0) * 0.5, 0.0) + p * h)
	pts.append(pts[0])
	draw_polyline(pts, UiStyle.OUTLINE, SHADOW_WIDTH, true)
	draw_polyline(pts, UiStyle.CREAM, LINE_WIDTH, true)


## Icône de l'appétit : un bol.
func _draw_bowl(at: Vector2, h: float) -> void:
	var c := at + Vector2((ICON_WIDTH - 4.0) * 0.5, h * 0.35)
	var r := (ICON_WIDTH - 8.0) * 0.5
	draw_arc(c, r, 0.0, PI, 12, UiStyle.OUTLINE, SHADOW_WIDTH, true)
	draw_arc(c, r, 0.0, PI, 12, UiStyle.CREAM, LINE_WIDTH, true)
	draw_line(c + Vector2(-r - 1.0, 0.0), c + Vector2(r + 1.0, 0.0), UiStyle.CREAM, LINE_WIDTH, true)
