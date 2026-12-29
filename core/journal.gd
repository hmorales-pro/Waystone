class_name Journal
extends RefCounted
## Carnet de route d'un joueur dans un monde (jalon 8). Logique pure,
## partagée : le serveur le tient (server/journal_keeper.gd) et le sauvegarde
## dans players/<clé>.json (« journal ») ; le client en garde une copie pour
## l'affichage (pistes, notifications, et le carnet lui-même).
##
## Format (sauvegarde) :
##   {"version": 1,
##    "entries": {"contrees": {"waystone:forest": {"day": 1, "at": [1024, 980]}},
##                "matieres": {"waystone:log": {"day": 1}}, "savoir_faire": {…}, "etapes": {…}},
##    "stats": {"waystone:on_foot": 1834.2, …},
##    "pistes_done": false,
##    "last_day": 3}
## « last_day » : dernier jour du monde compté dans « waystone:days ».
##
## Un journal de voyage, pas une liste de tâches : rien n'est débloqué,
## aucune proportion n'est calculée. Tout est désigné par clé texte
## (« waystone:… ») ; ce que cette version ne connaît pas (catégorie,
## entrée mal formée, statistique, champ) est gardé tel quel et réécrit, mais
## jamais envoyé au joueur (to_network). Au plus WS.JOURNAL_MAX_ENTRIES
## entrées par catégorie.

## Catégories du carnet (fixées par le jeu, texte simple).
const CONTREES := "contrees"
const MATIERES := "matieres"
const SAVOIR_FAIRE := "savoir_faire"
const ETAPES := "etapes"
## Pierres de chemin (jalon 9) : les pierres vues (« waystone:stone.<x>_<z> »,
## textes de la famille « waystone:stone ») et la Pierre-Mère ; les
## fragments lus (« waystone:fragment.NN », puis les gravures). Une version
## plus ancienne garde ces catégories telles quelles sans les comprendre.
const PIERRES := "pierres"
const FRAGMENTS := "fragments"
## Bêtes (jalon 10) : les espèces vues (clés d'animals.json), avec la contrée,
## le lieu et des faits (ENTRY_FACTS).
const BETES := "betes"
## Grandes créatures (clés de great_beasts.json), à part des bêtes et personnelles
## (PRIVATE_CATEGORIES). Toujours la dernière : on ajoute à la fin.
const GRANDES := "grandes"
const CATEGORIES: Array[String] = [CONTREES, MATIERES, SAVOIR_FAIRE, ETAPES, PIERRES, FRAGMENTS, BETES, GRANDES]

## Savoir-faire : gestes (les recettes sont « waystone: » + clé de la recette).
const FOUND_BASE := "waystone:found_base"
const SUMMON_RAFT := "waystone:summon_raft"
const TAKE_HELM := "waystone:take_helm"
## La barre lâchée en avançant : le courant l'a emmené (Current).
const DRIFT := "waystone:drift"
## Un premier bloc posé à bord d'un radeau (jalon 11).
const EXTEND_RAFT := "waystone:extend_raft"
const GO_HOME := "waystone:go_home"
## Son chez-soi sur une couchette, à bord d'un radeau (jalon 11).
const HOME_ABOARD := "waystone:home_aboard"
const LIGHT_NIGHT := "waystone:light_night"
const WELCOME_GUEST := "waystone:welcome_guest"
const RELIGHT_STONE := "waystone:relight_stone"
## Passé par une pierre de passage (jalon 11).
const PASS_STONE := "waystone:pass_stone"
## Un arbre abattu, et sa souche laissée : il repousse (jalon 11, Regrowth).
const STUMP := "waystone:stump"
const TEND_ANIMAL := "waystone:tend_animal"
const SHOO_ANIMAL := "waystone:shoo_animal"
const FEED_ANIMAL := "waystone:feed_animal"
## Voyage seulement (corps et appétit du Passeur) : ces deux-là n'existent pas
## en Balade, leur page vide non plus (JournalPanel.page_entries).
const EAT := "waystone:eat"
const REST_BY_FIRE := "waystone:rest_by_fire"

## Étapes.
const FIRST_NIGHT := "waystone:first_night"
const ONE_KM := "waystone:one_km"
const LONG_VOYAGE := "waystone:long_voyage"
## Une maison sur l'eau : le radeau porte WS.RAFT_HOUSE_BLOCKS blocs de plus que son
## pont d'origine. À qui pose un bloc à bord ce jour-là, ou après.
const HOUSE_AFLOAT := "waystone:house_afloat"
const UNDERGROUND := "waystone:underground"
const WORLD_EDGE := "waystone:world_edge"
const ALL_REGIONS := "waystone:all_regions"
const ONE_WEEK := "waystone:one_week"
const FIRST_STONE := "waystone:first_stone"
## Un premier rocher de filon lu : sa page dit comment lire les suivants. Étape
## personnelle (PRIVATE_KEYS) ; aucune entrée par rocher, aucun compte.
const FIRST_VEIN := "waystone:first_vein"
## La Pierre-Mère s'embrase (jalon 9, étape 7) : notée à chaque présent,
## puis aux absents de ce soir-là à leur retour ; jamais à un joueur venu
## après (WaystoneKeeper). Son entrée porte l'épilogue (ENTRY_LIT_DAY…).
const MOTHER_LIT := "waystone:mother_lit"
## Évanoui une première fois (jalon 10, Voyage) : on s'est réveillé chez soi,
## le sac au complet. Étape personnelle (PRIVATE_KEYS).
const FIRST_FAINT := "waystone:first_faint"
## Toutes les espèces du jeu de base ont été vues (has_all_animals).
const ALL_ANIMALS := "waystone:all_animals"
## Une bête nourrie a suivi le joueur, une première fois : elle a fait
## WS.ANIMAL_FOLLOW_NOTED blocs derrière lui (la nourrir ne suffit pas).
const ANIMAL_FOLLOWS := "waystone:animal_follows"
## Entrées personnelles : jamais réclamées dans les découvertes du monde
## (pas de « découvert d'abord par… » : ni un évanouissement, ni un rocher de
## filon ne s'annonce).
const PRIVATE_KEYS: Array[String] = [FIRST_FAINT, FIRST_VEIN]
## Catégories dont aucune entrée ne s'annonce aux autres.
const PRIVATE_CATEGORIES: Array[String] = [GRANDES]

## Contrées qui ne sont pas un biome.
const REGION_ISLETS := "waystone:islets"
const REGION_OPEN_SEA := "waystone:open_sea"
const REGION_PEAKS := "waystone:peaks"

## Statistiques.
const STAT_ON_FOOT := "waystone:on_foot"
const STAT_BY_RAFT := "waystone:by_raft"
const STAT_HIGHEST := "waystone:highest"
const STAT_FARTHEST := "waystone:farthest"
const STAT_PLACED := "waystone:placed"
const STAT_GATHERED := "waystone:gathered"
const STAT_DAYS := "waystone:days"
const STATS: Array[String] = [STAT_ON_FOOT, STAT_BY_RAFT, STAT_HIGHEST, STAT_FARTHEST, STAT_PLACED,
	STAT_GATHERED, STAT_DAYS]

## Condition de piste « le carnet a été ouvert » ({"ui": "journal"}).
const UI_JOURNAL := "journal"

## Champs d'une entrée : jour du monde où elle a été notée, et lieu (contrées).
const ENTRY_DAY := "day"
const ENTRY_AT := "at"
## Bête : la contrée où elle a été vue (clé), et ses faits, {fait: jour du
## monde}, notés une seule fois chacun (note_fact), jamais comptés : approchée
## calmement, caressée, un présent reçu, regardée longtemps, nourrie. Un fait
## inconnu est gardé, pas montré.
const ENTRY_REGION := "region"
const ENTRY_FACTS := "facts"
const FACT_CLOSE := "close"
const FACT_PETTED := "petted"
const FACT_GIFT := "gift"
const FACT_WATCHED := "watched"
const FACT_FED := "fed"
const FACTS: Array[String] = [FACT_CLOSE, FACT_WATCHED, FACT_PETTED, FACT_GIFT, FACT_FED]
## Fragment lu : la pierre où il est gravé (sa clé).
const ENTRY_STONE := "stone"
## Étape MOTHER_LIT : l'épilogue, valeurs calculées par le serveur quand le
## joueur l'apprend (le texte vient des données du carnet) : jour de
## l'embrasement (ENTRY_DAY aussi, même pour un absent qui l'apprend à son
## retour), contrées où les pierres brûlent (clés), pierres rallumées dans
## le monde (jamais affichées), distances à pied et en radeau (blocs),
## pseudos de ceux qui ont rallumé une pierre, et s'il était absent ce
## soir-là.
const ENTRY_LIT_DAY := "lit_day"
const ENTRY_REGIONS := "regions"
const ENTRY_LIT_COUNT := "lit_count"
const ENTRY_ON_FOOT := "on_foot"
const ENTRY_BY_RAFT := "by_raft"
const ENTRY_PARTICIPANTS := "participants"
const ENTRY_ABSENT := "absent"

## Champs connus du carnet sauvegardé.
const KNOWN_KEYS: Array[String] = ["version", "entries", "stats", "pistes_done", "last_day"]

var version: int = WS.JOURNAL_VERSION
## {catégorie: {clé: entrée (Dictionary)}} pour les catégories connues.
var entries := {}
## {clé: nombre} : statistiques (connues ou non, tant que ce sont des nombres).
var stats := {}
## Vrai : plus de pistes (vétéran, ou dernière piste faite).
var pistes_done := false
## Dernier jour du monde compté dans STAT_DAYS (0 : aucun).
var last_day := 0
## Gardés tels quels : catégories inconnues, entrées mal formées (par
## catégorie), statistiques qui ne sont pas des nombres, champs inconnus.
var _unknown_categories := {}
var _bad_entries := {}
var _unknown_stats := {}
var _extra := {}


func _init() -> void:
	for cat in CATEGORIES:
		entries[cat] = {}


# --- Entrées et statistiques ---------------------------------------------------------

## Note l'entrée `key` dans la catégorie `cat`. Vrai seulement si elle est
## nouvelle (une entrée n'est jamais réécrite) ; faux aussi pour une
## catégorie inconnue, une clé vide ou une catégorie pleine.
func note(cat: String, key: String, entry: Dictionary = {}) -> bool:
	if not entries.has(cat) or key.is_empty() or has(cat, key):
		return false
	var in_cat: Dictionary = entries[cat]
	if in_cat.size() >= WS.JOURNAL_MAX_ENTRIES:
		return false
	in_cat[key] = entry.duplicate(true)
	return true


func has(cat: String, key: String) -> bool:
	return entries.has(cat) and (entries[cat] as Dictionary).has(key)


## Entrée notée (copie), {} si elle ne l'est pas.
func entry_of(cat: String, key: String) -> Dictionary:
	return (entries[cat][key] as Dictionary).duplicate(true) if has(cat, key) else {}


## Note le fait `fact` (Journal.FACT_CLOSE…), au jour `day`, dans une entrée
## déjà notée. Vrai seulement s'il est nouveau (un fait n'est jamais réécrit).
## Des faits illisibles (sauvegarde abîmée) sont gardés tels quels : rien ne
## s'y ajoute.
func note_fact(cat: String, key: String, fact: String, day: int) -> bool:
	if fact.is_empty() or not has(cat, key):
		return false
	var entry: Dictionary = entries[cat][key]
	var facts: Variant = entry.get(ENTRY_FACTS, {})
	if not facts is Dictionary or (facts as Dictionary).has(fact):
		return false
	(facts as Dictionary)[fact] = day
	entry[ENTRY_FACTS] = facts
	return true


## Vrai si le fait est déjà noté.
func has_fact(cat: String, key: String, fact: String) -> bool:
	if not has(cat, key):
		return false
	var facts: Variant = (entries[cat][key] as Dictionary).get(ENTRY_FACTS)
	return facts is Dictionary and (facts as Dictionary).has(fact)


## Jour où le fait a été noté (0 : pas noté, ou illisible).
func fact_day(cat: String, key: String, fact: String) -> int:
	return entry_day({ENTRY_DAY: entries[cat][key][ENTRY_FACTS][fact]}) if has_fact(cat, key, fact) else 0


## Nombre d'entrées notées dans la catégorie.
func count(cat: String) -> int:
	return (entries[cat] as Dictionary).size() if entries.has(cat) else 0


func keys_of(cat: String) -> Array[String]:
	var out: Array[String] = []
	if entries.has(cat):
		for k: String in entries[cat]:
			out.append(k)
	return out


func stat(key: String) -> float:
	var v: Variant = stats.get(key, 0.0)
	return float(v) if v is float or v is int else 0.0


## Ajoute `amount` à une statistique (compteur, distance).
func add_stat(key: String, amount: float) -> void:
	if is_finite(amount):
		stats[key] = _number(stat(key) + amount)


## Garde le plus grand de la statistique et de `value`. Vrai si elle change.
func max_stat(key: String, value: float) -> bool:
	if not is_finite(value) or (stats.has(key) and stat(key) >= value):
		return false
	stats[key] = _number(value)
	return true


## Un nombre entier reste entier (réécrit « 12 », pas « 12.0 »).
static func _number(v: float) -> Variant:
	return int(v) if v == floorf(v) and absf(v) <= float(1 << 53) else v


# --- Sauvegarde et réseau -------------------------------------------------------------

## Carnet écrit dans players/<clé>.json : tout ce qui a été lu, connu ou non.
func to_save() -> Dictionary:
	var d := _extra.duplicate(true)
	var out_entries := _unknown_categories.duplicate(true)
	for cat in CATEGORIES:
		var e: Dictionary = (_bad_entries.get(cat, {}) as Dictionary).duplicate(true)
		e.merge((entries[cat] as Dictionary).duplicate(true), true)
		out_entries[cat] = e
	var out_stats := _unknown_stats.duplicate(true)
	out_stats.merge(stats.duplicate(true), true)
	d.merge({
		"version": version,
		"entries": out_entries,
		"stats": out_stats,
		"pistes_done": pistes_done,
		"last_day": last_day,
	}, true)
	return d


## Ce que reçoit le joueur : entrées décrites par le contenu du carnet
## (CarnetContent), statistiques connues ; rien de ce qui est inconnu.
func to_network() -> Dictionary:
	var out_entries := {}
	for cat in CATEGORIES:
		var e := {}
		for key: String in entries[cat]:
			if CarnetContent.has_entry(cat, key):
				e[key] = (entries[cat][key] as Dictionary).duplicate(true)
		out_entries[cat] = e
	var out_stats := {}
	for key in STATS:
		if stats.has(key):
			out_stats[key] = stats[key]
	return {"version": version, "entries": out_entries, "stats": out_stats, "pistes_done": pistes_done}


## Relit un carnet (sauvegarde ou réseau). Types vérifiés : ce qui n'a pas la
## bonne forme est gardé à part (réécrit tel quel), jamais utilisé.
func load_save(v: Variant) -> void:
	_init_empty()
	if v == null:
		return
	if not v is Dictionary:
		push_warning("Carnet de route illisible (%s) : carnet vide" % type_string(typeof(v)))
		return
	var d: Dictionary = v
	_extra = SaveData.unknown_fields(d, KNOWN_KEYS)
	var read_version: Variant = d.get("version", WS.JOURNAL_VERSION)
	if read_version is float or read_version is int:
		version = maxi(int(read_version), WS.JOURNAL_VERSION)
	pistes_done = d.get("pistes_done") == true
	var day: Variant = d.get("last_day", 0)
	last_day = maxi(int(day), 0) if day is float or day is int else 0
	var read_entries: Variant = d.get("entries", {})
	if read_entries is Dictionary:
		for cat: Variant in read_entries:
			var raw: Variant = read_entries[cat]
			if not CATEGORIES.has(cat) or not raw is Dictionary:
				_unknown_categories[cat] = SaveData.as_read(raw)
				continue
			var good: Dictionary = entries[cat]
			var bad := {}
			for key: Variant in raw:
				if good.size() + bad.size() >= WS.JOURNAL_MAX_ENTRIES:
					break # le reste d'un fichier gonflé est ignoré
				if key is String and not (key as String).is_empty() and raw[key] is Dictionary:
					good[key] = SaveData.as_read(raw[key])
				else:
					bad[key] = SaveData.as_read(raw[key])
			if not bad.is_empty():
				_bad_entries[cat] = bad
	var read_stats: Variant = d.get("stats", {})
	if read_stats is Dictionary:
		for key: Variant in read_stats:
			var s: Variant = read_stats[key]
			if key is String and (s is float or s is int) and is_finite(float(s)):
				stats[key] = _number(float(s))
			else:
				_unknown_stats[key] = SaveData.as_read(s)


func _init_empty() -> void:
	version = WS.JOURNAL_VERSION
	entries = {}
	for cat in CATEGORIES:
		entries[cat] = {}
	stats = {}
	pistes_done = false
	last_day = 0
	_unknown_categories = {}
	_bad_entries = {}
	_unknown_stats = {}
	_extra = {}


# --- Contrées --------------------------------------------------------------------------

## Contrée d'une position (clé « waystone:… »), ou "" (océan près des côtes) :
## `biome` (Biomes), continentalité de la colonne, hauteur des pieds et
## hauteur du terrain (WorldShape.surface_height : nombre de blocs pleins).
## - montagne, pieds à WS.SNOW_Y ou plus haut : les cimes enneigées ;
## - plage au large (continentalité < WS.COAST_START) : les îlots ;
## - océan au fond à au moins WS.OPEN_SEA_DEPTH sous la mer : le large ;
## - sinon la clé du biome.
static func region_of(biome: int, continentalness: float, foot_y: float, ground_h: int) -> String:
	if not Biomes.is_valid(biome):
		return ""
	if biome == Biomes.MOUNTAINS and foot_y >= WS.SNOW_Y:
		return REGION_PEAKS
	if biome == Biomes.BEACH and continentalness < WS.COAST_START:
		return REGION_ISLETS
	if biome == Biomes.OCEAN:
		return REGION_OPEN_SEA if ground_h <= WS.SEA_LEVEL - WS.OPEN_SEA_DEPTH else ""
	return WS.BASE_NAMESPACE + str(Biomes.DEFS[biome]["key"])


## Vrai si le carnet a vu les cinq contrées terrestres.
func has_all_land_regions() -> bool:
	for key in WS.JOURNAL_LAND_REGIONS:
		if not has(CONTREES, key):
			return false
	return true


# --- Bêtes ----------------------------------------------------------------------------

## Vrai si le carnet a vu toutes les espèces du jeu de base (« waystone:… »)
## que contient le registre `reg` (null : celui du jeu ; Animals) : comptées
## dans le registre, jamais celles d'un pack. Aucune espèce : faux.
func has_all_animals(reg: Variant = null) -> bool:
	var base := Animals.keys(reg).filter(func(k: String) -> bool: return k.begins_with(WS.BASE_NAMESPACE))
	return not base.is_empty() and base.all(func(k: String) -> bool: return has(BETES, k))


# --- Matières -------------------------------------------------------------------------

## Vrai si l'entrée `e` (id de bloc ou clé d'objet, voir Items) est une
## matière, notée à sa première entrée dans l'inventaire : décrite comme telle
## par le contenu du carnet ; sinon, bloc posable, provision ou matière
## qu'aucune recette ne produit (contenu d'un pack). Les ouvrages fabriqués
## (planches, établi, œuf cuit…) vont dans Savoir-faire.
static func is_material(e: Variant) -> bool:
	if e is String:
		if not Items.is_known(e):
			return false
		return CarnetContent.has_entry(MATIERES, e) or (Items.kind(e) != WS.ITEM_KIND_TOOL and not is_crafted(e))
	if not e is int or not Blocks.is_valid(e) or e == Blocks.AIR or e == Blocks.UNKNOWN:
		return false
	if CarnetContent.has_entry(MATIERES, Blocks.text_key(e)):
		return true
	return Blocks.is_placeable(e) and not Blocks.is_unlimited(e) and not is_crafted(e)


## Clé du savoir-faire d'une recette (« waystone:planks ») ; les RPC gardent
## la clé courte.
static func recipe_key(recipe_key_short: String) -> String:
	return WS.BASE_NAMESPACE + recipe_key_short


## Contrée (clé « waystone:… ») où se trouve la matière `e` : celle du biome
## dont elle est la ressource dominante, "" s'il n'y en a pas (objet compris).
static func region_of_resource(e: Variant) -> String:
	var biome := Biomes.biome_of_resource(e) if e is int else -1
	return WS.BASE_NAMESPACE + str(Biomes.DEFS[biome]["key"]) if biome >= 0 else ""


## Recettes qui utilisent l'entrée `e`, bloc ou objet (« Sert à : … »), dans
## l'ordre de Recipes.LIST : calculé, donc juste aussi pour les recettes des
## packs.
static func recipes_using(e: Variant) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for r: Dictionary in Recipes.LIST:
		if Recipes.ingredient_count(r, e) > 0:
			out.append(r)
	return out


## Vrai si une recette produit l'entrée `e` (bloc ou objet).
static func is_crafted(e: Variant) -> bool:
	return Recipes.makes(e)


## Indice calculé d'une recette jamais fabriquée (quand les données du carnet
## n'en donnent pas) : ses ingrédients, la contrée de chaque matière de
## contrée, « se fabrique » pour le produit d'une autre recette, et le poste
## s'il en faut un (établi ou totem, feu de camp). Fonction pure.
## « Il faut : argile ×3 (plaine) et charbon ×1 (montagne), à l'établi ou au totem. »
static func recipe_hint(recipe: Dictionary) -> String:
	var parts := PackedStringArray()
	var ingredients: Variant = recipe.get("in", {})
	if ingredients is Dictionary:
		for e: Variant in ingredients:
			if not (e is int or e is String):
				continue
			var part := "%s ×%d" % [Items.entry_name(e).to_lower(), int(ingredients[e])]
			var region := region_of_resource(e)
			if not region.is_empty():
				part += " (%s)" % CarnetContent.name_of(CONTREES, region).to_lower()
			elif is_crafted(e):
				part += " (se fabrique)"
			parts.append(part)
	var text := "Il faut : %s" % join_and(parts) if not parts.is_empty() else "Il faut un peu de tout"
	var at: String = Recipes.STATION_AT.get(recipe.get("station"), "")
	if not at.is_empty():
		text += ", " + at
	return text + "."


## « a », « a et b », « a, b et c ».
static func join_and(parts: PackedStringArray) -> String:
	if parts.size() <= 1:
		return "".join(parts)
	return "%s et %s" % [", ".join(parts.slice(0, parts.size() - 1)), parts[parts.size() - 1]]


# --- Journal daté (onglet Voyages) ----------------------------------------------------

## Jour du monde d'une entrée (0 s'il manque ou n'est pas un nombre).
static func entry_day(entry: Dictionary) -> int:
	var d: Variant = entry.get(ENTRY_DAY)
	return maxi(int(d), 0) if (d is int or d is float) and is_finite(float(d)) else 0


## Journal daté, CALCULÉ à partir des jours des entrées (rien de plus n'est
## stocké) : [{"day": N, "entries": [[catégorie, clé], …]}], le jour le plus
## récent en premier ; dans un jour, catégories dans l'ordre de CATEGORIES et
## entrées dans l'ordre des données du carnet (les membres d'une famille,
## « waystone:stone.3_5 », à la place de leur famille, triés). Seules les
## entrées décrites par le contenu du carnet, avec un jour, y figurent.
static func dated_log(journal: Journal) -> Array[Dictionary]:
	var by_day := {}
	if journal != null:
		for cat in CATEGORIES:
			var members := {}
			for key in journal.keys_of(cat):
				var data_key := CarnetContent.entry_key(cat, key)
				if not data_key.is_empty():
					if not members.has(data_key):
						members[data_key] = []
					(members[data_key] as Array).append(key)
			for data_key in CarnetContent.keys_of(cat):
				var keys: Array = members.get(data_key, [])
				keys.sort()
				for key: String in keys:
					var day := entry_day(journal.entries[cat][key])
					if day <= 0:
						continue
					if not by_day.has(day):
						by_day[day] = []
					(by_day[day] as Array).append([cat, key])
	var days := by_day.keys()
	days.sort()
	days.reverse()
	var out: Array[Dictionary] = []
	for day: int in days:
		out.append({"day": day, "entries": by_day[day]})
	return out


# --- Pistes ---------------------------------------------------------------------------

## Endroits qui font passer une piste devant les autres : à bord d'un radeau, au bord d'une
## eau où il tiendrait.
const PLACE_ABOARD := "aboard"
const PLACE_SHORE := "shore"


## Piste à montrer (une seule) : {key, text, when, done, evening}, ou {} s'il n'y
## en a plus (pistes_done, ou toutes faites). Une piste faite est sautée ; une
## piste du soir (un feu, puis un lit) passe devant les autres le soir (phase ≥
## WS.PISTE_EVENING_PHASE) et la nuit, jusqu'à l'aube, et attend le soir
## le reste du temps. `phase` : DayCycle.phase de l'heure du monde. `place` (PLACE_…) :
## là où est le joueur ; une piste de cet endroit (« at ») passe devant les autres, et ne se
## dit que là si elle n'a de sens que là (« only_at ») ; une piste de la terre ferme
## (« ashore ») attend qu'il ait quitté son radeau.
static func next_piste(journal: Journal, phase: float, pistes: Array = CarnetContent.pistes(), place := "") -> Dictionary:
	if journal == null or journal.pistes_done:
		return {}
	var evening := is_evening(phase)
	if evening:
		for p: Dictionary in pistes:
			if p.get("evening", false) and not piste_done(journal, p) and piste_ready(journal, p):
				return p
	var first := {}
	for p: Dictionary in pistes:
		if p.get("evening", false) or piste_done(journal, p) or not piste_ready(journal, p) \
				or place == PLACE_ABOARD and p.get("ashore", false) or p.get("only_at", false) and p.get("at", "") != place:
			continue
		if not place.is_empty() and p.get("at", "") == place:
			return p
		if first.is_empty():
			first = p
	return first


## Les conseils du début finis, ce qui n'a de sens que là où il est, en `place`, se dit
## encore : {} s'il n'y a rien.
static func place_piste(journal: Journal, pistes: Array, place: String) -> Dictionary:
	for p: Dictionary in pistes:
		if p.get("only_at", false) and p.get("at", "") == place and not piste_done(journal, p) and piste_ready(journal, p):
			return p
	return {}


## Vrai le soir et la nuit (voir next_piste).
static func is_evening(phase: float) -> bool:
	return phase >= WS.PISTE_EVENING_PHASE or is_night(phase)


## Vrai quand la ligne du jour dit « nuit ».
static func is_night(phase: float) -> bool:
	return DayCycle.moment_name(phase) == WS.DAY_MOMENT_NIGHT


## Ce que dit la piste `p` à cette heure : le soir ne vient plus quand il fait nuit.
static func piste_text(p: Dictionary, phase: float) -> String:
	return str(p["night"] if p.has("night") and is_night(phase) else p.get("text", ""))


## Vrai si le moment est venu de proposer cette piste : sans « when » (une condition,
## comme « done »), toujours.
static func piste_ready(journal: Journal, piste: Dictionary) -> bool:
	return not piste.get("when") is Dictionary or condition_met(journal, piste["when"])


## Recette que la piste `p` demande de fabriquer (sa clé courte), "" si ce n'en est
## pas une : le sac la met en tête (BagPanel.wanted). Une piste hors du carnet la nomme
## elle-même (« recipe » : Hud.passage_piste).
static func piste_recipe(p: Dictionary) -> String:
	if p.has("recipe"):
		return p["recipe"]
	var cond: Variant = p.get("done")
	if cond is Dictionary and cond.get("cat") == SAVOIR_FAIRE:
		for r: Dictionary in Recipes.LIST:
			if recipe_key(r["key"]) == cond.get("key"):
				return r["key"]
	return ""


static func piste_done(journal: Journal, piste: Dictionary) -> bool:
	var cond: Variant = piste.get("done", {})
	return condition_met(journal, cond if cond is Dictionary else {})


## Condition d'une piste (données) :
## - {"cat": c, "any": true} : au moins une entrée dans la catégorie c ;
## - {"cat": c, "key": k} : l'entrée k est notée ;
## - {"cat": c, "keys": [...], "min": n} : au moins n de ces entrées ;
## - {"cat": c, "prefix": p} : au moins une entrée dont la clé commence par p
##   (« waystone:stone. » : une pierre de chemin, pas la Pierre-Mère) ;
## - {"ui": "journal"} : le carnet a été ouvert (c'est la dernière piste : le
##   client le dit au serveur, request_pistes_done, qui met pistes_done) ;
## une forme inconnue est tenue pour faite (la piste est sautée, rien ne
## bloque).
static func condition_met(journal: Journal, cond: Dictionary) -> bool:
	if not is_known_condition(cond):
		return true
	if cond.has("ui"):
		return journal.pistes_done
	var cat: String = cond["cat"]
	if cond.get("any") == true:
		return journal.count(cat) > 0
	if cond.has("key"):
		return journal.has(cat, cond["key"])
	if cond.has("prefix"):
		return has_prefix(journal, cat, cond["prefix"])
	var n := 0
	for k: Variant in cond["keys"]:
		if k is String and journal.has(cat, k):
			n += 1
	return n >= int(cond["min"])


## Vrai si la condition a une des formes connues (voir condition_met).
static func is_known_condition(cond: Dictionary) -> bool:
	if cond.has("ui"):
		return cond["ui"] == UI_JOURNAL
	if not cond.get("cat") is String:
		return false
	if cond.get("any") == true:
		return true
	if cond.get("key") is String:
		return true
	if cond.has("prefix"):
		return cond["prefix"] is String and not (cond["prefix"] as String).is_empty()
	var keys: Variant = cond.get("keys")
	var n: Variant = cond.get("min")
	return keys is Array and (n is int or n is float)


## Vrai si la catégorie `cat` a au moins une entrée dont la clé commence par
## `prefix`.
static func has_prefix(journal: Journal, cat: String, prefix: String) -> bool:
	if journal == null:
		return false
	for key in journal.keys_of(cat):
		if key.begins_with(prefix):
			return true
	return false
