class_name CarnetContent
extends RefCounted
## Contenu du carnet de route (jalon 8) : noms, textes, indices et ligne du
## journal daté de chaque entrée, par catégorie, et les pistes des premières minutes. Tout vient de
## content/waystone/carnet.json (WS.CARNET_CONTENT_PATH), lu une seule fois
## puis figé ; c'est déjà le modèle des packs (jalon 14).
##
## Une entrée absente des données (pack absent, version plus récente) reçoit
## un texte générique calculé : son nom est sa clé sans espace de noms.
## Familles de clés (jalon 9) : une clé « a.b » sans données propres prend
## celles de « a » (entry_key) ; ainsi « waystone:stone.3_5 », clé d'une
## pierre propre à chaque monde, prend les textes de « waystone:stone ».
## Les textes gardent leurs touches entre accolades ({interact}) : l'affichage
## les remplace selon le clavier (KeyLabels.fill).

## Champs d'une entrée.
const FIELD_NAME := "name"
const FIELD_TEXT := "text"
const FIELD_HINT := "hint"
## Ligne du journal daté (onglet Voyages : « Arrivé dans le marais. »).
const FIELD_LOG := "log"
## Contrées : « de la forêt » (« la pierre de chemin de la forêt ») et
## « en forêt » (« on en trouve en forêt »).
const FIELD_OF := "of"
const FIELD_WHERE := "where"
## Pierres de chemin : texte d'une pierre rallumée (« text » : endormie),
## page au crayon d'une contrée sans pierre vue (« Quelque part dans le
## marais, une pierre dort. ») et ligne du journal daté d'un rallumage
## (calculée : « Rallumé la pierre de chemin du marais. »).
const FIELD_TEXT_LIT := "text_lit"
const FIELD_TEXT_RIDDLE := "text_riddle"
const FIELD_HINT_REGION := "hint_region"
## La même page quand un rocher de son filon a été noté (« Un filon affleure en
## forêt. Sa source dort encore. »).
const FIELD_HINT_VEIN := "hint_vein"
const FIELD_LOG_LIT := "log_lit"
## Étape « La Pierre-Mère » (étape 7) : l'épilogue, en morceaux remplis à
## l'affichage (JournalPanel.epilogue_text, champs EPILOGUE_FIELDS) : le
## début ({day}, {regions}), la route ({on_foot} et {by_raft}, ou {on_foot}
## seul sans radeau), les compagnons ({participants} : pas quand le lecteur
## est seul à avoir rallumé des pierres), la ligne de l'absent, la fin.
const FIELD_EPILOGUE := "epilogue"
const FIELD_EPILOGUE_TRAVEL := "epilogue_travel"
const FIELD_EPILOGUE_WALK := "epilogue_walk"
const FIELD_EPILOGUE_WITH := "epilogue_with"
const FIELD_EPILOGUE_ABSENT := "epilogue_absent"
const FIELD_EPILOGUE_END := "epilogue_end"
const EPILOGUE_FIELDS: Array[String] = ["day", "regions", "on_foot", "by_raft", "participants"]
## Bêtes (jalon 10) : ce que le serveur dit au joueur quand il reçoit le
## présent de l'espèce ({n}, {item}), quand elle n'a rien pour lui
## aujourd'hui, et quand il l'a chassée (AnimalTexts).
const FIELD_GIFT_LOG := "gift_log"
const FIELD_EMPTY_LOG := "empty_log"
const FIELD_SHOO_LOG := "shoo_log"
## Tortue-île : où elle est en ce moment (turtle_line). Ces deux phrases et son `hint` ont un
## gabarit, le côté de l'île (« à l'est »).
const FIELD_ASLEEP := "text_asleep"
const FIELD_SWIMS := "text_swims"
const SIDE := "cote"
## Une ligne par fait noté avec l'espèce (fact_text ; « text_close » dit son
## caractère, connu seulement une fois approchée) : ce préfixe, puis le fait
## (Journal.FACTS, testé).
const FACT_PREFIX := "text_"
const FACT_FIELDS: Array[String] = ["text_close", "text_watched", "text_petted", "text_gift", "text_fed"]
const FIELDS: Array[String] = [FIELD_NAME, FIELD_TEXT, FIELD_HINT, FIELD_LOG, FIELD_OF, FIELD_WHERE, FIELD_TEXT_LIT, FIELD_TEXT_RIDDLE,
	FIELD_HINT_REGION, FIELD_HINT_VEIN, FIELD_LOG_LIT, FIELD_EPILOGUE, FIELD_EPILOGUE_TRAVEL, FIELD_EPILOGUE_WALK, FIELD_EPILOGUE_WITH,
	FIELD_EPILOGUE_ABSENT, FIELD_EPILOGUE_END, FIELD_GIFT_LOG, FIELD_EMPTY_LOG, FIELD_SHOO_LOG, FIELD_ASLEEP, FIELD_SWIMS]
## Texte et indice d'une entrée sans données.
const GENERIC_TEXT := "Noté en chemin."
const GENERIC_HINT := "Quelque part sur l'île…"
## Ligne du journal daté d'une entrée sans données (« Noté : Fougere bleue. »).
const GENERIC_LOG := "Noté : %s."

## Données lues : {catégorie: {clé: {name, text, hint}}, "pistes": [...]},
## {} tant qu'elles ne sont pas chargées (ou si le fichier est illisible).
static var _data := {}
static var _loaded := false


## Les données, lues au premier appel. Fichier absent ou illisible :
## avertissement, et carnet sans textes (tout reste noté, avec des textes
## génériques).
static func data() -> Dictionary:
	if not _loaded:
		_loaded = true
		# Absent (export sans content/*.json) : prévu, donc un avertissement,
		# sans laisser le moteur écrire son erreur « Can't open file ».
		if not FileAccess.file_exists(WS.CARNET_CONTENT_PATH):
			push_warning("Carnet de route : %s absent, textes génériques" % WS.CARNET_CONTENT_PATH)
		else:
			_data = parse(FileAccess.get_file_as_string(WS.CARNET_CONTENT_PATH))
			if _data.is_empty():
				push_warning("Carnet de route : %s illisible, textes génériques" % WS.CARNET_CONTENT_PATH)
		_data.make_read_only()
	return _data


## Contenu d'un texte JSON (celui de carnet.json), ou {} s'il est illisible.
## Les catégories qui ne sont pas des dictionnaires, les entrées qui ne sont
## pas des dictionnaires de textes et les pistes mal formées sont ignorées.
static func parse(text: String) -> Dictionary:
	var json := JSON.new()
	if text.is_empty() or json.parse(text) != OK or not json.data is Dictionary:
		return {}
	var src: Dictionary = json.data
	var out := {}
	for cat: Variant in src:
		if cat == "pistes" or not src[cat] is Dictionary:
			continue
		var entries := {}
		var raw: Dictionary = src[cat]
		for key: Variant in raw:
			if key is String and raw[key] is Dictionary:
				var fields := {}
				for f: String in FIELDS + FACT_FIELDS:
					if (raw[key] as Dictionary).get(f) is String:
						fields[f] = raw[key][f]
				entries[key] = fields
		out[str(cat)] = entries
	var pistes: Array = []
	var raw_pistes: Variant = src.get("pistes", [])
	if raw_pistes is Array:
		for p: Variant in raw_pistes:
			if p is Dictionary and (p as Dictionary).get("key") is String and (p as Dictionary).get("text") is String:
				pistes.append({
					"key": p["key"],
					"text": p["text"],
					"when": p.get("when") if p.get("when") is Dictionary else null,
					"done": p.get("done") if p.get("done") is Dictionary else {},
					"evening": p.get("evening") == true,
				})
				if p.get("at") is String:
					pistes[-1]["at"] = p["at"]
				for only: String in ["ashore", "only_at"]:
					if p.get(only) == true:
						pistes[-1][only] = true
				if p.get("night") is String:
					pistes[-1]["night"] = p["night"]
	out["pistes"] = pistes
	return out


## Vrai si les données décrivent l'entrée `key` de la catégorie `cat`,
## elle-même ou sa famille (entry_key).
static func has_entry(cat: String, key: String) -> bool:
	return not entry_key(cat, key).is_empty()


## Clé des données qui décrit `key` : elle-même si les données l'ont, sinon
## la plus proche de sa famille (« a.b.c » → « a.b » → « a » : on retire un
## « .… » à la fois, jamais avant l'espace de noms), "" si aucune.
static func entry_key(cat: String, key: String) -> String:
	var entries: Variant = data().get(cat)
	if cat == "pistes" or not entries is Dictionary:
		return ""
	var k := key
	while not (entries as Dictionary).has(k):
		var dot := k.rfind(".")
		if dot <= k.find(":"):
			return ""
		k = k.left(dot)
	return k


## Clés des entrées d'une catégorie, dans l'ordre des données.
static func keys_of(cat: String) -> Array[String]:
	var out: Array[String] = []
	var entries: Variant = data().get(cat)
	if cat != "pistes" and entries is Dictionary:
		for k: String in entries:
			out.append(k)
	return out


## Nom affiché d'une entrée ; sans données : la clé sans son espace de noms
## (« pack:fougere_bleue » → « Fougere bleue »).
static func name_of(cat: String, key: String) -> String:
	return _field(cat, key, FIELD_NAME, generic_name(key))


## Texte d'une entrée notée (touches entre accolades non remplacées).
static func text_of(cat: String, key: String) -> String:
	return _field(cat, key, FIELD_TEXT, GENERIC_TEXT)


## Indice d'une entrée pas encore notée.
static func hint_of(cat: String, key: String) -> String:
	return _field(cat, key, FIELD_HINT, GENERIC_HINT)


## Ligne du journal daté d'une entrée notée (« Arrivé dans le marais. »).
static func log_of(cat: String, key: String) -> String:
	return _field(cat, key, FIELD_LOG, GENERIC_LOG % name_of(cat, key))


## Ligne d'un fait noté avec l'entrée (Journal.FACTS), "" sans données.
static func fact_text(cat: String, key: String, fact: String) -> String:
	return _field(cat, key, FACT_PREFIX + fact, "")


## Ce que `field` dit de la tortue-île quand elle est de ce côté de l'île (GreatSites.side_of).
static func turtle_line(field: String, side: String) -> String:
	return _field(Journal.GRANDES, GreatBeasts.TURTLE, field, "").format({SIDE: side})


## Nom générique d'une clé : sans espace de noms, « _ » en espaces, première
## lettre en majuscule.
static func generic_name(key: String) -> String:
	var bare := key.get_slice(":", key.get_slice_count(":") - 1).replace("_", " ").strip_edges()
	if bare.is_empty():
		return key
	return bare.left(1).to_upper() + bare.substr(1)


## Pistes, dans l'ordre : [{key, text, done (condition), evening}] ; `night`, facultatif :
## ce que dit la piste une fois la nuit tombée (Journal.piste_text).
static func pistes() -> Array:
	var p: Variant = data().get("pistes", [])
	return p if p is Array else []


## Champ `field` d'une entrée (sa famille comprise), `fallback` sans données.
static func field_of(cat: String, key: String, field: String, fallback: String = "") -> String:
	return _field(cat, key, field, fallback)


static func _field(cat: String, key: String, field: String, fallback: String) -> String:
	var k := entry_key(cat, key)
	if k.is_empty():
		return fallback
	var v: Variant = data()[cat][k].get(field)
	return v if v is String and not (v as String).is_empty() else fallback
