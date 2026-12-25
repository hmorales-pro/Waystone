extends SceneTree
## Refait l'icône du jeu à partir de son dessin (tools/paquet/waystone.svg) :
##   godot --headless --path . -s tools/icone_jeu.gd
## waystone.png : celle de la fenêtre, de Windows et de Linux, à bord plein ;
## waystone.icns : celle du Mac, le même dessin dans la marge qu'y ont toutes les
## icônes. À lancer après avoir touché au dessin, puis réimporter.

const DOSSIER := "res://client/icone/"
const DESSIN := "res://tools/paquet/waystone.svg"
const COTE := 512
## Mac : le dessin tient dans 824 points sur 1024.
const PART_MAC := 824.0 / 1024.0
## Les images d'un .icns : leur nom de quatre lettres, leur côté.
const IMAGES_MAC := [["icp4", 16], ["ic11", 32], ["icp5", 32], ["ic12", 64], ["ic07", 128], ["ic13", 256], ["ic08", 256],
	["ic14", 512], ["ic09", 512], ["ic10", 1024]]


func _initialize() -> void:
	var svg := FileAccess.get_file_as_string(DESSIN)
	var plein := _rendu(svg, COTE)
	var err := plein.save_png(DOSSIER + "waystone.png")
	var corps := StreamPeerBuffer.new()
	corps.big_endian = true
	for i: Array in IMAGES_MAC:
		var png := _mac(svg, i[1]).save_png_to_buffer()
		corps.put_data((i[0] as String).to_ascii_buffer())
		corps.put_32(png.size() + 8)
		corps.put_data(png)
	var f := FileAccess.open(DOSSIER + "waystone.icns", FileAccess.WRITE)
	if f == null or err != OK:
		printerr("L'icône ne s'écrit pas.")
		quit(1)
		return
	f.big_endian = true
	f.store_buffer("icns".to_ascii_buffer())
	f.store_32(corps.get_size() + 8)
	f.store_buffer(corps.data_array)
	f.close()
	print("waystone.png (%d × %d) et waystone.icns (%d images, %d Ko)" % [COTE, COTE, IMAGES_MAC.size(), (corps.get_size() + 8) / 1024])
	quit()


## Le dessin (1024 de côté) à la taille `cote`.
func _rendu(svg: String, cote: int) -> Image:
	var img := Image.new()
	img.load_svg_from_string(svg, cote / 1024.0)
	img.convert(Image.FORMAT_RGBA8)
	if img.get_width() != cote:
		img.resize(cote, cote, Image.INTERPOLATE_LANCZOS)
	return img


func _mac(svg: String, cote: int) -> Image:
	var dedans := roundi(cote * PART_MAC)
	dedans -= (cote - dedans) % 2 # la même marge des deux côtés
	var img := Image.create_empty(cote, cote, false, Image.FORMAT_RGBA8)
	img.blit_rect(_rendu(svg, dedans), Rect2i(0, 0, dedans, dedans), Vector2i.ONE * ((cote - dedans) / 2))
	return img
