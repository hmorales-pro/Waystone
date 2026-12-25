class_name ZipFast
extends RefCounted
## Une archive .zip ordinaire (le Finder et l'Explorateur l'ouvrent), écrite et relue
## d'un trait. ZIPReader cherche chaque fichier depuis le début de l'archive : 22 s pour
## 5 000 morceaux ; ici, on suit la table de la fin une seule fois.
##
## Le corps d'un .gz est celui d'un .zip : Godot compresse et vérifie (CRC) lui-même.
## Le commentaire de l'archive porte son sceau, l'empreinte de tout le reste : une
## archive abîmée se reconnaît avant d'être décompressée, sans erreur affichée. Une
## archive sans sceau (refaite à la main) n'est pas des nôtres.

const GZ_HEAD := 10
const GZ_TAIL := 8
const LOCAL := 0x04034b50
const LOCAL_SIZE := 30
const PACKED_AT := 18 # dans l'entrée d'un fichier : sa taille dans l'archive
const CENTRAL := 0x02014b50
const CENTRAL_SIZE := 46
const END := 0x06054b50
const END_SIZE := 22
## Fin « zip64 », pour plus de 65 534 fichiers : le vrai nombre est là.
const END64 := 0x06064b50
const END64_SIZE := 56
const FIND64 := 0x07064b50
const FIND64_SIZE := 20
const COUNT_MAX := 0xffff
const VERSION := 20
const VERSION64 := 45
const UTF8 := 0x0800
const DATE := 0x0021 # 1er janvier 1980 : la vraie date est dans la fiche
const STORED := 0
const DEFLATED := 8
const SEAL := "waystone sha256:"
const SEAL_SIZE := 80 # le mot et 64 signes


## L'archive de `files` (chemin -> octets), dans leur ordre. `plain` : fichiers laissés
## sans compression, lisibles sans tout défaire (first_file).
static func pack(files: Dictionary, plain: Array[String] = []) -> PackedByteArray:
	var out := StreamPeerBuffer.new()
	var table := StreamPeerBuffer.new()
	for name: String in files:
		var bytes: PackedByteArray = files[name]
		var path := name.to_utf8_buffer()
		var body := bytes
		var crc := 0
		var method := STORED
		if not bytes.is_empty():
			var gz := bytes.compress(FileAccess.COMPRESSION_GZIP)
			crc = gz.decode_u32(gz.size() - GZ_TAIL)
			if not plain.has(name):
				body = gz.slice(GZ_HEAD, gz.size() - GZ_TAIL)
				method = DEFLATED
		var at := out.get_position()
		out.put_u32(LOCAL)
		_common(out, method, crc, body.size(), bytes.size(), path.size())
		out.put_data(path)
		if not body.is_empty():
			out.put_data(body)
		table.put_u32(CENTRAL)
		table.put_u16(VERSION)
		_common(table, method, crc, body.size(), bytes.size(), path.size())
		for i in 3: # commentaire, disque, attributs internes
			table.put_u16(0)
		table.put_u32(0)
		table.put_u32(at)
		table.put_data(path)
	var start := out.get_position()
	var count := files.size()
	if count > 0:
		out.put_data(table.data_array)
	if count >= COUNT_MAX:
		var here := out.get_position()
		out.put_u32(END64)
		out.put_u64(END64_SIZE - 12)
		out.put_u16(VERSION64)
		out.put_u16(VERSION64)
		out.put_u32(0)
		out.put_u32(0)
		for n: int in [count, count, table.data_array.size(), start]:
			out.put_u64(n)
		out.put_u32(FIND64)
		out.put_u32(0)
		out.put_u64(here)
		out.put_u32(1)
	out.put_u32(END)
	for n: int in [0, 0, mini(count, COUNT_MAX), mini(count, COUNT_MAX)]:
		out.put_u16(n)
	out.put_u32(table.data_array.size())
	out.put_u32(start)
	out.put_u16(SEAL_SIZE)
	var z := out.data_array
	z.append_array((SEAL + SafeFile.print_of(z)).to_ascii_buffer())
	return z


## Ce que l'entrée d'un fichier et sa ligne dans la table ont en commun.
static func _common(b: StreamPeerBuffer, method: int, crc: int, packed: int, full: int, path: int) -> void:
	for n: int in [VERSION, UTF8, method, 0, DATE]:
		b.put_u16(n)
	for n: int in [crc, packed, full]:
		b.put_u32(n)
	b.put_u16(path)
	b.put_u16(0)


## Vrai si la fin `tail` (END_SIZE + SEAL_SIZE octets au moins) est celle d'une archive
## d'ici, écrite jusqu'au bout.
static func has_end(tail: PackedByteArray) -> bool:
	var end := tail.size() - SEAL_SIZE - END_SIZE
	return end >= 0 and tail.decode_u32(end) == END and tail.decode_u16(end + END_SIZE - 2) == SEAL_SIZE \
		and tail.slice(end + END_SIZE, end + END_SIZE + SEAL.length()).get_string_from_ascii() == SEAL


## Tous les fichiers de l'archive (chemin -> octets), ou null si elle est abîmée.
static func unpack(z: PackedByteArray) -> Variant:
	if not has_end(z):
		return null
	var end := z.size() - SEAL_SIZE - END_SIZE
	if z.slice(z.size() - SEAL_SIZE).get_string_from_ascii() != SEAL + SafeFile.print_of(z.slice(0, z.size() - SEAL_SIZE)):
		return null
	var count := z.decode_u16(end + 10)
	var at := z.decode_u32(end + 16)
	if count == COUNT_MAX:
		count = z.decode_u64(end - FIND64_SIZE - END64_SIZE + 32)
	var out := {}
	for i in count:
		if at + CENTRAL_SIZE > end or z.decode_u32(at) != CENTRAL:
			return null
		var method := z.decode_u16(at + 10)
		var packed := z.decode_u32(at + 20)
		var full := z.decode_u32(at + 24)
		var path := z.decode_u16(at + 28)
		var head := z.decode_u32(at + 42)
		var from := head + LOCAL_SIZE + z.decode_u16(head + 26) + z.decode_u16(head + 28)
		var body := z.slice(from, from + packed)
		if method == DEFLATED:
			var gz := PackedByteArray([0x1f, 0x8b, DEFLATED, 0, 0, 0, 0, 0, 0, 0xff])
			gz.append_array(body)
			gz.append_array(z.slice(at + 16, at + 20)) # CRC
			gz.append_array(z.slice(at + 24, at + 28)) # taille
			body = gz.decompress(full, FileAccess.COMPRESSION_GZIP)
		if body.size() != full:
			return null
		out[z.slice(at + CENTRAL_SIZE, at + CENTRAL_SIZE + path).get_string_from_utf8()] = body
		at += CENTRAL_SIZE + path + z.decode_u16(at + 30) + z.decode_u16(at + 32)
	return out


## Le premier fichier d'une archive, s'il s'appelle `name` et n'est pas compressé : `head`
## est le début de l'archive. Vide sinon.
static func first_file(head: PackedByteArray, name: String) -> PackedByteArray:
	var path := name.to_utf8_buffer()
	var from := LOCAL_SIZE + path.size()
	if head.size() < from or head.decode_u32(0) != LOCAL or head.decode_u16(8) != STORED or head.decode_u16(26) != path.size() \
			or head.decode_u16(28) != 0 or head.slice(LOCAL_SIZE, from) != path:
		return PackedByteArray()
	var size := head.decode_u32(PACKED_AT)
	return head.slice(from, from + size) if head.size() >= from + size else PackedByteArray()
