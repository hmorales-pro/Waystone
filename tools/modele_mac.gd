extends SceneTree
## Le modèle d'export du Mac, avec un identifiant (UUID) neuf dans ses deux programmes.
## Celui de Godot porte le même pour tous les jeux faits avec lui, et macOS s'en sert pour
## retenir à qui il a permis le réseau local : un autre de ces jeux, ou la version d'avant,
## et la permission manque sans être demandée (Apple, note technique TN3179).
## Appelé par tools/fabriquer.sh, avant l'export, qui signe ensuite :
##   godot --headless --path . -s tools/modele_mac.gd -- --modele=/chemin/macos.zip

## Où il se range ; export_presets.cfg le prend là.
const MADE := "res://.godot/modele_mac.zip"
const PROGRAM := "Contents/MacOS/godot_macos_release."
const DEBUG := "Contents/MacOS/godot_macos_debug."
# Un programme Mac de 64 bits, et sa commande qui porte l'identifiant (mach-o/loader.h).
const MAGIC := 0xfeedfacf
const HEADER := 32
const LC_UUID := 0x1b


func _initialize() -> void:
	var from := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--modele="):
			from = a.trim_prefix("--modele=")
	quit(0 if _make(from) else 1)


func _make(from: String) -> bool:
	var model := ZIPReader.new()
	var out := ZIPPacker.new()
	if model.open(from) != OK or out.open(MADE) != OK:
		printerr("Le modèle du Mac ne s'ouvre pas : ", from)
		return false
	out.compression_level = ZIPPacker.COMPRESSION_NONE
	var programs := 0
	for file in model.get_files():
		if file.contains(DEBUG):
			continue
		var bytes := model.read_file(file)
		if file.contains(PROGRAM):
			bytes = with_own_id(bytes)
			programs += 1
			if bytes.is_empty():
				printerr("Pas d'identifiant à changer dans ", file)
				return false
		out.start_file(file)
		out.write_file(bytes)
		out.close_file()
	if out.close() != OK or programs != 2:
		printerr("Le modèle du Mac ne s'écrit pas (%d programmes)." % programs)
		return false
	print("Modèle du Mac : un identifiant neuf dans %d programmes" % programs)
	return true


## `program` avec un identifiant tiré au hasard ; vide si ce n'en est pas un, ou s'il n'en
## a pas.
static func with_own_id(program: PackedByteArray) -> PackedByteArray:
	if program.size() < HEADER or program.decode_u32(0) != MAGIC:
		return PackedByteArray()
	var at := HEADER
	for i in program.decode_u32(16):
		if at + 24 > program.size():
			break
		if program.decode_u32(at) == LC_UUID:
			var id := Crypto.new().generate_random_bytes(16)
			id[6] = id[6] & 0x0f | 0x40 # la forme d'un UUID tiré au hasard
			id[8] = id[8] & 0x3f | 0x80
			var out := program.duplicate()
			for k in 16:
				out[at + 8 + k] = id[k]
			return out
		at += program.decode_u32(at + 4)
	return PackedByteArray()
