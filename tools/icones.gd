extends SceneTree
## Planche des matières de bloc (MatterMesh, BlockIcons), sans écran :
##   godot --headless --path . -s tools/icones.gd -- --out=DOSSIER [--taille=48]
## planche.png : chaque icône à taille réelle sur le papier et la nuit de
## l'interface, en gris, en silhouette ; grand.png : les mêmes en entier. Le
## journal donne les triangles, le temps de calcul et les paires les plus
## proches sans la couleur (BlockIcons.likeness) : à lancer si on touche à une
## forme.

const COLONNES := 12
const MARGE := 8
const FONDS := [Color("f7eedc"), Color("2a1d16"), Color("8fa7a0")]

var out := "/tmp"
var taille := 48


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
		elif a.begins_with("--taille="):
			taille = a.trim_prefix("--taille=").to_int()
	DirAccess.make_dir_recursive_absolute(out)
	var ids: Array[int] = []
	for id: int in Blocks.PLACEABLE + Blocks.UNLIMITED:
		ids.append(id)
	var utiles := ids.size()
	for id in Blocks.COUNT:
		if id != Blocks.AIR and not ids.has(id):
			ids.append(id)
	var debut := Time.get_ticks_usec()
	var images: Array[Image] = []
	for id in ids:
		var t := Time.get_ticks_usec()
		images.append(BlockIcons.build_image(id))
		print("%2d %-24s %-8s %4d triangles %6.1f ms" % [id, Blocks.get_display_name(id), Blocks.form_of(id),
			MatterMesh.sculpt(id).triangle_count(), (Time.get_ticks_usec() - t) / 1000.0])
	print("en tout %.0f ms ; " % ((Time.get_ticks_usec() - debut) / 1000.0))
	debut = Time.get_ticks_usec()
	BlockIcons.build_images(ids.slice(0, utiles))
	print("en parallèle, celles de l'interface : %.0f ms" % ((Time.get_ticks_usec() - debut) / 1000.0))
	_planche(images, taille, true).save_png(out + "/planche.png")
	_planche(images, WS.ICON_PX, false).save_png(out + "/grand.png")
	var paires: Array = []
	for i in utiles:
		for j in i:
			paires.append([BlockIcons.likeness(images[i], images[j]), "%s / %s" % [Blocks.get_display_name(ids[j]), Blocks.get_display_name(ids[i])]])
	paires.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for p: Array in paires.slice(0, 12):
		print("ressemblance %.2f  %s" % p)
	quit()


func _planche(images: Array[Image], cote: int, tout: bool) -> Image:
	var pas := cote + MARGE
	var rangs := ceili(images.size() / float(COLONNES))
	var bandes: Array = [[FONDS[0], ""], [FONDS[1], ""], [FONDS[2], ""], [FONDS[0], "gris"], [FONDS[0], "silhouette"]] if tout else [[FONDS[0], ""]]
	var img := Image.create(COLONNES * pas + MARGE, rangs * pas * bandes.size(), false, Image.FORMAT_RGBA8)
	for b in bandes.size():
		img.fill_rect(Rect2i(0, b * rangs * pas, img.get_width(), rangs * pas), bandes[b][0])
		for i in images.size():
			var petit := images[i].duplicate() as Image
			petit.clear_mipmaps()
			petit.resize(cote, cote, Image.INTERPOLATE_BILINEAR if cote * 2 == petit.get_width() else Image.INTERPOLATE_LANCZOS)
			if bandes[b][1] != "":
				for y in cote:
					for x in cote:
						var c := petit.get_pixel(x, y)
						var g := c.get_luminance() if bandes[b][1] == "gris" else 0.15
						petit.set_pixel(x, y, Color(g, g, g, c.a))
			img.blend_rect(petit, Rect2i(0, 0, cote, cote), Vector2i(MARGE + (i % COLONNES) * pas, (b * rangs + i / COLONNES) * pas + MARGE / 2))
	return img
