extends SceneTree
## Ajoute à chaque paquet fabriqué ce qui se lit à côté du jeu : Lis-moi.txt (jouer,
## la première ouverture, où sont les mondes) et Licences.txt (Godot, Voxel Tools,
## polices). Appelé par tools/fabriquer.sh, seul :
##   godot --headless --path . -s tools/empaqueter.gd -- --dossier=DOSSIER "--version=0.11.1 (abc1234)"
## DOSSIER : un sous-dossier par système (mac, windows, linux), et dedans
## Waystone.zip, tel que Godot l'a exporté.

const ARCHIVE := "Waystone.zip"
const PROGRAMME_MAC := "Waystone.app/Contents/MacOS/Waystone"
## Deux programmes en un, Intel et Apple (mach-o/fat.h ; nombres écrits du plus fort au plus faible).
const DEUX_EN_UN := 0xcafebabe
const TEXTES := "res://tools/paquet/lis_moi_%s.txt"
const LICENCES := {"Voxel Tools": "res://addons/zylann.voxel/LICENSE.md", "Dans Voxel Tools": "res://tools/paquet/licences_voxel.txt",
	"Police Alegreya Sans": "res://client/polices/LICENCE_alegreya_sans.txt", "Police Bellota": "res://client/polices/LICENCE_bellota.txt",
	"Police des signes": "res://client/polices/LICENCE_signes.txt", "Dans Godot Engine, en plus": "res://tools/paquet/licences_godot.txt"}


func _initialize() -> void:
	var dossier := ""
	var version := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--dossier="):
			dossier = a.trim_prefix("--dossier=")
		elif a.begins_with("--version="):
			version = a.trim_prefix("--version=")
	var licences := _licences()
	for systeme in DirAccess.get_directories_at(dossier):
		var archive := dossier.path_join(systeme).path_join(ARCHIVE)
		var texte := FileAccess.get_file_as_string(TEXTES % systeme)
		if systeme == "mac":
			var lu := ZIPReader.new()
			if lu.open(archive) != OK or not mac_entier(lu.read_file(PROGRAMME_MAC)):
				printerr("Le programme du Mac est coupé : le disque était sans doute plein pendant la fabrication. Fais de la place, puis relance.")
				quit(1)
				return
			lu.close()
		var zip := ZIPPacker.new()
		if texte.is_empty() or licences.is_empty() or not FileAccess.file_exists(archive) \
				or zip.open(archive, ZIPPacker.APPEND_ADDINZIP) != OK:
			printerr("Rien à ajouter à ", archive)
			quit(1)
			return
		for f: Array in [["Lis-moi.txt", texte.replace("{version}", version)], ["Licences.txt", licences]]:
			zip.start_file(f[0], 0x1a4, int(Time.get_unix_time_from_system()))
			zip.write_file(octets(f[1], systeme))
			zip.close_file()
		if zip.close() != OK:
			printerr("L'archive ne se ferme pas : ", archive)
			quit(1)
			return
		print("Lis-moi.txt et Licences.txt : ", systeme)
	quit()


## `programme` porte-t-il ses deux moitiés, pour les Mac Intel et Apple, chacune entière ? Disque
## plein, Godot le coupe sans rien dire.
static func mac_entier(programme: PackedByteArray) -> bool:
	var lis := func(at: int) -> int: return programme[at] << 24 | programme[at + 1] << 16 | programme[at + 2] << 8 | programme[at + 3]
	if programme.size() < 48 or lis.call(0) != DEUX_EN_UN or lis.call(4) != 2:
		return false
	for k in 2: # où commence chaque moitié, et sa taille
		if lis.call(8 + 20 * k + 12) == 0 or lis.call(8 + 20 * k + 8) + lis.call(8 + 20 * k + 12) > programme.size():
			return false
	return true


## Marqué comme de l'UTF-8 : sans quoi TextEdit, sur Mac, et de vieux Blocs-notes y
## lisent « Ã© ». Fins de ligne à lui pour Windows. Linux n'attend rien de tout cela.
static func octets(texte: String, systeme: String) -> PackedByteArray:
	if systeme == "windows":
		texte = texte.replace("\r\n", "\n").replace("\n", "\r\n")
	return (PackedByteArray() if systeme == "linux" else PackedByteArray([0xef, 0xbb, 0xbf])) + texte.to_utf8_buffer()


## Les notices que chaque licence demande de joindre ; vide s'il en manque une.
func _licences() -> String:
	var out := PackedStringArray(["Waystone est fait avec ces programmes et ces polices, libres. Merci à celles et ceux qui les font. Voici leurs licences, en entier.",
		_titre("Godot Engine (https://godotengine.org)"), Engine.get_license_text()])
	for nom: String in LICENCES:
		var texte := FileAccess.get_file_as_string(LICENCES[nom])
		if texte.is_empty():
			printerr("Licence illisible : ", LICENCES[nom])
			return ""
		out.append_array([_titre(nom), texte])
	out.append(_titre("Dans Godot Engine"))
	for c: Dictionary in Engine.get_copyright_info():
		out.append(c["name"])
		for part: Dictionary in c["parts"]:
			out.append("    © %s — %s" % [", ".join(part["copyright"] as Array), part["license"]])
	var info := Engine.get_license_info()
	for nom: String in info: # Godot rend les siennes avec un « © » mal lu
		out.append_array([_titre(nom), (info[nom] as String).replace("Â©", "©")])
	return "\n".join(out) + "\n"


func _titre(nom: String) -> String:
	return "\n%s\n%s\n" % [nom, "=".repeat(nom.length())]
