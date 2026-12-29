class_name VeinRocks
extends RefCounted
## Les rochers des filons tels que serveur et clients se les partagent. Le
## serveur les calcule une fois à l'ouverture (world/vein_sites.gd), les garde
## dans Waystones.veins et les envoie avec le monde
## (world_info["waystones"]["veins"]) ; le client ne les calcule jamais, il les
## montre (client/veins/vein_field.gd). Logique pure : fonctions statiques.
##
## Un rocher n'est pas un bloc : rien dans ChunkEdits ni dans block_at. Il se
## montre tant que son sol est d'origine, que rien n'est posé dans sa roche et
## qu'aucune base ne l'entoure ; le serveur et le client en jugent par la même
## fonction (shows), chacun avec sa copie du monde.

## Nombres par rocher sur le réseau (x, y, z, cap, rang) et par rocher noté
## d'une pierre (x, z, cap, aspect).
const PACKED_SIZE := 5
const SEEN_SIZE := 4
## Les colonnes sur lesquelles pose un rocher : la sienne et les quatre qui la
## touchent.
const FEET: Array[Vector3i] = [Vector3i.ZERO, Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]
## Place que prend sa roche au sol, selon son aspect (VeinSites.Form) :
## demi-longueur dans le sens de la veine, demi-largeur (blocs). Celle qui arrête
## le joueur (VeinMesh.AXES : testé).
const BODY: Array[Vector2] = [Vector2(1.85, 1.15), Vector2(1.65, 1.05), Vector2(1.45, 0.98)]
## Colonnes regardées autour de la sienne, et part d'un bloc que la roche doit
## mordre pour qu'il compte (en deçà, il l'effleure).
const BODY_REACH := 2
const BITE := 0.25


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


## Vrai si le rocher `r` ({"pos", "heading", "rank"}) se montre : aucun des cinq
## blocs qui le portent n'a changé, aucun bloc n'est posé dans sa roche (le bloc
## juste au-dessus de son milieu compris : elle y entre), et il n'est dans la
## zone d'aucune base (`totems`). Remettre les lieux comme avant le fait revenir
## (l'entrée de ChunkEdits s'efface).
static func shows(edits: ChunkEdits, totems: Array[Vector3i], r: Dictionary) -> bool:
	var pos: Vector3i = r["pos"]
	for totem in totems:
		if BaseZone.contains(totem, pos.x, pos.z):
			return false
	for d in FEET:
		if edits.get_raw_block(pos + d + Vector3i.DOWN) >= 0 or edits.get_raw_block(pos + d) >= 0:
			return false
	for d in body_cells(r["rank"], r["heading"]):
		if edits.get_raw_block(pos + d) > Blocks.AIR: # creusé : la roche a la même place
			return false
	return true


## Vrai si un changement du bloc `cell` peut montrer ou cacher le rocher `r`.
static func depends_on(r: Dictionary, cell: Vector3i) -> bool:
	var d: Vector3i = cell - r["pos"]
	if d.y < -1 or d.y > 1 or absi(d.x) > BODY_REACH or absi(d.z) > BODY_REACH:
		return false
	return (d.y < 1 and absi(d.x) + absi(d.z) <= 1) or body_cells(r["rank"], r["heading"]).has(d)


## Les colonnes où un changement peut montrer ou cacher l'un des rochers de `veins` (Waystones.veins) :
## colonne -> vrai. Hors d'elles, `depends_on` est faux pour tous.
static func columns_of(veins: Dictionary) -> Dictionary:
	var out := {}
	for key: String in veins:
		for r: Dictionary in veins[key]:
			var pos: Vector3i = r["pos"]
			for z in range(-BODY_REACH, BODY_REACH + 1):
				for x in range(-BODY_REACH, BODY_REACH + 1):
					out[Vector2i(pos.x + x, pos.z + z)] = true
	return out


## Vrai si un bloc posé en `cell` cacherait le rocher `r` (shows).
static func fills(r: Dictionary, cell: Vector3i) -> bool:
	var d: Vector3i = cell - r["pos"]
	return FEET.has(d) or FEET.has(d + Vector3i.UP) or body_cells(r["rank"], r["heading"]).has(d)


static var _body_cells := {} # aspect et cap -> Array[Vector3i] (fil principal seulement)


## Blocs où entre la roche d'un rocher de rang `rank` et de cap `heading`,
## comptés depuis son sol : ceux que couvre son ovale, et celui d'au-dessus de
## son milieu.
static func body_cells(rank: int, heading: int) -> Array[Vector3i]:
	var form := VeinSites.form(rank)
	var known := Vector2i(form, heading)
	if not _body_cells.has(known):
		var out: Array[Vector3i] = [Vector3i.UP]
		for z in range(-BODY_REACH, BODY_REACH + 1):
			for x in range(-BODY_REACH, BODY_REACH + 1):
				if _covers(form, heading, x, z):
					out.append(Vector3i(x, 0, z))
		out.make_read_only()
		_body_cells[known] = out
	return _body_cells[known]


## Vrai si l'ovale de la roche mord la colonne (x, z), comptée depuis la sienne.
static func _covers(form: int, heading: int, x: int, z: int) -> bool:
	var along := Vector2.from_angle(VeinSites.heading_angle(heading))
	for i in 9:
		var at := Vector2(x, z) + Vector2(i % 3 - 1, i / 3 - 1) * (0.5 - BITE)
		var u := Vector2(at.dot(along), at.dot(along.orthogonal())) / BODY[form]
		if u.length_squared() < 1.0:
			return true
	return false


## Blocs entre le point `at` (x, z) et le bord de la roche du rocher `r`, en
## allant droit vers son milieu ; 0 dedans.
static func gap(r: Dictionary, at: Vector2) -> float:
	var pos: Vector3i = r["pos"]
	var p := at - Vector2(pos.x + 0.5, pos.z + 0.5)
	var along := Vector2.from_angle(VeinSites.heading_angle(r["heading"]))
	var part := (Vector2(p.dot(along), p.dot(along.orthogonal())) / BODY[VeinSites.form(r["rank"])]).length()
	return p.length() * (1.0 - 1.0 / part) if part > 1.0 else 0.0


## Graine d'un rocher, tirée de sa place : tourne et retourne son dessin sans
## changer son sens (VeinMarks.strands(…, mirror)).
static func seed_of(pos: Vector3i) -> int:
	return WorldFeatures.hash2(WS.VEIN_SALT, pos.x, pos.z)


static func is_mirrored(pos: Vector3i) -> bool:
	return seed_of(pos) & 2 != 0
