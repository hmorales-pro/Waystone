class_name ImageClock
extends Node
## Où passe le temps d'une image, relevé à chaque image de la fenêtre :
## - frame_ms : d'une image à la suivante, attentes comprises ;
## - gpu_ms : la carte graphique ; 0 quand le pilote ne sait pas le dire (cela
##   arrive, aussi sur Mac) : qui lit doit s'en passer ;
## - script_ms, physics_ms : ce que le jeu calcule lui-même ;
## - render_ms : ce que le processeur prépare pour la carte graphique.
## Le total du processeur (cpu_ms) ne compte aucune attente de l'écran.

var frame_ms := 0.0
var gpu_ms := 0.0
var script_ms := 0.0
var physics_ms := 0.0
var render_ms := 0.0
var _start := 0
var _physics_start := 0
var _physics_sum := 0.0
var _viewport := RID()
## Horloges en marche : la mesure s'arrête avec la dernière, sinon le temps de la
## carte graphique resterait figé pour les autres.
static var _running := 0


## Au tout début ou à la toute fin des calculs de chaque image.
class Probe:
	extends Node
	var clock: ImageClock
	var opens := false

	func _process(_delta: float) -> void:
		if opens:
			clock._open()
		else:
			clock.script_ms = (Time.get_ticks_usec() - clock._start) / 1000.0

	func _physics_process(_delta: float) -> void:
		if opens:
			clock._physics_start = Time.get_ticks_usec()
		else:
			clock._physics_sum += (Time.get_ticks_usec() - clock._physics_start) / 1000.0


func _ready() -> void:
	name = "ImageClock"
	_viewport = get_viewport().get_viewport_rid()
	_running += 1
	RenderingServer.viewport_set_measure_render_time(_viewport, true)
	for opens: bool in [true, false]:
		var p := Probe.new()
		p.clock = self
		p.opens = opens
		p.process_priority = -WS.IMAGE_CLOCK_PRIORITY if opens else WS.IMAGE_CLOCK_PRIORITY
		p.process_physics_priority = p.process_priority
		add_child(p)


func _exit_tree() -> void:
	_running -= 1
	if _running == 0:
		RenderingServer.viewport_set_measure_render_time(_viewport, false)


func _open() -> void:
	var now := Time.get_ticks_usec()
	frame_ms = (now - _start) / 1000.0 if _start > 0 else 0.0
	_start = now
	physics_ms = _physics_sum
	_physics_sum = 0.0
	gpu_ms = RenderingServer.viewport_get_measured_render_time_gpu(_viewport)
	render_ms = RenderingServer.viewport_get_measured_render_time_cpu(_viewport) + RenderingServer.get_frame_setup_time_cpu()


## Temps du processeur pour une image.
func cpu_ms() -> float:
	return script_ms + physics_ms + render_ms


## Milieu d'une suite de mesures : une image perdue n'y change rien.
static func median(values: PackedFloat32Array) -> float:
	if values.is_empty():
		return 0.0
	var sorted := values.duplicate()
	sorted.sort()
	return sorted[sorted.size() / 2]
