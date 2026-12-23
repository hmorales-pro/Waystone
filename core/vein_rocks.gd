class_name VeinRocks
extends RefCounted
## Les rochers des filons tels que serveur et clients se les partagent. Le
## serveur les calcule une fois à l'ouverture (world/vein_sites.gd), les garde
## dans Waystones.veins et les envoie avec le monde
## (world_info["waystones"]["veins"]) ; le client ne les calcule jamais, il les
## montre (client/veins/vein_field.gd). Logique pure : fonctions statiques.
##
## Un rocher n'est pas un bloc : rien dans ChunkEdits ni dans block_at. Il se
## montre tant que son sol est d'origine et hors d'une base ; le serveur et le
## client en jugent par la même fonction (shows), chacun avec sa copie du monde.

## Nombres par rocher sur le réseau (x, y, z, cap, rang) et par rocher noté
## d'une pierre (x, z, cap, aspect).
const PACKED_SIZE := 5
const SEEN_SIZE := 4
## Les colonnes sur lesquelles pose un rocher : la sienne et les quatre qui la
## touchent.
const FEET: Array[Vector3i] = [Vector3i.ZERO, Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]


## Liste envoyée : cinq entiers par rocher.
static func pack(list: Array) -> PackedInt32Array:
	var out := PackedInt32Array()
	for r: Dictionary in list:
		var p: Vector3i = r["pos"]
		out.append_array([p.x, p.y, p.z, r["heading"], r["rank"]])
	return out


## Liste reçue : [{"pos", "heading", "rank"}], vide si elle est mal formée.
static func unpack(v: Variant) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not v is PackedInt32Array or v.size() % PACKED_SIZE != 0:
		return out
	for i in range(0, v.size(), PACKED_SIZE):
		out.append({"pos": Vector3i(v[i], v[i + 1], v[i + 2]), "heading": posmod(v[i + 3], WS.VEIN_CAPS),
			"rank": maxi(v[i + 4], 0)})
	return out


## Milieu d'un rocher (distances de lecture).
static func middle(pos: Vector3i) -> Vector3:
	return Vector3(pos.x + 0.5, pos.y + WS.VEIN_ROCK_HEIGHT * 0.5, pos.z + 0.5)


## Vrai si le rocher de sol `pos` se montre : aucun des cinq blocs qui le
## portent n'a changé, aucun bloc n'est posé à sa place, et il n'est dans la
## zone d'aucune base (`totems`). Remettre le sol d'origine le fait revenir
## (l'entrée de ChunkEdits s'efface).
static func shows(edits: ChunkEdits, totems: Array[Vector3i], pos: Vector3i) -> bool:
	for totem in totems:
		if BaseZone.contains(totem, pos.x, pos.z):
			return false
	for d in FEET:
		if edits.get_raw_block(pos + d + Vector3i.DOWN) >= 0 or edits.get_raw_block(pos + d) >= 0:
			return false
	return true


## Vrai si un changement du bloc `cell` peut montrer ou cacher le rocher `pos`.
static func depends_on(pos: Vector3i, cell: Vector3i) -> bool:
	var d := cell - pos
	return (d.y == 0 or d.y == -1) and absi(d.x) + absi(d.z) <= 1


## Graine d'un rocher, tirée de sa place : tourne et retourne son dessin sans
## changer son sens (VeinMarks.strands(…, mirror)).
static func seed_of(pos: Vector3i) -> int:
	return WorldFeatures.hash2(WS.VEIN_SALT, pos.x, pos.z)


static func is_mirrored(pos: Vector3i) -> bool:
	return seed_of(pos) & 2 != 0
