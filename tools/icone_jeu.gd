extends SceneTree
## Refait l'icône du jeu à partir de son image, prise dans le jeu (tools/icone_photo.gd) :
##   godot --headless --path . -s tools/icone_jeu.gd
## waystone.png : la fenêtre, Linux et le gestionnaire de projets ; waystone.ico :
## Windows ; waystone.icns : le Mac, où l'image tient dans la marge qu'y ont toutes les
## icônes. En petit, la maison est prise de plus près et plus contrastée : les détails
## s'y brouillent, sa forme et sa lumière restent. À lancer après avoir changé l'image,
## puis réimporter.

const DOSSIER := "res://client/icone/"
const IMAGE := "res://tools/paquet/icone.webp"
const COTE := 256
## Ce que les petites gardent de l'image (1024 de côté).
const DE_PRES := Rect2i(60, 110, 800, 800)
## Lumière, contraste, couleur : d'un rien en grand, davantage en petit.
const TON := Vector3(1.10, 1.08, 1.12)
const TON_PETIT := Vector3(1.20, 1.35, 1.25)
## Mac : l'image tient dans 824 points sur 1024.
const PART_MAC := 824.0 / 1024.0
## Le contour, aux coins adoucis comme sur Mac (1024 de côté).
const CONTOUR := '<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024"><path fill="#fff" d="M230 0H794C921 0 1024 103 1024 230V794C1024 921 921 1024 794 1024H230C103 1024 0 921 0 794V230C0 103 103 0 230 0Z"/></svg>'
## Les images d'un .icns : leur nom de quatre lettres, leur côté, et si elles se
## montrent en petit (« ic11 » : 16 points sur un écran Retina).
const IMAGES_MAC := [["icp4", 16, true], ["ic11", 32, true], ["icp5", 32, true], ["ic12", 64, true], ["ic07", 128, false],
	["ic13", 256, false], ["ic08", 256, false], ["ic14", 512, false], ["ic09", 512, false], ["ic10", 1024, false]]
## Celles d'un .ico.
const IMAGES_WINDOWS := [16, 32, 48, 64, 128, 256]
const PETIT := 48


func _initialize() -> void:
	_rendu(COTE, false).save_png(DOSSIER + "waystone.png")
	_ecrire("waystone.icns", _icns())
	_ecrire("waystone.ico", _ico())
	quit()


func _ecrire(nom: String, octets: PackedByteArray) -> void:
	var f := FileAccess.open(DOSSIER + nom, FileAccess.WRITE)
	f.store_buffer(octets)
	f.close()
	print("%s : %d Ko" % [nom, octets.size() / 1024])


func _icns() -> PackedByteArray:
	var corps := StreamPeerBuffer.new()
	corps.big_endian = true
	for i: Array in IMAGES_MAC:
		var png := _mac(i[1], i[2]).save_png_to_buffer()
		corps.put_data((i[0] as String).to_ascii_buffer())
		corps.put_32(png.size() + 8)
		corps.put_data(png)
	var tout := StreamPeerBuffer.new()
	tout.big_endian = true
	tout.put_data("icns".to_ascii_buffer())
	tout.put_32(corps.get_size() + 8)
	tout.put_data(corps.data_array)
	return tout.data_array


## L'en-tête, une ligne de 16 octets par image, puis les images.
func _ico() -> PackedByteArray:
	var tout := StreamPeerBuffer.new()
	var corps := PackedByteArray()
	tout.put_16(0)
	tout.put_16(1)
	tout.put_16(IMAGES_WINDOWS.size())
	for cote: int in IMAGES_WINDOWS:
		var png := _rendu(cote, cote <= PETIT).save_png_to_buffer()
		tout.put_u8(cote % 256) # 0 : 256
		tout.put_u8(cote % 256)
		tout.put_16(0)
		tout.put_16(1)
		tout.put_16(32)
		tout.put_32(png.size())
		tout.put_32(6 + 16 * IMAGES_WINDOWS.size() + corps.size())
		corps.append_array(png)
	tout.put_data(corps)
	return tout.data_array


## L'image à la taille `cote`, coins arrondis.
func _rendu(cote: int, petite: bool) -> Image:
	var img := Image.load_from_file(ProjectSettings.globalize_path(IMAGE))
	img.convert(Image.FORMAT_RGBA8)
	if petite:
		img = img.get_region(DE_PRES)
	img.resize(cote, cote, Image.INTERPOLATE_LANCZOS)
	var ton := TON_PETIT if petite else TON
	img.adjust_bcs(ton.x, ton.y, ton.z)
	var contour := Image.new()
	contour.load_svg_from_string(CONTOUR, cote / 1024.0)
	contour.convert(Image.FORMAT_RGBA8)
	contour.resize(cote, cote, Image.INTERPOLATE_LANCZOS)
	var octets := img.get_data()
	var bords := contour.get_data()
	for i in range(3, octets.size(), 4):
		octets[i] = bords[i]
	return Image.create_from_data(cote, cote, false, Image.FORMAT_RGBA8, octets)


func _mac(cote: int, petite: bool) -> Image:
	var dedans := roundi(cote * PART_MAC)
	dedans -= (cote - dedans) % 2 # la même marge des deux côtés
	var img := Image.create_empty(cote, cote, false, Image.FORMAT_RGBA8)
	img.blit_rect(_rendu(dedans, petite), Rect2i(0, 0, dedans, dedans), Vector2i.ONE * ((cote - dedans) / 2))
	return img
