extends SceneTree
## Ce que chaque réglage ajoute à une image, sur la scène de l'essai (ImageScene) :
##   godot --path . --resolution 1280x720 -s tools/cout_image.gd -- --out=DOSSIER
##     [--sur=tout,ombres,herbe]   seulement ces variantes (voir VARIANTES)
## La référence est « moyenne » ; chaque variante y prend une seule famille de
## réglages de « basse ». Imprime les triangles et les appels de dessin (vus, et
## pour les ombres), le temps d'une image ici, et l'écart à la référence : écart
## moyen (sur 255) et part des points qui changent de plus de 8. L'herbe bouge et
## le feu danse : « moyenne_bis », la même image prise plus tard, dit l'écart qui
## ne vient d'aucun réglage.

const LOW := WS.QUALITY_LOW
## nom -> [clés prises à « basse », le reste : réglages de la fenêtre, ou valeurs].
const VARIANTES := {
	"moyenne": [[], {}],
	"moyenne_bis": [[], {}],
	"lissage": [[], {"msaa": Viewport.MSAA_DISABLED}],
	"ombres": [["portee_ombres", "ombres"], {}],
	"ombres_avant": [[], {"valeurs": {"portee_ombres": 136.0, "ombres": 104.0}}], # « moyenne » avant l'essai de l'image
	"atlas": [["shadow_atlas"], {}],
	"flou_ombres": [["soft_shadow_quality"], {}],
	"lueur": [["glow", "halo"], {}],
	"lueur_lisse": [[], {"valeurs": {"glow_smooth": true}}],
	"herbe": [["herbe", "portee"], {}],
	"fleurs": [["fleurs", "fleurs_loin", "grandes"], {}],
	"arbres": [["arbres", "touches"], {}],
	"finesse": [["finesse"], {}],
	"detail": [["detail"], {}],
	"decor": [["mousse", "nuit", "halte", "props_radius", "props_density"], {}],
	"allegee": [[], {"light": true}],
	"basse": [[], {"quality": LOW}],
	"definition_77": [[], {"scale": 0.77}],
	"definition_67": [[], {"scale": 0.67}],
	"definition_50": [[], {"scale": 0.5}],
}
const PATIENCE := 150.0
const IMAGES := 6

var out := "/tmp"
var wanted := PackedStringArray()
var _reference: Image


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
		elif a.begins_with("--sur="):
			wanted = a.trim_prefix("--sur=").split(",", false)
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(out)
	print("fenêtre %s ; carte %s" % [root.size, RenderingServer.get_video_adapter_name()])
	print("variante | triangles vus (k) | ombres (k) | appels vus | ombres | ms/image | ms processeur | écart moyen | points changés %")
	for nom: String in VARIANTES:
		if nom == "moyenne" or wanted.is_empty() or wanted.has(nom):
			await _mesurer(nom, VARIANTES[nom][0], VARIANTES[nom][1])
	quit()


func _mesurer(nom: String, cles: Array, fenetre: Dictionary) -> void:
	VisualSettings.imposed = (fenetre.get("valeurs", {}) as Dictionary).duplicate()
	for cle: String in cles:
		VisualSettings.imposed[cle] = (WS.QUALITY_PRESETS if WS.QUALITY_PRESETS[LOW].has(cle) else WS.PEINT_PRESETS)[LOW][cle]
	VisualSettings.configure(true, fenetre.get("quality", WS.QUALITY_MEDIUM))
	VisualSettings.remake(fenetre.get("light", false))
	root.msaa_3d = fenetre.get("msaa", Viewport.MSAA_2X)
	var scale: float = fenetre.get("scale", 1.0)
	root.scaling_3d_mode = ImageSettings.upscaler() if scale < 1.0 else Viewport.SCALING_3D_MODE_BILINEAR
	root.scaling_3d_scale = scale
	var scene := ImageScene.new()
	root.add_child(scene)
	var began := Time.get_ticks_msec()
	while not scene.is_whole() and Time.get_ticks_msec() - began < PATIENCE * 1000.0:
		await process_frame
	var whole := scene.is_whole()
	scene.settle()
	for i in 4:
		await process_frame
	var clock := ImageClock.new()
	root.add_child(clock)
	var frames := PackedFloat32Array()
	var cpus := PackedFloat32Array()
	for i in IMAGES + 1:
		await process_frame
		if i > 0:
			frames.append(clock.frame_ms)
			cpus.append(clock.cpu_ms())
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.save_png(out.path_join(nom + ".png"))
	var ecart := Vector2.ZERO
	if _reference == null:
		_reference = image
	else:
		ecart = difference(_reference, image)
	var info := func(type: int, what: int) -> int:
		return RenderingServer.viewport_get_render_info(root.get_viewport_rid(), type, what)
	print("%s | %d | %d | %d | %d | %.0f | %.1f | %.2f | %.1f%s" % [nom,
		info.call(RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME) / 1000,
		info.call(RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME) / 1000,
		info.call(RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
		info.call(RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
		ImageClock.median(frames), ImageClock.median(cpus), ecart.x, ecart.y, "" if whole else " (scène incomplète)"])
	clock.queue_free()
	scene.clear()
	for i in 2:
		await process_frame


## (écart moyen sur 255, part en % des points dont une couleur change de plus de 8).
static func difference(a: Image, b: Image) -> Vector2:
	a = a.duplicate()
	b = b.duplicate()
	a.convert(Image.FORMAT_RGB8)
	b.convert(Image.FORMAT_RGB8)
	var x := a.get_data()
	var y := b.get_data()
	var sum := 0
	var changed := 0
	var count := mini(x.size(), y.size()) / 3
	for i in range(0, count, 3): # un point sur trois suffit
		var most := maxi(absi(x[i * 3] - y[i * 3]), maxi(absi(x[i * 3 + 1] - y[i * 3 + 1]), absi(x[i * 3 + 2] - y[i * 3 + 2])))
		sum += most
		changed += int(most > 8)
	var seen := ceili(count / 3.0)
	return Vector2(float(sum) / seen, 100.0 * changed / seen)
