class_name WorldSave
extends RefCounted
## Sauvegarde d'un monde, côté serveur uniquement.
##
## Structure (dans WorldSave.saves_root/<nom du monde>/) :
##   world.json          seed, taille, versions, dates   (jalon 1)
##                       heure du monde                  (jalon 6)
##                       table des blocs (format 2)      (jalon 8)
##                       règles du monde (« rules »)     (jalon 8)
##                       découvertes, « had_guests »     (jalon 8, carnet)
##   chunks/x_y_z.bin    chunks modifiés seulement (voir ChunkEdits)
##   rafts.json          radeaux                          (jalon 4)
##   bases.json          bases (totems, zones, invités)   (jalon 5)
##   waystones.json      pierres de chemin, Pierre-Mère   (jalon 9)
##   players/<id>.json   inventaire, position, carnet de route (« journal »)
##
## Tout ce qui s'écrit dans le monde passe par _put et _drop : dans un « .tmp » relu,
## puis renommé par-dessus l'ancien (SafeFile) ; un arrêt brutal ne laisse jamais un
## fichier coupé. Ils tiennent aussi le « reflet » du monde (`mirror`), dont se font les
## copies de secours. Un fichier illisible est gardé en « .corrompu » avant d'être
## réécrit. Les champs inconnus (version plus récente du jeu) sont relus et réécrits
## tels quels.

var world_name: String
var world_seed: int = 0
var size := Vector3i(WS.WORLD_SIZE, WS.WORLD_HEIGHT, WS.WORLD_SIZE)
var format_version: int = WS.SAVE_FORMAT_VERSION
var worldgen_version: int = WS.WORLDGEN_VERSION
var created_at: String = ""
var last_played_at: String = ""
## Identifiant aléatoire du monde. Les joueurs s'y identifient par une preuve
## propre à ce monde (PlayerToken.proof) : un hôte n'apprend jamais leur jeton.
var uid: String = ""
## Heure du monde en jours écoulés (voir DayCycle). Champ facultatif de
## world.json : un monde d'avant le cycle jour/nuit commence au matin.
var world_time: float = WS.NEW_WORLD_TIME
## Entrées de la table des blocs lue (« blocks ») que ce jeu ne connaît pas
## (bloc d'une version plus récente, d'un pack absent) : { clé -> id },
## réécrites avec la table de ce jeu (BlockTable.merged).
var blocks_unknown := {}
## Conflits de la table des blocs lue avec ce jeu (BlockTable.check), en
## clair : le monde n'est pas ouvert s'il y en a.
var block_conflicts: Array[String] = []
## Règles du monde (jalon 8), choisies à la création ; un monde d'avant les
## règles est en Balade (WorldRules.from_dict).
var rules := WorldRules.new()
## « Découvert d'abord par… » (jalon 8, carnet de route).
var discoveries := Discoveries.new()
## Vrai dès qu'un second pseudo est entré dans ce monde (le carnet montre
## alors « Accueillir quelqu'un »).
var had_guests := false
## Vrai quand le corps du Passeur (jalon 10) est réglé pour ce monde : monde
## créé au jalon 10, ou monde Voyage plus ancien dont l'hôte a fait son
## choix unique dans le menu (garder les forces et l'appétit, ou Voyage sans
## forces ni appétit, écrit comme réglage explicite). Écrit seulement s'il est vrai.
var body_offered := false
## Vrai dans un monde créé depuis que les pierres ne demandent que des matières
## proches (OfferingSources) ; les autres gardent l'ancienne règle, même si leurs
## pierres sont à reconstruire. Écrit seulement s'il est vrai.
var near_offerings := false
## Arbres abattus dont la souche reste, tenus par GroveKeeper ({} : aucun, rien d'écrit).
## Un champ qui n'est pas un dictionnaire reste dans _extra : gardé, jamais réécrit.
var felled := {}
## Champs de world.json que cette version ne connaît pas (version plus
## récente du jeu : carnet…) : réécrits tels quels.
var _extra := {}

## Le reflet : ce que contient le dossier du monde (chemin -> octets), suivi à chaque
## écriture. Entier seulement si WorldGuard l'a rempli à l'ouverture (jamais pour les
## mondes des outils et des tests).
var mirror := {}
## Fichiers du reflet que le disque n'a pas voulu prendre : réécrits à la sauvegarde
## suivante, et relus d'ici en attendant (le sac d'un invité parti entre-temps).
var unwritten := {}
## Plus rien ne va sur le disque, seul le reflet est tenu : le monde a été repris par un
## autre jeu.
var dry := false
## Un fichier vient de refuser malgré plusieurs essais : les suivants n'en ont qu'un.
var _tired := false
## La prise de ce jeu sur le monde, vérifiée avant chaque écriture (WorldGuard ; null :
## monde d'outil ou de test).
var hold: WorldHold
## Empreintes de tous les world.json de ce jeu, écrits ou tentés depuis l'ouverture : un
## autre contenu sur le disque vient d'un autre jeu (WorldGuard).
var world_prints := {}

## Champs de world.json lus par cette version (les autres vont dans _extra).
const KNOWN_KEYS: Array[String] = ["seed", "size", "format_version", "worldgen_version",
	"created_at", "last_played_at", "uid", "world_time", "blocks", "rules", "discoveries", "had_guests",
	"body_offered", "near_offerings", "felled"]

## Pourquoi le dernier load_or_create a échoué, en clair pour le joueur (""
## s'il a réussi) : affiché dans le menu (voir GameServer.start).
static var last_open_error := ""

## Le dossier des mondes. Ceux des copies, de la corbeille et du chantier sont à côté
## (WorldShelf). Les essais en changent.
static var saves_root := WS.SAVES_DIR

const WORLD_FILE := "world.json"
## Un contenu qui ne se lisait pas, gardé à côté.
const HURT := ".corrompu"


func _init(p_world_name: String) -> void:
	world_name = p_world_name


static func world_dir(p_world_name: String) -> String:
	return saves_root.path_join(p_world_name)


## Vrai si le monde existe (world.json, ou son « .tmp » si l'écriture a été
## coupée pendant le renommage : load_from_disk le reprend).
static func exists(p_world_name: String) -> bool:
	var path := world_dir(p_world_name).path_join(WORLD_FILE)
	return FileAccess.file_exists(path) or FileAccess.file_exists(path + SafeFile.TMP)


## world.json (ou son « .tmp ») lu sans rien charger ni réparer ; {} s'il est
## absent ou illisible.
static func _peek(p_world_name: String) -> Dictionary:
	return SafeFile.read_json(world_dir(p_world_name).path_join(WORLD_FILE), true)


## Version du générateur avec laquelle le monde a été créé (sans le charger
## ni afficher d'avertissement), ou -1 s'il est absent ou illisible.
static func stored_worldgen_version(p_world_name: String) -> int:
	var data := _peek(p_world_name)
	return -1 if data.is_empty() else SaveData.int_of(data.get("worldgen_version"), WS.WORLDGEN_VERSION)


## Règles d'un monde existant, lues sans le charger (menu), ou null s'il
## est absent ou illisible. Un monde d'avant les règles est en Balade.
## Sans avertissement pour un préréglage inconnu (le menu relit à chaque
## frappe) : il est émis au chargement réel du monde.
static func stored_rules(p_world_name: String) -> WorldRules:
	var data := _peek(p_world_name)
	return null if data.is_empty() else WorldRules.from_dict(data.get("rules"), false)


## Vrai si l'hôte doit d'abord choisir, une seule fois, si ce monde existant
## garde le corps du Passeur (question 11 du jalon 10) : monde Voyage d'avant
## le jalon 10 (corps actif d'après ses règles, sans « body_offered »). Lu
## sans charger le monde (menu) ; faux pour un monde absent ou illisible.
static func body_choice_due(p_world_name: String) -> bool:
	var d := _peek(p_world_name)
	return not d.is_empty() and not SaveData.is_true(d.get("body_offered")) and WorldRules.from_dict(d.get("rules"), false).body_enabled()


## Choix unique de l'hôte pour un monde Voyage d'avant le jalon 10 (voir
## body_choice_due) : `without_body` coupe le corps par un réglage explicite
## (jamais un changement de préréglage) ; sans choix (outils, tests, monde
## ouvert autrement que par le menu), le corps est gardé. Vrai si world.json
## doit être réécrit (la question est alors réglée pour toujours).
func settle_body_choice(without_body: bool) -> bool:
	if body_offered or not rules.body_enabled():
		return false
	if without_body:
		rules.overrides[WS.RULE_BODY] = false
	body_offered = true
	return true


## Avertissement pour un monde créé avec une autre version du générateur
## (`v` : version stockée dans world.json). "" si c'est la version actuelle.
static func version_notice(v: int) -> String:
	if v < WS.WORLDGEN_VERSION:
		return "Il vient d'une ancienne version : le relief a changé autour de tes constructions."
	if v > WS.WORLDGEN_VERSION:
		return "Il a été créé par une version plus récente du jeu : le relief sera celui de cette version-ci, différent autour de tes constructions. Mets le jeu à jour."
	return ""


func get_dir() -> String:
	return world_dir(world_name)


## Charge le monde s'il existe, sinon le crée avec la seed donnée
## (ou une seed aléatoire si p_seed est null) et le préréglage de règles
## `rules_preset` (ignoré pour un monde existant : ses règles ne changent pas).
## Un monde qu'on ne peut pas ouvrir (illisible, table des blocs en
## conflit) n'est jamais réécrit : null, et la raison dans last_open_error.
## `guard` : le gardien qui le tient déjà.
static func load_or_create(p_world_name: String, p_seed: Variant,
		rules_preset: String = WS.RULES_DEFAULT, guard: WorldGuard = null, options := {}) -> WorldSave:
	last_open_error = ""
	var save := WorldSave.new(p_world_name)
	if guard != null:
		guard.watch(save)
	if exists(p_world_name):
		var err := save.load_from_disk()
		if not save.block_conflicts.is_empty():
			# Table des blocs en conflit (déjà signalée par from_dict).
			last_open_error = "Le monde « %s » a une table de blocs incompatible avec cette version du jeu : il n'a pas été ouvert, rien n'a été modifié." % p_world_name
			return null
		if err != OK:
			push_error("Monde « %s » illisible (erreur %d)" % [p_world_name, err])
			last_open_error = "Le monde « %s » est illisible (erreur %d)." % [p_world_name, err]
			return null
	else:
		save.world_seed = p_seed if p_seed != null else SeedUtil.random_seed()
		save.created_at = Time.get_datetime_string_from_system(true)
		save.rules = WorldRules.with_preset(rules_preset)
		if WorldRules.option_refusal(options, save.rules.to_dict()) == WorldShelf.Why.NONE:
			save.rules = WorldRules.from_dict(WorldRules.with_options(options, save.rules.to_dict()), false)
		else:
			push_warning("Options d'un nouveau monde refusées : %s" % [options])
		save.body_offered = true # monde du jalon 10 : rien à choisir
		save.near_offerings = true
	if save.uid.is_empty(): # nouveau monde, ou monde d'avant les identifiants
		save.uid = PlayerToken.generate()
	save.last_played_at = Time.get_datetime_string_from_system(true)
	if save.store_to_disk() != OK:
		last_open_error = WorldTexts.NO_ROOM % WorldTexts.shown(p_world_name)
		return null
	return save


## Contenu de world.json : les champs inconnus lus (_extra), puis les champs
## connus par-dessus.
func to_dict() -> Dictionary:
	var d := _extra.duplicate(true)
	d.merge({
		# La seed est stockée en texte : JSON lit les nombres en flottants et
		# perdrait la précision d'un entier 64 bits.
		"seed": str(world_seed),
		"size": [size.x, size.y, size.z],
		"format_version": format_version,
		"worldgen_version": worldgen_version,
		"created_at": created_at,
		"last_played_at": last_played_at,
		"uid": uid,
		"world_time": world_time,
		"blocks": BlockTable.merged(blocks_unknown),
		"rules": rules.to_dict(),
		"discoveries": discoveries.to_save(),
		"had_guests": had_guests,
	}, true)
	if body_offered:
		d["body_offered"] = true
	if near_offerings:
		d["near_offerings"] = true
	if not felled.is_empty() and not d.has("felled"):
		d["felled"] = felled
	return d


## Lit world.json. ERR_INVALID_DATA s'il est inutilisable : pas de seed, ou
## table des blocs qui contredit ce jeu (block_conflicts, voir
## BlockTable.check) ; le monde ne doit alors pas être ouvert.
func from_dict(d: Dictionary) -> Error:
	if not d.has("seed") or not str(d["seed"]).is_valid_int():
		return ERR_INVALID_DATA
	var table := BlockTable.check(d.get("blocks"))
	block_conflicts = table["conflicts"]
	if not table["ok"]:
		push_warning("Monde « %s » : table des blocs incompatible avec cette version du jeu (%s). Monde non ouvert."
			% [world_name, "; ".join(block_conflicts)])
		return ERR_INVALID_DATA
	blocks_unknown = table["unknown"]
	_extra = SaveData.unknown_fields(d, KNOWN_KEYS)
	world_seed = str(d["seed"]).to_int()
	if SaveData.is_numbers(d.get("size"), 3):
		size = Vector3i(SaveData.vector_of(d["size"]))
	# Format 1 : sans table, ids dans les joueurs ; il passe au format 2 à
	# la première écriture. Un format plus récent n'est jamais rabaissé.
	var read_format := SaveData.int_of(d.get("format_version"), WS.SAVE_FORMAT_LEGACY)
	format_version = maxi(read_format, WS.SAVE_FORMAT_VERSION)
	if read_format > WS.SAVE_FORMAT_VERSION:
		push_warning("Monde « %s » au format de sauvegarde %d, jeu au format %d : ce qu'il a de plus récent est gardé tel quel."
			% [world_name, read_format, WS.SAVE_FORMAT_VERSION])
	worldgen_version = SaveData.int_of(d.get("worldgen_version"), WS.WORLDGEN_VERSION)
	created_at = str(d.get("created_at", ""))
	last_played_at = str(d.get("last_played_at", ""))
	uid = str(d.get("uid", ""))
	if not PlayerToken.is_valid(uid):
		uid = ""
	world_time = DayCycle.sanitize(d.get("world_time"))
	rules = WorldRules.from_dict(d.get("rules"))
	discoveries.load_save(d.get("discoveries"))
	had_guests = SaveData.is_true(d.get("had_guests"))
	body_offered = SaveData.is_true(d.get("body_offered"))
	near_offerings = SaveData.is_true(d.get("near_offerings"))
	var trees: Variant = SaveData.as_read(d.get("felled"))
	felled = trees if trees is Dictionary else {}
	if trees != null and not trees is Dictionary:
		_extra["felled"] = trees
	var expected := Vector3i(WS.WORLD_SIZE, WS.WORLD_HEIGHT, WS.WORLD_SIZE)
	if size != expected:
		push_warning("Monde de taille %s, jeu en %s : le terrain non modifié peut différer." % [size, expected])
	if worldgen_version != WS.WORLDGEN_VERSION:
		push_warning("Monde créé avec le générateur v%d, jeu en v%d : le terrain non modifié peut différer."
			% [worldgen_version, WS.WORLDGEN_VERSION])
	return OK


func load_from_disk() -> Error:
	var data: Variant = _load_json(WORLD_FILE)
	if not data is Dictionary:
		return ERR_PARSE_ERROR
	return from_dict(data)


func store_to_disk() -> Error:
	# Pleine précision : l'heure (flottant) est relue à l'identique.
	return _store_json(WORLD_FILE, to_dict(), true)


# --- Vers le disque ------------------------------------------------------------------

## Écrit `bytes` dans le fichier `rel` du monde : le reflet d'abord, puis le disque.
func _put(rel: String, bytes: PackedByteArray) -> Error:
	mirror[rel] = bytes
	if rel == WORLD_FILE:
		world_prints[SafeFile.print_of(bytes)] = true
	if dry:
		return OK
	unwritten[rel] = true
	if _is_lost():
		return ERR_LOCKED
	var path := get_dir().path_join(rel)
	var err := SafeFile.make_dir(path.get_base_dir())
	if err == OK:
		err = SafeFile.store(path, bytes, not _tired, func() -> bool: return not _is_lost())
	if err != OK:
		_tired = true
		return err
	unwritten.erase(rel)
	mirror.erase(rel + SafeFile.TMP) # posé par-dessus l'ancien
	return OK


## Vrai si un autre jeu tient le monde, ou si son dossier n'est plus là : rien n'y va.
func _is_lost() -> bool:
	return hold != null and not hold.is_mine()


## Retire le fichier `rel` du monde. Son « .tmp » d'abord : seul, il serait repris au
## prochain chargement.
func _drop(rel: String) -> Error:
	mirror.erase(rel)
	mirror.erase(rel + SafeFile.TMP)
	unwritten.erase(rel)
	if dry:
		return OK
	if _is_lost():
		return ERR_LOCKED
	for file: String in [rel + SafeFile.TMP, rel]:
		if has_file(file):
			var err := SafeFile.remove(get_dir().path_join(file))
			if err != OK:
				return err
	return OK


## Ce que le disque avait refusé, avant toute nouvelle écriture. Chaque fichier est tenté
## même si un autre échoue ; rend la première erreur.
func store_unwritten() -> Error:
	_tired = false
	var first := OK
	for rel: String in unwritten.keys():
		var err := _put(rel, mirror[rel])
		first = err if first == OK else first
	return first


## Garde en « .corrompu » ce qui ne se lit pas, avant qu'une écriture ne le remplace.
func keep_hurt(rel: String) -> void:
	var bytes: Variant = SafeFile.read(get_dir().path_join(rel))
	if bytes != null:
		_put(rel + HURT, bytes)


## Le « .tmp » complet d'une écriture coupée prend la place de `rel` ; ce qu'il y avait
## est gardé. Renommé, jamais réécrit : c'est le seul bon.
func _take_tmp(rel: String) -> void:
	if dry or _is_lost():
		return
	keep_hurt(rel)
	var path := get_dir().path_join(rel)
	var bytes: Variant = SafeFile.read(path + SafeFile.TMP)
	if bytes != null and SafeFile.take_tmp(path) == OK:
		mirror[rel] = bytes
		mirror.erase(rel + SafeFile.TMP)


# --- Chunks modifiés ----------------------------------------------------------------

const CHUNKS := "chunks"


func chunks_dir() -> String:
	return get_dir().path_join(CHUNKS)


## Fichier d'un chunk modifié, relatif au dossier du monde.
static func chunk_file(chunk: Vector3i) -> String:
	return CHUNKS.path_join(ChunkEdits.chunk_key(chunk) + ".bin")


## Charge toutes les modifications (chunks/x_y_z.bin). Les blocs inconnus de
## ce jeu (version plus récente, pack absent) sont gardés tels quels (voir
## ChunkEdits). Un chunk d'un format plus récent est « verrouillé » : ni
## chargé, ni modifiable, ni réécrit (ChunkEdits.lock_chunk). Si l'écriture a
## été coupée, on reprend le « .bin.tmp » complet. Les fichiers illisibles
## sont signalés et ignorés, et on en garde une copie « .corrompu » avant
## qu'une modification du chunk ne les écrase.
func load_chunk_edits() -> ChunkEdits:
	var edits := ChunkEdits.new()
	var dir := chunks_dir()
	if not DirAccess.dir_exists_absolute(dir):
		return edits
	var files := DirAccess.get_files_at(dir)
	for f in files:
		if f.ends_with(".bin"):
			_load_chunk_file(edits, f)
		elif f.ends_with(".bin.tmp") and not files.has(f.trim_suffix(".tmp")):
			# Coupure pendant le renommage (Windows efface l'ancien d'abord).
			_load_chunk_file(edits, f.trim_suffix(".tmp"))
	edits.take_dirty_chunks() # tout vient d'être chargé : rien à réécrire
	var unknown := edits.get_unknown_count()
	if unknown > 0:
		push_warning("Monde « %s » : %d bloc(s) inconnu(s) de cette version (version plus récente du jeu ou pack absent), gardés tels quels."
			% [world_name, unknown])
	return edits


func _load_chunk_file(edits: ChunkEdits, file_name: String) -> void:
	var path := chunks_dir().path_join(file_name)
	var chunk: Variant = ChunkEdits.parse_chunk_key(file_name.get_basename())
	if chunk == null:
		push_warning("Fichier de chunk au nom inattendu, ignoré : %s" % file_name)
		return
	var data := FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else PackedByteArray()
	if edits.decode_chunk(chunk, data):
		return
	if ChunkEdits.is_newer_format(data):
		edits.lock_chunk(chunk)
		push_warning("Chunk %s d'une version plus récente du jeu (format %d) : gardé tel quel, sans modification possible dans cette version."
			% [file_name, data[0]])
		return
	var tmp := path + ".tmp"
	var from_tmp := FileAccess.get_file_as_bytes(tmp) if FileAccess.file_exists(tmp) else PackedByteArray()
	if edits.decode_chunk(chunk, from_tmp):
		push_warning("Chunk repris depuis %s.tmp" % file_name)
		_take_tmp(CHUNKS.path_join(file_name))
		return
	push_warning("Chunk sauvegardé illisible, ignoré (copie gardée en .corrompu) : %s" % file_name)
	keep_hurt(CHUNKS.path_join(file_name))


## Écrit les chunks modifiés depuis la dernière sauvegarde. Un chunk revenu à son état
## d'origine voit son fichier supprimé. Un chunk verrouillé (format plus récent) n'est
## jamais touché. Celui qui ne s'écrit pas n'arrête pas les autres : il sera retenté à la
## prochaine sauvegarde ; rend la première erreur.
func store_chunk_edits(edits: ChunkEdits) -> Error:
	var first := OK
	var again: Array[Vector3i] = []
	for chunk in edits.take_dirty_chunks():
		if edits.is_locked(chunk):
			continue
		var err := _put(chunk_file(chunk), edits.encode_chunk(chunk)) if edits.has_chunk(chunk) else _drop(chunk_file(chunk))
		if err != OK:
			again.append(chunk)
			first = err if first == OK else first
	edits.mark_dirty(again)
	return first


# --- Radeaux -------------------------------------------------------------------------

const RAFTS_FILE := "rafts.json"


## Contenu de rafts.json (une liste, voir VehicleManager.load_save), ou null :
## absent, ou illisible (copie « .corrompu » gardée ; le distinguer par
## has_file(RAFTS_FILE)).
func load_rafts() -> Variant:
	return _load_shaped(RAFTS_FILE, func(d: Variant) -> bool: return d is Array)


## Pleine précision : les champs qu'on ne connaît pas sont réécrits à l'identique.
func store_rafts(data: Array) -> Error:
	return _store_json(RAFTS_FILE, data, true)


## Ce qui est bâti à bord des radeaux (jalon 11).
const VEHICLES_FILE := "vehicles.json"


## Contenu de vehicles.json (voir VehicleSave), ou null : absent, illisible, ou
## d'un format plus récent (copie « .corrompu » gardée ; le distinguer par
## has_file(VEHICLES_FILE)).
func load_vehicles() -> Variant:
	return _load_shaped(VEHICLES_FILE, VehicleSave.is_readable)


func store_vehicles(data: Dictionary) -> Error:
	return _store_json(VEHICLES_FILE, data, true)


# --- Bases -------------------------------------------------------------------------

const BASES_FILE := "bases.json"


## Contenu de bases.json (voir BaseManager.load_save), ou null : absent, ou
## illisible (copie « .corrompu » gardée ; le distinguer par has_file).
func load_bases() -> Variant:
	return _load_shaped(BASES_FILE, func(d: Variant) -> bool:
		return d is Array or (d is Dictionary and d.get("bases", []) is Array))


func store_bases(data: Dictionary) -> Error:
	return _store_json(BASES_FILE, data, true)


# --- Pierres de chemin (jalon 9) -----------------------------------------------------

const WAYSTONES_FILE := "waystones.json"


## Contenu de waystones.json (voir Waystones.from_save), ou null : absent, ou
## illisible (copie « .corrompu » gardée, voir _load_json ; le distinguer par
## has_file(WAYSTONES_FILE)).
func load_waystones() -> Variant:
	return _load_json(WAYSTONES_FILE)


## Pleine précision : l'heure de l'embrasement (flottant) est relue à l'identique.
func store_waystones(data: Dictionary) -> Error:
	return _store_json(WAYSTONES_FILE, data, true)


## Grandes créatures (GreatKeeper) ; null si absent ou illisible, comme waystones.json.
const GREAT_FILE := "great_beasts.json"


func load_great_beasts() -> Variant:
	return _load_json(GREAT_FILE)


func store_great_beasts(data: Dictionary) -> Error:
	return _store_json(GREAT_FILE, data, true)


## Lit un fichier JSON du monde. Absent : null. Illisible (écriture
## interrompue…) : null aussi, mais on en garde une copie « .corrompu » avant
## qu'une sauvegarde ne l'écrase, pour pouvoir le réparer à la main.
## Si l'écriture a été coupée pendant le renommage (Windows efface l'ancien
## fichier avant de déplacer le nouveau), on reprend le « .tmp » complet.
## Ce que le disque n'a pas encore pris se lit dans le reflet.
func _load_json(file_name: String) -> Variant:
	if dry or unwritten.has(file_name):
		return SafeFile.parse(mirror[file_name]) if mirror.has(file_name) else null
	var path := get_dir().path_join(file_name)
	var data: Variant = _parse_json_file(path)
	if data == null:
		var from_tmp: Variant = _parse_json_file(path + ".tmp")
		if from_tmp != null:
			push_warning("Sauvegarde reprise depuis %s.tmp" % path)
			_take_tmp(file_name)
			return from_tmp
	if data == null and FileAccess.file_exists(path):
		push_warning("Sauvegarde illisible : %s (copie gardée en .corrompu)" % path)
		keep_hurt(file_name)
	return data


## Comme _load_json, pour un fichier dont on connaît la forme : du JSON correct
## qui ne l'a pas (`expected` faux : abîmé à la main, ou version plus récente du
## jeu) vaut un fichier illisible, sinon il serait lu comme vide puis écrasé.
func _load_shaped(file_name: String, expected: Callable) -> Variant:
	var data: Variant = _load_json(file_name)
	if data == null or expected.call(data):
		return data
	push_warning("Sauvegarde inattendue : %s (copie gardée en .corrompu)" % get_dir().path_join(file_name))
	keep_hurt(file_name)
	return null


func has_file(file_name: String) -> bool:
	return FileAccess.file_exists(get_dir().path_join(file_name))


## Contenu JSON du fichier, ou null (absent ou illisible).
static func _parse_json_file(path: String) -> Variant:
	var bytes: Variant = SafeFile.read(path)
	return SafeFile.parse(bytes) if bytes != null else null


## Écrit un fichier JSON du monde. `full_precision` : flottants relus à l'identique
## (heure du monde).
func _store_json(file_name: String, data: Variant, full_precision := false) -> Error:
	return _put(file_name, JSON.stringify(data, "\t", true, full_precision).to_utf8_buffer())


# --- Joueurs -----------------------------------------------------------------------

const PLAYERS := "players"
## Suffixe d'un joueur mis de côté (archive_player).
const ARCHIVED := ".migre.json"


func players_dir() -> String:
	return get_dir().path_join(PLAYERS)


## Fichier d'un joueur, relatif au dossier du monde.
static func player_file(key: String) -> String:
	return PLAYERS.path_join(key.validate_filename() + ".json")


## Sauvegarde d'un joueur : {} si elle est absente, ou illisible (voir
## is_player_unreadable, à vérifier avant : un joueur illisible n'est pas un
## nouveau joueur).
func load_player(key: String) -> Dictionary:
	var data: Variant = _load_json(player_file(key))
	return data if data is Dictionary else {}


## Vrai si la sauvegarde du joueur existe mais ne se lit pas (fichier coupé,
## abîmé) : une copie « .corrompu » en est gardée. Le serveur refuse alors
## l'entrée sous ce pseudo plutôt que de repartir de zéro et d'écraser le
## fichier (et n'importe qui pourrait prendre ce pseudo).
func is_player_unreadable(key: String) -> bool:
	var file := player_file(key)
	var known := mirror.has(file) if dry else unwritten.has(file) or has_file(file) or has_file(file + SafeFile.TMP)
	if not known:
		return false
	var data: Variant = _load_json(file)
	if data != null and not data is Dictionary:
		push_warning("Sauvegarde de joueur inattendue : %s (copie gardée en .corrompu)" % file)
		keep_hurt(file)
	return not data is Dictionary


## Vrai si `f` (sans son dossier) est un fichier de joueur. Pas les « ._nom » que macOS pose
## à côté de chacun sur une clé USB : il y aurait un joueur de plus.
static func is_player_file(f: String) -> bool:
	return f.ends_with(".json") and not f.begins_with("._")


## Clés des joueurs sauvegardés dans ce monde (players/<clé>.json ; les
## sauvegardes mises de côté, temporaires ou abîmées ne comptent pas).
func player_keys() -> Array[String]:
	var out: Array[String] = []
	var waiting := unwritten.keys().filter(func(rel: String) -> bool: return rel.begins_with(PLAYERS + "/")) \
		.map(func(rel: String) -> String: return rel.get_file())
	for f: String in Array(SafeFile.files(players_dir())) + waiting:
		if is_player_file(f) and not f.ends_with(ARCHIVED) and not out.has(f.trim_suffix(".json")):
			out.append(f.trim_suffix(".json"))
	return out


## Met de côté la sauvegarde d'un joueur (players/<clé>.json →
## <clé>.migre.json) : elle ne sera plus chargée.
func archive_player(key: String) -> Error:
	var file := player_file(key)
	var bytes: Variant = mirror.get(file) if unwritten.has(file) else SafeFile.read(get_dir().path_join(file))
	if bytes == null:
		return OK
	var err := _put(file.trim_suffix(".json") + ARCHIVED, bytes)
	return err if err != OK else _drop(file)


func store_player(key: String, data: Dictionary) -> Error:
	return _store_json(player_file(key), data)
