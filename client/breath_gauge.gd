class_name BreathGauge
extends Control
## Le souffle, la tête sous l'eau : une rangée de bulles au-dessus de la barre de blocs, à
## droite, en face des forces et de l'appétit (Voyage). Affichage seul (Player.breath).
##
## Une bulle entière est ronde et pleine, celle qui s'en va rapetisse, une bulle partie ne
## laisse qu'un point : la forme le dit, pas la couleur. Près de la fin, celles qui restent
## tremblent et les bords de l'image s'assombrissent : jamais de rouge, jamais d'éclair.
## Absente à l'air : elle s'efface quand tout est revenu. Les WS.BREATH_NAMED premières fois,
## le mot « souffle » est écrit à côté : des bulles seules ne disent pas ce qu'elles comptent.

const SHADOW_WIDTH := 4.6
const LINE_WIDTH := 2.0
const HEART_ALPHA := 0.4
const FADE_SECONDS := 0.25
## Rayon d'une bulle partie, et tremblement (px ; par seconde) près de la fin.
const GONE_RADIUS := 1.8
const SHAKE := Vector2(0.9, 1.6)
const SHAKE_RATE := 7.0
const NAME := "souffle"
const NAME_GAP := 10.0
## Ce qu'il faut l'avoir vu pour que cela compte (s) : tomber à l'eau n'apprend rien.
const NAME_SECONDS := 2.0

var breath: Breath
## Voile sombre des bords (plein écran, sous la jauge).
var veil: Control
## Ce que le joueur sait déjà (Hud) ; null : le mot s'écrit toujours.
var lessons: GestureLessons
var _name: Label
var _named := 0.0
var _time := 0.0
var _full_for := INF


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	modulate.a = 0.0
	visible = false
	_name = UiStyle.label(NAME, UiStyle.WORLD_LABEL)
	_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_name.visible = false
	add_child(_name)


static func gauge_size() -> Vector2:
	return Vector2(WS.BREATH_BUBBLES * (WS.BREATH_BUBBLE_SIZE + WS.BREATH_BUBBLE_GAP) - WS.BREATH_BUBBLE_GAP, WS.BREATH_BUBBLE_SIZE)


func is_shown() -> bool:
	return visible and _full_for < WS.BREATH_HIDE_SECONDS


## Vrai si le mot est écrit à côté d'elles.
func is_named() -> bool:
	return visible and _name.visible


## Elle paraît : le mot vient avec elle, tant qu'on ne l'a pas assez lu.
func _appear() -> void:
	_name.visible = lessons == null or not lessons.knows(GestureLessons.BREATH)
	_named = 0.0
	var wide := _name.get_minimum_size()
	_name.size = wide
	_name.position = Vector2(-wide.x - NAME_GAP, (size.y - wide.y) * 0.5)


func _process(delta: float) -> void:
	if breath == null:
		return
	_time += delta
	if not visible and not breath.is_full():
		_appear()
	if is_named() and lessons != null and _named < NAME_SECONDS:
		_named += delta
		if _named >= NAME_SECONDS:
			lessons.succeeded(GestureLessons.BREATH)
	_full_for = _full_for + delta if breath.is_full() else 0.0
	modulate.a = move_toward(modulate.a, 1.0 if _full_for < WS.BREATH_HIDE_SECONDS else 0.0, delta / FADE_SECONDS)
	visible = modulate.a > 0.0
	if visible:
		queue_redraw()
	if veil != null:
		var low := WS.BREATH_SECONDS * WS.BREATH_LOW
		veil.modulate.a = WS.BREATH_VEIL_ALPHA * clampf(1.0 - breath.left / low, 0.0, 1.0)
		veil.visible = veil.modulate.a > 0.0


func _draw() -> void:
	if breath == null:
		return
	var left := breath.left / WS.BREATH_SECONDS * WS.BREATH_BUBBLES
	var r := WS.BREATH_BUBBLE_SIZE * 0.5
	for i in WS.BREATH_BUBBLES:
		var share := clampf(left - i, 0.0, 1.0)
		var c := Vector2(i * (WS.BREATH_BUBBLE_SIZE + WS.BREATH_BUBBLE_GAP) + r, r)
		if breath.is_low() and share > 0.0:
			c += Vector2(sin(_time * SHAKE_RATE + i * 1.7), cos(_time * SHAKE_RATE * 1.3 + i * 2.3)) * SHAKE
		_draw_bubble(c, lerpf(r * 0.4, r, share) if share > 0.0 else 0.0)


## Une bulle de rayon `r` ; 0 : partie. Un anneau clair, le cœur à peine voilé, un reflet.
func _draw_bubble(c: Vector2, r: float) -> void:
	if r <= 0.0:
		draw_circle(c, GONE_RADIUS + 1.4, UiStyle.OUTLINE, true, -1.0, true)
		draw_circle(c, GONE_RADIUS, UiStyle.CREAM, true, -1.0, true)
		return
	var ring := r - SHADOW_WIDTH * 0.5
	draw_circle(c, ring, Color(UiStyle.CREAM, HEART_ALPHA), true, -1.0, true)
	draw_arc(c, ring, 0.0, TAU, 24, UiStyle.OUTLINE, SHADOW_WIDTH, true)
	draw_arc(c, ring, 0.0, TAU, 24, UiStyle.CREAM, LINE_WIDTH, true)
	draw_circle(c - Vector2(0.33, 0.36) * r, r * 0.2, UiStyle.CREAM, true, -1.0, true)
