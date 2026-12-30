class_name HerdSites
extends RefCounted
## Troupeaux de bêtes (jalon 10) : la seed propose. Logique pure : fonctions
## statiques, ni nœud, ni RNG, ni cache partagé ; seulement WorldShape,
## WorldFeatures.hash2, Journal.region_of, la place de la Pierre-Mère
## (WaystoneSites.mother_site) et le registre figé des bêtes (Animals). Sûr
## depuis plusieurs fils une fois le registre lu.
##
## Rien ici ne touche WorldGenerator : relief, block_at, empreinte et
## WS.WORLDGEN_VERSION ne changent pas ; les bêtes ne sont jamais des voxels.
## Rien n'est sauvegardé : les troupeaux sont tirés de nouveau à chaque
## réveil (serveur, étape 3), qui vérifie en plus le monde tel qu'il est
## (bases, constructions, zones des pierres : `accept`). Le client du jeu ne
## calcule jamais les troupeaux (les tests et les outils, si).
##
## Le monde est découpé en cellules de WS.ANIMAL_CELL blocs. Une cellule a au
## plus un troupeau : ses ancres candidates (candidates) sont essayées dans
## l'ordre ; pour chacune, sa contrée (Journal.region_of), puis un tirage par
## rendez-vous entre les espèces de cette contrée (claimants) :
## 1. chaque espèce réclame la cellule si
##    hash2(h, key_hash(clé), 1) % 1000 < density, h = hash2(graine, cx, cz) ;
## 2. celles qui réclament sont rangées par hash2(h, key_hash(clé), 2)
##    croissant (égalité : par clé) ; la première dont l'ancre est valable à
##    cette candidate (anchor_ok, puis `accept`) prend la cellule ;
## 3. sinon, candidate suivante (sa contrée peut différer).
## L'ordre du registre ne compte jamais. Une espèce ajoutée ne change que les
## cellules qu'elle prend ; retirée, elle les rend (testé).
##
## Un troupeau est un dictionnaire :
## - "key" : « waystone:herd.<cx>_<cz> » (clé de sa cellule) ;
## - "cell" : Vector2i ; "species" : clé de l'espèce ;
## - "anchor" : Vector3i (x, y des pieds, z) : y = hauteur du sol (pieds sur
##   le dessus naturel), ou WS.SEA_LEVEL - WS.ANIMAL_SWIM_DROP pour une bête
##   qui nage ;
## - "region" : contrée de l'ancre ; "size" : nombre de bêtes ;
## - "leash" : laisse autour de l'ancre (blocs) ;
## - "distance" : distance horizontale de l'ancre au point d'arrivée ;
## - "welcome" : vrai pour le troupeau d'accueil (welcome_herd), qui remplace
##   le troupeau ordinaire de sa cellule ; "fallback" : vrai si son ancre est
##   au-delà de WS.ANIMAL_WELCOME_MAX (repli).

## Vue du point d'arrivée sur le lieu du troupeau d'accueil (openness) : de 0 à
## WELCOME_OPEN, un cran par quart de ses bêtes en vue. Compté sur les places
## des WELCOME_OPEN_DAYS premiers jours, à partir de celui de l'arrivée
## (first_day) : les bêtes vont et viennent dans leur laisse, celles vues au
## réveil n'y restent pas.
const WELCOME_OPEN := 2
const WELCOME_OPEN_DAYS := 4


## Relief qui garde ses colonnes en mémoire le temps d'un calcul (chacun fait le
## sien, jamais partagé) : exactement les valeurs de `source`. Les lignes de vue
## du troupeau d'accueil passent cent fois par les mêmes colonnes.
class Relief extends WorldShape:
	var source: WorldShape
	var _columns := {}
	var _solids := {}

	func _init(p_source: WorldShape) -> void:
		super(p_source.world_seed)
		source = p_source

	func column(x: int, z: int) -> Vector3i:
		var c := Vector2i(x, z)
		var known: Variant = _columns.get(c)
		if known != null:
			return known
		var col := source.column(x, z)
		_columns[c] = col
		return col

	## Voir HerdSites._solids_of.
	func solids(x: int, z: int) -> Array:
		var c := Vector2i(x, z)
		var known: Variant = _solids.get(c)
		if known != null:
			return known
		var h := column(x, z).x
		var out := [h, WorldFeatures.tree_span(self, x, z, h)]
		_solids[c] = out
		return out


## Hachage FNV-1a 32 bits des octets UTF-8 d'une clé : stable d'une version
## de Godot à l'autre (jamais String.hash()). Valeurs figées par les tests.
static func key_hash(key: String) -> int:
	var h := 0x811C9DC5
	for b in key.to_utf8_buffer():
		h = ((h ^ b) * 0x01000193) & 0xFFFFFFFF
	return h


## Graine des tirages des troupeaux, dérivée de la seed du monde.
static func salt_seed(world_seed: int) -> int:
	return WorldShape.derive_seed(world_seed, WS.ANIMAL_SALT)


## Jour de l'arrivée dans un monde neuf, celui des places de réveil que le
## gardien y donne (AnimalKeeper, DayCycle.day_number) : le premier jour est 1.
static func first_day() -> int:
	return DayCycle.day_number(WS.NEW_WORLD_TIME)


## Clé du troupeau de la cellule `cell`, puis d'une de ses bêtes.
static func cell_key(cell: Vector2i) -> String:
	return "%s%d_%d" % [WS.ANIMAL_HERD_KEY_PREFIX, cell.x, cell.y]


static func beast_key(herd_key: String, rank: int) -> String:
	return "%s%s%d" % [herd_key, WS.ANIMAL_BEAST_SEPARATOR, rank]


## Nombre de cellules par côté du monde.
static func cells_per_side() -> int:
	return ceili(float(WS.WORLD_SIZE) / WS.ANIMAL_CELL)


## Cellule qui contient la colonne (x, z).
static func cell_of(x: int, z: int) -> Vector2i:
	return Vector2i(WorldFeatures.cell_of(x, WS.ANIMAL_CELL), WorldFeatures.cell_of(z, WS.ANIMAL_CELL))


## Colonne du point d'arrivée (comme WaystoneSites.spawn_column).
static func spawn_column(spawn: Vector3) -> Vector2i:
	return Vector2i(floori(spawn.x), floori(spawn.z))


## Distance de Tchebychev entre deux colonnes.
static func chebyshev(a: Vector2i, b: Vector2i) -> int:
	return maxi(absi(a.x - b.x), absi(a.y - b.y))


## Hachage de la cellule (base du tirage par rendez-vous).
static func cell_hash(world_seed: int, cell: Vector2i) -> int:
	return WorldFeatures.hash2(salt_seed(world_seed), cell.x, cell.y)


## Ancres candidates de la cellule, dans l'ordre où les essayer : au plus
## WS.ANIMAL_SITE_TRIES colonnes à WS.ANIMAL_CELL_MARGIN blocs ou plus de ses
## bords, tirées de la seed (pas encore filtrées : bord du monde, départ).
static func candidates(world_seed: int, cell: Vector2i) -> Array[Vector2i]:
	var hc := cell_hash(world_seed, cell)
	var span := WS.ANIMAL_CELL - 2 * WS.ANIMAL_CELL_MARGIN
	var out: Array[Vector2i] = []
	for i in WS.ANIMAL_SITE_TRIES:
		var h := WorldFeatures.hash2(hc, i, 3)
		out.append(Vector2i(cell.x * WS.ANIMAL_CELL + WS.ANIMAL_CELL_MARGIN + h % span,
			cell.y * WS.ANIMAL_CELL + WS.ANIMAL_CELL_MARGIN + (h >> 16) % span))
	return out


## Vrai si la colonne est à WS.ANIMAL_EDGE_MARGIN blocs ou plus du bord du monde.
static func inside_margin(p: Vector2i) -> bool:
	var m := WS.ANIMAL_EDGE_MARGIN
	return p.x >= m and p.y >= m and p.x < WS.WORLD_SIZE - m and p.y < WS.WORLD_SIZE - m


## Contrée de la colonne (x, z) de calcul `col` (WorldShape.column), pieds
## sur le sol : comme WaystoneSites.region_at.
static func region_at(shape: WorldShape, x: int, z: int, col: Vector3i) -> String:
	var c := shape.continentalness(x, z) if col.y == Biomes.BEACH else 1.0
	return Journal.region_of(col.y, c, float(col.x), col.x)


## Blocs d'eau au-dessus d'un sol de hauteur h (WorldShape.column).
static func water_depth(h: int) -> int:
	return maxi(0, WS.SEA_LEVEL - h)


## Hauteur des pieds d'une bête de l'espèce `def` sur une colonne de hauteur h.
static func foot_y(def: Dictionary, h: int) -> int:
	return WS.SEA_LEVEL - WS.ANIMAL_SWIM_DROP if def["moves"] == "swim" else h


## Vrai si l'eau de la colonne de hauteur h convient à l'allure de l'espèce :
## à pied sec (marche, saut), au plus WS.ANIMAL_WADE_MAX_DEPTH (patauge), au
## moins WS.ANIMAL_SWIM_MIN_DEPTH (nage).
static func water_ok(def: Dictionary, h: int) -> bool:
	var depth := water_depth(h)
	match def["moves"]:
		"swim":
			return depth >= WS.ANIMAL_SWIM_MIN_DEPTH
		"wade":
			return depth <= WS.ANIMAL_WADE_MAX_DEPTH
	return depth == 0


## Vrai si aucun bloc généré (tronc, feuillage bas) n'occupe les pieds ou la
## tête d'une bête de l'espèce sur la colonne (x, z) de hauteur h : les bêtes
## passent sous les couronnes, jamais dans un tronc.
static func body_clear(shape: WorldShape, x: int, z: int, h: int, def: Dictionary) -> bool:
	if def["moves"] == "swim":
		return true # aucun arbre dans l'eau
	var s := WorldFeatures.tree_span(shape, x, z, h)
	var top := h + Animals.body_blocks(def)
	return _overlap(s.x, s.y, h, top) == 0 and _overlap(s.z, s.w, h, top) == 0


static func _overlap(a0: int, a1: int, b0: int, b1: int) -> int:
	return maxi(0, mini(a1, b1) - maxi(a0, b0))


## Vrai si (x, z), de calcul `col`, peut être l'ancre d'un troupeau de
## l'espèce : eau qui convient à son allure (water_ok) ; à pied, les 8
## colonnes voisines à WS.ANIMAL_MAX_SLOPE blocs ou moins de hauteur ; à la
## nage, les 8 voisines assez profondes ; pieds et tête libres (body_clear).
static func anchor_ok(shape: WorldShape, x: int, z: int, col: Vector3i, def: Dictionary) -> bool:
	var h := col.x
	if not water_ok(def, h):
		return false
	var swim: bool = def["moves"] == "swim"
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			if dx == 0 and dz == 0:
				continue
			var nh := shape.surface_height(x + dx, z + dz)
			if swim and water_depth(nh) < WS.ANIMAL_SWIM_MIN_DEPTH:
				return false
			if not swim and absi(nh - h) > WS.ANIMAL_MAX_SLOPE:
				return false
	return body_clear(shape, x, z, h, def)


# --- Tirage par rendez-vous ---------------------------------------------------------

## Espèces de `species` (définitions) qui réclament la cellule de hachage
## `hc`, de la gagnante à la dernière (voir l'en-tête). `use_density` faux :
## toute espèce de densité non nulle réclame (troupeau d'accueil).
static func claimants(hc: int, species: Array, use_density := true) -> Array[Dictionary]:
	var ranked: Array = []
	for d: Dictionary in species:
		var dens: int = d["density"]
		if dens <= 0:
			continue
		var kh: int = d["key_hash"] if d.has("key_hash") else key_hash(d["key"])
		if use_density and WorldFeatures.hash2(hc, kh, 1) % WS.ANIMAL_DENSITY_MAX >= dens:
			continue
		ranked.append([WorldFeatures.hash2(hc, kh, 2), d["key"], d])
	ranked.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	var out: Array[Dictionary] = []
	for e: Array in ranked:
		out.append(e[2])
	return out


## Espèces du registre `reg` rangées par contrée : contrée → Array (par clé).
static func by_region(reg: Dictionary) -> Dictionary:
	var out := {}
	for k in Animals.keys(reg):
		for r: String in reg[k]["regions"]:
			if not out.has(r):
				out[r] = []
			(out[r] as Array).append(reg[k])
	return out


## Taille d'un troupeau de l'espèce `def` dans la cellule de hachage `hc`.
static func herd_size(hc: int, def: Dictionary) -> int:
	var r: Vector2i = def["herd"]
	var kh: int = def["key_hash"] if def.has("key_hash") else key_hash(def["key"])
	return r.x + WorldFeatures.hash2(hc, kh, 3) % (r.y - r.x + 1)


static func _herd(cell: Vector2i, def: Dictionary, anchor: Vector3i, region: String, size: int, leash: int,
		spawn: Vector2i) -> Dictionary:
	return {
		"key": cell_key(cell),
		"cell": cell,
		"species": def["key"],
		"anchor": anchor,
		"region": region,
		"size": size,
		"leash": leash,
		"distance": Vector2(anchor.x - spawn.x, anchor.z - spawn.y).length(),
		"welcome": false,
		"fallback": false,
	}


# --- Troupeaux ----------------------------------------------------------------------

## Vrai si quelqu'un a bâti ou creusé à WS.ANIMAL_CLEAR_RADIUS blocs ou moins de `at` :
## un troupeau ne se réveille pas là. Un arbre coupé, une feuille prise ne comptent pas
## (au-dessus du sol et de l'eau de la seed, elle n'a mis que des arbres) : ils reviendront,
## et une forêt où l'on prend son bois garde ses bêtes.
static func is_disturbed(shape: WorldShape, edits: ChunkEdits, at: Vector3i) -> bool:
	return edits.has_edits_near(at, WS.ANIMAL_CLEAR_RADIUS, func(p: Vector3i, raw: int) -> bool:
		return raw == Blocks.AIR and p.y >= maxi(shape.surface_height(p.x, p.z), WS.SEA_LEVEL))


## Troupeau ordinaire de la cellule `cell` (sans le troupeau d'accueil), ou {}
## s'il n'y en a pas. Ancres à plus de WS.ANIMAL_SPAWN_CLEARANCE (Tchebychev)
## du départ et à WS.ANIMAL_EDGE_MARGIN du bord du monde. `accept` (facultatif,
## serveur) : Callable(ancre: Vector3i) -> bool, le monde tel qu'il est ;
## refusée, l'ancre passe à l'espèce ou à la candidate suivante.
static func ordinary_herd(shape: WorldShape, spawn: Vector3, cell: Vector2i, reg: Variant = null,
		accept := Callable()) -> Dictionary:
	var r := Animals.resolve(reg)
	if r.is_empty():
		return {}
	return _ordinary(shape, spawn_column(spawn), cell, by_region(r), accept)


static func _ordinary(shape: WorldShape, sc: Vector2i, cell: Vector2i, regions: Dictionary, accept: Callable) -> Dictionary:
	var hc := cell_hash(shape.world_seed, cell)
	for p in candidates(shape.world_seed, cell):
		if not inside_margin(p) or chebyshev(p, sc) <= WS.ANIMAL_SPAWN_CLEARANCE:
			continue
		var col := shape.column(p.x, p.y)
		var region := region_at(shape, p.x, p.y, col)
		if not regions.has(region):
			continue
		for d in claimants(hc, regions[region]):
			if not anchor_ok(shape, p.x, p.y, col, d):
				continue
			var anchor := Vector3i(p.x, foot_y(d, col.x), p.y)
			if accept.is_valid() and not accept.call(anchor):
				continue
			return _herd(cell, d, anchor, region, herd_size(hc, d), d["radius"], sc)
	return {}


## Premier angle (en pas de WS.ANIMAL_WELCOME_ANGLE_STEP degrés) des anneaux
## du troupeau d'accueil, tiré de la seed.
static func ring_start(world_seed: int) -> int:
	return WorldFeatures.hash2(salt_seed(world_seed), -1, -1) % (360 / WS.ANIMAL_WELCOME_ANGLE_STEP)


## Points d'un anneau de rayon `radius` (euclidien) autour de la colonne `c`,
## tous les WS.ANIMAL_WELCOME_ANGLE_STEP degrés, à partir de l'angle `start`
## (en pas).
static func ring_points(c: Vector2i, radius: int, start: int) -> Array[Vector2i]:
	var n := 360 / WS.ANIMAL_WELCOME_ANGLE_STEP
	var out: Array[Vector2i] = []
	for i in n:
		var a := deg_to_rad(float(((start + i) % n) * WS.ANIMAL_WELCOME_ANGLE_STEP))
		out.append(c + Vector2i(roundi(radius * cos(a)), roundi(radius * sin(a))))
	return out


## Ce qui est plein dans la colonne (x, z) du monde non modifié : [hauteur du
## sol, tranches de l'arbre (WorldFeatures.tree_span)].
static func _solids_of(shape: WorldShape, x: int, z: int) -> Array:
	if shape is Relief:
		return (shape as Relief).solids(x, z)
	var h := shape.surface_height(x, z)
	return [h, WorldFeatures.tree_span(shape, x, z, h)]


## Vrai si rien de solide, dans le monde non modifié (comme WorldShape.block_at :
## relief, arbres) ni dans la Pierre-Mère `mother` (WaystoneSites.mother_site,
## {} : pas de pierre), ne coupe la ligne droite de `from` à `to` : chaque
## bloc traversé est regardé, une fois ; chaque colonne, lue une fois. Avec
## `edits`, le pays tel qu'il est : murs bâtis, arbres abattus.
static func sight_clear(shape: WorldShape, from: Vector3, to: Vector3, mother := {}, edits: ChunkEdits = null) -> bool:
	var stone := not mother.is_empty()
	var foot: Vector3i = mother.get("pos", Vector3i.ZERO)
	var line := to - from
	var at := Vector3i(from.floor())
	var side := Vector3i(line.sign())
	# Part de la ligne parcourue à la prochaine face de chaque axe, puis d'une
	# face à l'autre.
	var next := Vector3(INF, INF, INF)
	var step := Vector3(INF, INF, INF)
	for k in 3:
		if side[k] != 0:
			step[k] = 1.0 / absf(line[k])
			next[k] = (at[k] + maxi(side[k], 0) - from[k]) / line[k]
	var solids := _solids_of(shape, at.x, at.z)
	var ground: int = solids[0]
	var tree: Vector4i = solids[1]
	while true:
		var put := edits.get_block(at) if edits != null else -1
		if put >= 0:
			if not Blocks.get_def(put)["transparent"]:
				return false
		elif at.y < ground or (at.y >= tree.x and at.y < tree.y) or (at.y >= tree.z and at.y < tree.w) \
				or (stone and WS.MOTHER_SHAPE.has(at - foot)):
			return false
		var k := next.min_axis_index()
		if next[k] >= 1.0:
			return true
		at[k] += side[k]
		next[k] += step[k]
		if k != Vector3.AXIS_Y:
			solids = _solids_of(shape, at.x, at.z)
			ground = solids[0]
			tree = solids[1]
	return true


## Nombre de bêtes du troupeau `herd` que l'œil d'un joueur debout au point
## d'arrivée voit en ligne droite, à leur place de réveil du jour `day`.
## `mother` : la Pierre-Mère, si elle est déjà calculée.
static func beasts_in_view(shape: WorldShape, spawn: Vector3, herd: Dictionary, day: int, reg: Variant = null,
		mother: Variant = null) -> int:
	var stone: Dictionary = mother if mother is Dictionary else WaystoneSites.mother_site(shape, spawn)
	var eye := spawn + Vector3.UP * WS.PLAYER_EYE_HEIGHT
	var body := Vector3(0.5, (Animals.species(herd["species"], reg)["size"] as Vector3).y * WS.ANIMAL_SIGHT_BODY, 0.5)
	var out := 0
	for rank: int in herd["size"]:
		out += int(sight_clear(shape, eye, Vector3(wake_spot(shape, spawn, herd, rank, day, reg)) + body, stone))
	return out


## Lieu plus ou moins dégagé, vu du point d'arrivée, de 0 à WELCOME_OPEN : la
## moins bonne des deux vues, celle du jour de l'arrivée et celle des
## WELCOME_OPEN_DAYS premiers.
static func openness(shape: WorldShape, spawn: Vector3, herd: Dictionary, reg: Variant = null, mother: Variant = null) -> int:
	var stone: Dictionary = mother if mother is Dictionary else WaystoneSites.mother_site(shape, spawn)
	var size: int = herd["size"]
	var out := WELCOME_OPEN
	var seen := 0
	var arrival := first_day()
	for day in range(arrival, arrival + WELCOME_OPEN_DAYS):
		seen += beasts_in_view(shape, spawn, herd, day, reg, stone)
		if day == arrival:
			@warning_ignore("integer_division")
			out = mini(out, 4 * seen / size)
	@warning_ignore("integer_division")
	return mini(out, 4 * seen / (size * WELCOME_OPEN_DAYS))


## Note d'une ancre dont une bête est en vue : une espèce curieuse ou placide
## d'abord, puis le lieu le plus dégagé (`open` : openness), puis une espèce
## assez haute pour dépasser l'herbe.
static func _welcome_score(def: Dictionary, open: int) -> int:
	return 2 * (WELCOME_OPEN + 1) * int(Animals.is_gentle(def)) + 2 * open + int((def["size"] as Vector3).y >= WS.ANIMAL_WELCOME_TALL)


## Troupeau d'accueil, visible dès l'arrivée : le premier de welcome_choices que
## permet `accept` (voir ordinary_herd ; monde existant : bases, constructions,
## zones des pierres), ou {}.
static func welcome_herd(shape: WorldShape, spawn: Vector3, reg: Variant = null, accept := Callable()) -> Dictionary:
	return first_accepted(welcome_choices(shape, spawn, reg), accept)


## Premier troupeau de `choices` dont `accept` permet l'ancre, ou {}.
static func first_accepted(choices: Array[Dictionary], accept := Callable()) -> Dictionary:
	for h in choices:
		if not accept.is_valid() or accept.call(h["anchor"]):
			return h
	return {}


## Tous les troupeaux d'accueil possibles, du préféré au dernier : ils ne
## dépendent que de la seed, du point d'arrivée et du registre. Long (toutes les
## lignes de vue, de l'ordre du dixième de seconde) : le serveur ne les calcule
## qu'une fois, à l'ouverture du monde, puis n'a plus qu'à demander au monde
## lequel il permet (first_accepted).
##
## Ancres sur les anneaux de WS.ANIMAL_WELCOME_MIN à WS.ANIMAL_WELCOME_MAX autour
## du départ (pas, angles et ordre fixes ; premier angle tiré de la seed :
## ring_start) ; espèce de la contrée de l'ancre (tirage par rendez-vous, sans la
## densité). Passent d'abord celles dont une bête est en vue directe à l'arrivée
## (beasts_in_view, first_day), la mieux notée devant (_welcome_score), puis
## dans l'ordre des anneaux ; ensuite les autres espèces douces
## (Animals.is_gentle), puis les autres tout court : la vue préfère, elle ne
## supprime jamais le troupeau. En dernier, le repli (« fallback ») : au-delà de
## l'anneau, jusqu'à WS.ANIMAL_WELCOME_FALLBACK_MAX, la plus proche d'abord, une
## espèce douce avant une autre à la même ancre. Laisse ramenée à
## WS.ANIMAL_WELCOME_LEASH.
static func welcome_choices(shape: WorldShape, spawn: Vector3, reg: Variant = null) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var r := Animals.resolve(reg)
	if r.is_empty():
		return out
	var relief := Relief.new(shape)
	var regions := by_region(r)
	var sc := spawn_column(spawn)
	var start := ring_start(shape.world_seed)
	var mother := WaystoneSites.mother_site(relief, spawn)
	var arrival := first_day()
	var noted: Array = [] # [note, rang, troupeau]
	for radius in range(WS.ANIMAL_WELCOME_MIN, WS.ANIMAL_WELCOME_FALLBACK_MAX + 1, WS.ANIMAL_WELCOME_RING_STEP):
		var beyond := radius > WS.ANIMAL_WELCOME_MAX
		for p in ring_points(sc, radius, start):
			if not inside_margin(p) or chebyshev(p, sc) <= WS.ANIMAL_SPAWN_KEEP_OUT:
				continue
			var col := relief.column(p.x, p.y)
			var region := region_at(relief, p.x, p.y, col)
			if not regions.has(region):
				continue
			var cell := cell_of(p.x, p.y)
			var hc := cell_hash(shape.world_seed, cell)
			var ranked := claimants(hc, regions[region], false)
			for d: Dictionary in ranked.filter(Animals.is_gentle) + ranked.filter(func(e: Dictionary) -> bool: return not Animals.is_gentle(e)):
				if not anchor_ok(relief, p.x, p.y, col, d):
					continue
				var h := _herd(cell, d, Vector3i(p.x, foot_y(d, col.x), p.y), region, herd_size(hc, d),
					mini(d["radius"], WS.ANIMAL_WELCOME_LEASH), sc)
				h["welcome"] = true
				h["fallback"] = beyond
				var note := -1
				if not beyond:
					note = int(Animals.is_gentle(d))
					if beasts_in_view(relief, spawn, h, arrival, r, mother) > 0:
						note = 2 + _welcome_score(d, openness(relief, spawn, h, r, mother))
				noted.append([note, noted.size(), h])
	noted.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0] or (a[0] == b[0] and a[1] < b[1]))
	for e: Array in noted:
		out.append(e[2])
	return out


## Troupeau de la cellule (cx, cz) : le troupeau d'accueil s'il y est, sinon le
## troupeau ordinaire, ou {}. `welcome` : le troupeau d'accueil déjà calculé
## (welcome_herd, qui coûte un anneau de colonnes), sinon il est calculé ici.
static func herd_in_cell(shape: WorldShape, spawn: Vector3, cx: int, cz: int, reg: Variant = null,
		welcome: Variant = null) -> Dictionary:
	var r := Animals.resolve(reg)
	if r.is_empty():
		return {}
	var w: Dictionary = welcome if welcome is Dictionary else welcome_herd(shape, spawn, r)
	var cell := Vector2i(cx, cz)
	if not w.is_empty() and w["cell"] == cell:
		return w
	return _ordinary(shape, spawn_column(spawn), cell, by_region(r), Callable())


## Troupeaux dont l'ancre est à `radius` blocs ou moins (à l'horizontale) de
## `pos`, du plus proche au plus loin (égalité : par clé). `welcome` : voir
## herd_in_cell.
static func herds_near(shape: WorldShape, spawn: Vector3, pos: Vector3, radius: float, reg: Variant = null,
		welcome: Variant = null) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var r := Animals.resolve(reg)
	if r.is_empty():
		return out
	var w: Dictionary = welcome if welcome is Dictionary else welcome_herd(shape, spawn, r)
	var regions := by_region(r)
	var sc := spawn_column(spawn)
	var lo := cell_of(floori(pos.x - radius), floori(pos.z - radius))
	var hi := cell_of(floori(pos.x + radius), floori(pos.z + radius))
	var n := cells_per_side()
	var found: Array = []
	for cz in range(maxi(lo.y, 0), mini(hi.y, n - 1) + 1):
		for cx in range(maxi(lo.x, 0), mini(hi.x, n - 1) + 1):
			var cell := Vector2i(cx, cz)
			var h: Dictionary = w if not w.is_empty() and w["cell"] == cell else _ordinary(shape, sc, cell, regions, Callable())
			if h.is_empty():
				continue
			var a: Vector3i = h["anchor"]
			var d := Vector2(a.x - pos.x, a.z - pos.z).length()
			if d <= radius:
				found.append([d, h["key"], h])
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	for e: Array in found:
		out.append(e[2])
	return out


## Tous les troupeaux du monde (outils et tests), cellule par cellule (ligne
## par ligne), le troupeau d'accueil à la place de celui de sa cellule.
static func all_herds(shape: WorldShape, spawn: Vector3, reg: Variant = null) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var r := Animals.resolve(reg)
	if r.is_empty():
		return out
	var w := welcome_herd(shape, spawn, r)
	var regions := by_region(r)
	var sc := spawn_column(spawn)
	for cz in cells_per_side():
		for cx in cells_per_side():
			var cell := Vector2i(cx, cz)
			var h: Dictionary = w if not w.is_empty() and w["cell"] == cell else _ordinary(shape, sc, cell, regions, Callable())
			if not h.is_empty():
				out.append(h)
	return out


# --- Places au réveil ---------------------------------------------------------------

## Décalage depuis l'ancre de la place de réveil de la bête de rang `rank` du
## troupeau `key`, le jour `day` : un point du disque de rayon `leash`, tiré
## de la seed en entiers seulement (même place sur toutes les machines) ;
## d'un jour à l'autre, le troupeau n'est pas au même endroit.
static func scatter(world_seed: int, key: String, rank: int, day: int, leash: int) -> Vector2i:
	if leash <= 0:
		return Vector2i.ZERO
	var h := WorldFeatures.hash2(WorldFeatures.hash2(salt_seed(world_seed), key_hash(key), rank), day, 7)
	var side := 2 * leash + 1
	for i in WS.ANIMAL_SCATTER_TRIES:
		var hi := WorldFeatures.hash2(h, i, 8)
		var dx := hi % side - leash
		var dz := (hi >> 16) % side - leash
		if dx * dx + dz * dz <= leash * leash:
			return Vector2i(dx, dz)
	return Vector2i.ZERO


## Place de réveil de la bête de rang `rank` du troupeau `herd`, le jour
## `day`, dans le monde non modifié : l'ancre décalée par scatter si la
## colonne convient (dans le monde, hors de la garde du départ, eau qui
## convient à l'allure, pieds et tête libres), sinon l'ancre. Le serveur y
## ajoute le monde tel qu'il est (étape 3).
static func wake_spot(shape: WorldShape, spawn: Vector3, herd: Dictionary, rank: int, day: int,
		reg: Variant = null) -> Vector3i:
	var def := Animals.species(herd["species"], reg)
	var a: Vector3i = herd["anchor"]
	var off := scatter(shape.world_seed, herd["key"], rank, day, herd["leash"])
	var p := Vector2i(a.x + off.x, a.z + off.y)
	if not WorldShape.is_inside(p.x, p.y) or chebyshev(p, spawn_column(spawn)) <= WS.ANIMAL_SPAWN_KEEP_OUT:
		return a
	var h := shape.surface_height(p.x, p.y)
	if not water_ok(def, h) or not body_clear(shape, p.x, p.y, h, def):
		return a
	return Vector3i(p.x, foot_y(def, h), p.y)
