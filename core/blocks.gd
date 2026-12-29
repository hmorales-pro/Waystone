class_name Blocks
extends RefCounted
## Registre des types de blocs. L'id d'un bloc est aussi son id dans les
## données voxel (canal TYPE de Voxel Tools) et son index dans la
## VoxelBlockyLibrary : l'ordre ci-dessous ne doit donc jamais changer une fois
## des mondes sauvegardés. On ajoute les nouveaux blocs à la fin.
## Les ids 0 à WS.BASE_BLOCK_IDS - 1 sont réservés au jeu de base (les packs
## prendront la suite).
##
## Id inconnu (monde ouvert par une version plus ancienne du jeu, ou sans un
## de ses packs) : il est gardé tel quel dans les sauvegardes et montré comme
## le bloc UNKNOWN (voir shown, ChunkEdits).

const AIR := 0
const STONE := 1
const DIRT := 2
const GRASS := 3
const SAND := 4
const WATER := 5
const PLANKS := 6
const TOTEM := 7
# Jalon 6 : tous les ids sont réservés d'un coup (ressources des biomes,
# blocs fabriqués). Ne jamais les renuméroter.
const LOG := 8
const LEAVES := 9
const CLAY := 10
const MUD := 11
const GLOWMOSS := 12
const COAL_ORE := 13
const SNOW := 14
const WORKBENCH := 15
const GLASS := 16
const BRICKS := 17
const CUT_STONE := 18
const LANTERN := 19
const CAMPFIRE := 20
# Étape « sauvegardes sûres » : remplace à l'affichage un id que ce jeu ne
# connaît pas (jamais généré, posé ni fabriqué ; ne se casse pas).
const UNKNOWN := 21
# Jalon 9 : pierres de chemin, posées par le serveur seul (jamais générées,
# posées par un joueur ni fabriquées ; ne se cassent pas). Une pierre est une
# colonne : socle gravé, puis la pierre (endormie ou rallumée). La
# Pierre-Mère : socle 3 × 3, colonne de socles, cœur (endormi ou embrasé).
const WAYSTONE_FOOT := 22
const WAYSTONE_DORMANT := 23
const WAYSTONE_LIT := 24
const MOTHER_DORMANT := 25
const MOTHER_LIT := 26
# Jalon 10 : faits avec les présents des bêtes (plumes, toison, mues).
const FEATHER_CUSHION := 27
const FELT := 28
const SHELL_MOSAIC := 29
# Jalon 11 : ids pris d'avance, en une fois (docs/ordonnancement.md §3.1).
const SAIL := 30
const BUNK := 31
const PASSAGE_STONE := 32

const COUNT := 33

## Description de chaque bloc, indexée par id.
## - name : nom affiché
## - color : couleur de base (style « couleurs unies » en attendant les textures)
## - top_color : couleur de la face du dessus si différente (ex. herbe)
## - solid : on entre en collision avec
## - transparent : laisse voir les faces derrière lui
## - speckle : couleur de mouchetures sur la tuile (minerai)
## - frame : couleur d'un cadre autour des faces qui n'ont pas de top_color
##   (lanterne : sinon on la confondrait avec le sable ; établi : avec un mur de
##   planches ; pierre taillée : avec la pierre)
## - emissive : brille dans le noir (matériau émissif)
## - light : lumière émise une fois posé {color, energy, range, et height si elle
##   n'est pas au milieu du bloc : sa hauteur dans la case (0,5 sinon)}
## - look : apparence dans le style mid-poly (une des LOOKS, LOOK_NATURAL si
##   absent) : relief naturel, feuillage, bloc fabriqué, verre ou liquide
## - mark : signe peint sur ses côtés (et son dessus s'il n'a pas de
##   top_color), dans les deux styles (une clé de BlockLibrary.STYLE_MARKS :
##   « ? » pour le bloc inconnu, spirale éteinte ou pleine pour les pierres de
##   chemin, une barque pour la pierre de passage) : un état d'un bloc ne se lit
##   jamais par la couleur seule
## - mark_color : couleur du signe (celle du cadre si absente)
## - inlay : motif de plusieurs couleurs peint sur ses faces (son dessus aussi
##   s'il n'a pas de top_color), dans les deux styles : {pattern (une clé de
##   BlockLibrary.INLAY_PATTERNS : coutures, points, tesselles), colors}
## - unbreakable : ne se casse pas (bloc inconnu, pierres de chemin) ; le
##   serveur refuse en le disant (« ne se casse pas (nom) »)
## - dress : habillage du style mid-poly autour de la colonne (une des
##   DRESSES : menhir de la pierre de chemin, éclats de la Pierre-Mère)
## - dress_base : peut porter un habillage (les blocs sous le bloc habillé,
##   sur la hauteur de l'habillage, dress_span : le socle gravé) ; sinon on
##   voit les cubes et leurs signes
## - beam : lueur ronde visible de loin quand il est posé {color, size,
##   always} (always : visible aussi le jour, et à toute distance)
## - form : ce qu'on voit de lui quand il n'est pas posé, dans la main et dans
##   l'interface (une des FORMS, dessinée par MatterMesh) : une bûche, un tas de
##   sable, une lanterne… Absent : FORM_BLOCK, un bloc tout simple à ses couleurs,
##   avec son cadre, son signe et son motif (bloc inconnu, réservé, d'un pack)
## - carved : posé, il montre cet objet-là, grandeur nature, à la place d'un cube
##   (OuvrageMesh, sur le relief sans cubes) : l'établi, le totem, la pierre de passage
## - grain : matière de cet objet posé (une des GRAINS) : du bois et son fil (défaut),
##   ou de la pierre
## - cushion : amortit les chutes (jalon 10, corps du Passeur en Voyage), de
##   0 (rien, défaut) à 1 (aucun dégât) : les crans perdus en tombant dessus
##   sont multipliés par (1 − cushion), arrondis vers le bas (feuillage et
##   neige, feutre : la moitié ; coussin de plumes : aucun dégât)
## - glean : objet qu'on glane parfois en cassant ce bloc là où la nature l'a
##   mis (jalon 10) : {item (clé d'objet, Items), per_mille (chances sur
##   1000)} ; le bloc lui-même se ramasse toujours (core/glean.gd)
## - family : famille d'outil du bloc (jalon 10), une clé texte ; l'outil de
##   cette famille (Items, « tool ») en prend plusieurs à la fois là où la
##   nature les a mis (core/tool_effects.gd). Sans outil, rien ne change.
## - aboard : où il se pose (jalon 11, une des ABOARD_…) : dans le monde et à bord
##   d'un radeau (défaut), à bord seulement (voile), ou jamais à bord (ce qui tient à
##   un lieu : totem, pierres)
## - deck : le pont d'un radeau se prolonge avec lui (jalon 11) ; les autres blocs se
##   posent dessus
## - sail : nombre de voiles que vaut le bloc, à bord (jalon 11, RaftShape.sails) :
##   le vent la prend (Wind.sail_boost), et le radeau la montre dressée
##   (VoileMesh) au lieu d'un cube
## - clear_above : cases qui restent libres au-dessus de lui à bord (mât et toile) :
##   demandées à la pose, puis réservées
## - home : un lit (jalon 11, couchette) : on s'y allonge, et la nuit on y dort
##   (core/bed.gd). À bord, on en fait aussi son chez-soi : H et le réveil d'un
##   évanoui ramènent à côté de lui (GameServer.handle_home_aboard) ; à terre, le
##   chez-soi reste le totem
## - passage : une pierre de passage (jalon 11) : elle relie les bases qui en ont une
## - reserved : bloc d'un jalon à venir (is_reserved) : son id, sa clé, ses
##   motifs, sa forme et ses collisions sont là, mais aucun joueur ne peut l'avoir, le
##   poser ni le casser (refus : « bloc d'une version plus récente du jeu »),
##   et une sauvegarde plus récente qui en contient les garde. Pour l'ouvrir :
##   retirer ce réglage et l'ajouter à PLACEABLE
const DEFS := [
	{"key": "air", "name": "Air", "color": Color(0, 0, 0, 0), "solid": false, "transparent": true},
	{"key": "stone", "name": "Pierre", "sound": "stone", "form": "rock", "color": Color("8a8d91"), "solid": true, "transparent": false,
		"family": "waystone:stone"},
	{"key": "dirt", "name": "Terre", "sound": "earth", "form": "clod", "color": Color("7a5533"), "solid": true, "transparent": false},
	{"key": "grass", "name": "Herbe", "sound": "grass", "form": "turf", "color": Color("7a5533"), "top_color": Color("6aa84f"), "solid": true, "transparent": false,
		"glean": {"item": "waystone:seeds", "per_mille": 150}},
	{"key": "sand", "name": "Sable", "sound": "sand", "form": "heap", "color": Color("d8c58a"), "solid": true, "transparent": false},
	{"key": "water", "name": "Eau", "sound": "water", "form": "drop", "color": Color(0.22, 0.45, 0.85, 0.6), "solid": false, "transparent": true,
		"look": "liquid"},
	{"key": "planks", "name": "Planches", "sound": "wood", "form": "planks", "color": Color("a7773f"), "solid": true, "transparent": false,
		"look": "crafted", "deck": true},
	{"key": "totem", "name": "Totem", "sound": "wood", "form": "totem", "carved": true, "color": Color("f2a33a"), "solid": true, "transparent": false, "look": "crafted",
		"aboard": ABOARD_NEVER, "light": {"color": Color("f2a33a"), "energy": 1.2, "range": 8.0}},
	{"key": "log", "name": "Tronc", "sound": "wood", "form": "log", "color": Color("6b4a2b"), "top_color": Color("b08850"), "solid": true, "transparent": false,
		"family": "waystone:wood"},
	{"key": "leaves", "name": "Feuillage", "sound": "leaves", "form": "leaves", "color": Color("3f7d3a"), "solid": true, "transparent": false,
		"look": "foliage", "cushion": 0.5, "glean": {"item": "waystone:berries", "per_mille": 120}},
	{"key": "clay", "name": "Argile", "sound": "earth", "form": "loaf", "color": Color("a3a9b5"), "solid": true, "transparent": false},
	{"key": "mud", "name": "Boue", "sound": "mud", "form": "puddle", "color": Color("4e3b2a"), "top_color": Color("5a4a32"), "solid": true, "transparent": false,
		"glean": {"item": "waystone:mushroom", "per_mille": 200}},
	{"key": "glowmoss", "name": "Mousse luisante", "sound": "moss", "form": "moss", "color": Color("3e6b45"), "top_color": Color("38a88a"), "solid": true,
		"transparent": false, "emissive": true},
	{"key": "coal_ore", "name": "Charbon", "sound": "stone", "form": "ore", "color": Color("8a8d91"), "speckle": Color("2b2b2b"), "solid": true, "transparent": false,
		"family": "waystone:stone"},
	{"key": "snow", "name": "Neige", "sound": "snow", "form": "balls", "color": Color("f2f5f7"), "solid": true, "transparent": false,
		"cushion": 0.5},
	{"key": "workbench", "name": "Établi", "sound": "wood", "form": "bench", "carved": true, "color": Color("c9935a"), "top_color": Color("7a5530"), "frame": Color("3e2a1a"),
		"solid": true, "transparent": false, "look": "crafted"},
	{"key": "glass", "name": "Verre", "sound": "glass", "form": "pane", "color": Color(0.85, 0.95, 1.0, 0.35), "solid": true, "transparent": true,
		"look": "glass"},
	{"key": "bricks", "name": "Briques", "sound": "stone", "form": "bricks", "color": Color("b5523b"), "solid": true, "transparent": false,
		"look": "crafted"},
	{"key": "cut_stone", "name": "Pierre taillée", "sound": "stone", "form": "ashlar", "color": Color("9da0a4"), "frame": Color("6c6f73"), "solid": true,
		"transparent": false, "look": "crafted"},
	{"key": "lantern", "name": "Lanterne", "sound": "glass", "color": Color("f6d27a"), "frame": Color("4a3a28"), "solid": true,
		"transparent": false, "emissive": true, "look": "crafted", "form": "lantern",
		"light": {"color": Color("ffd08a"), "energy": 1.6, "range": 10.0}},
	{"key": "campfire", "name": "Feu de camp", "sound": "wood", "form": "fire", "color": Color("5a3a22"), "top_color": Color("ff9a3c"), "solid": true,
		"transparent": false, "emissive": true, "look": "crafted", "light": {"color": Color("ff9a3c"), "energy": 2.0, "range": 12.0},
		"hum": "fire"},
	# Caisse fantôme : un bloc que ce jeu ne connaît pas (gris lilas, cadre,
	# point d'interrogation sur les côtés ; dessus à part, sans le signe, qui y
	# serait vu à l'envers). Solide : un plancher inconnu porte toujours.
	{"key": "unknown", "name": "Bloc inconnu", "color": Color("b9b3c9"), "top_color": Color("b9b3c9"),
		"frame": Color("6d6680"), "mark": "?", "solid": true, "transparent": false, "look": "crafted",
		"unbreakable": true},
	# Pierres de chemin (jalon 9). Socle : pierre claire encadrée.
	{"key": "waystone_foot", "name": "Socle gravé", "sound": "stone", "color": Color("b9b4a8"), "frame": Color("75705f"),
		"solid": true, "transparent": false, "look": "crafted", "unbreakable": true, "aboard": ABOARD_NEVER, "dress_base": true},
	# Endormie : ardoise, spirale éteinte (gris pâle, froid), dessus compris.
	{"key": "waystone_dormant", "name": "Pierre de chemin", "sound": "stone", "color": Color("4d5866"), "frame": Color("2c333c"),
		"mark": "spiral", "mark_color": Color("98a2ad"), "solid": true, "transparent": false, "look": "crafted",
		"unbreakable": true, "aboard": ABOARD_NEVER, "dress": "waystone"},
	# Rallumée : spirale pleine avec ses rayons, turquoise, et dessus turquoise.
	{"key": "waystone_lit", "name": "Pierre de chemin rallumée", "sound": "stone", "color": Color("4d5866"),
		"top_color": WS.WAYSTONE_LIGHT_COLOR, "frame": Color("2c333c"), "mark": "spiral_lit",
		"mark_color": WS.WAYSTONE_LIGHT_COLOR, "solid": true, "transparent": false, "emissive": true, "look": "crafted",
		"unbreakable": true, "aboard": ABOARD_NEVER, "dress": "waystone",
		"light": {"color": WS.WAYSTONE_LIGHT_COLOR, "energy": 1.4, "range": 10.0},
		"beam": {"color": WS.WAYSTONE_LIGHT_COLOR, "size": WS.BEAM_SIZE, "always": false}},
	# Pierre-Mère : cœur noir, spirale éteinte (pierre pâle).
	{"key": "mother_dormant", "name": "Pierre-Mère", "sound": "stone", "color": Color("24262c"), "frame": Color("4a4538"),
		"mark": "spiral", "mark_color": Color("8f8a7c"), "solid": true, "transparent": false, "look": "crafted",
		"unbreakable": true, "aboard": ABOARD_NEVER, "dress": "mother"},
	# Embrasée : spirale pleine et dessus or blanc ; sa lueur se voit aussi le jour.
	{"key": "mother_lit", "name": "Pierre-Mère embrasée", "sound": "stone", "color": Color("24262c"),
		"top_color": WS.MOTHER_LIGHT_COLOR, "frame": Color("4a4538"), "mark": "spiral_lit",
		"mark_color": WS.MOTHER_LIGHT_COLOR, "solid": true, "transparent": false, "emissive": true, "look": "crafted",
		"unbreakable": true, "aboard": ABOARD_NEVER, "dress": "mother",
		"light": {"color": WS.MOTHER_LIGHT_COLOR, "energy": 2.4, "range": 16.0},
		"beam": {"color": WS.MOTHER_LIGHT_COLOR, "size": WS.MOTHER_BEAM_SIZE, "always": true}},
	# Coussin ivoire bordé de lin, piqué en quatre carreaux autour d'un bouton.
	{"key": "feather_cushion", "name": "Coussin de plumes", "sound": "cloth", "form": "cushion", "color": Color("eee3cc"), "frame": Color("bfa678"),
		"solid": true, "transparent": false, "look": "crafted", "cushion": 1.0,
		"inlay": {"pattern": "quilt", "colors": [Color("d3c3a0"), Color("fffaf0"), Color("a88a58")]}},
	# Laine foulée, chaude et grise : brins épars, ourlet cousu au gros fil.
	{"key": "felt", "name": "Feutre", "sound": "cloth", "form": "roll", "color": Color("b5a08a"), "solid": true, "transparent": false,
		"look": "crafted", "cushion": 0.5,
		"inlay": {"pattern": "wool", "colors": [Color("a08b75"), Color("c6b39d"), Color("efe4cf")]}},
	# Éclats de mue de crabe polis, chacun son reflet, sertis dans la pierre
	# (dernière couleur : les joints).
	{"key": "shell_mosaic", "name": "Mosaïque de nacre", "sound": "shell", "form": "tile", "color": Color("d9d0e6"), "solid": true, "transparent": false,
		"look": "crafted",
		"inlay": {"pattern": "tesserae", "colors": [Color("f4ead9"), Color("ecccd2"), Color("c4e0e6"), Color("d6cfea"),
			Color("cfe6d2"), Color("8f9296")]}},
	# Blocs du jalon 11 (ces motifs ne servent qu'aux cubes ; sur le relief,
	# OuvrageMesh en fait un pied de mât et un lit). Toile écrue : trois laizes
	# cousues, sa bande rouge et des bouts de corde. À bord, ce bloc est le
	# pied du mât ; la voile se dresse au-dessus (VoileMesh).
	{"key": "sail", "name": "Voile", "sound": "cloth", "form": "sail", "color": Color("f0e0b8"), "solid": true, "transparent": false,
		"look": "crafted", "aboard": ABOARD_ONLY, "sail": 1, "clear_above": 3,
		"inlay": {"pattern": "sailcloth", "colors": [Color("d8ccae"), Color("a8946c"), Color("b8614a")]}},
	# Lit de planches : le matelas de feuilles, la couverture terre cuite qui
	# retombe, l'ombre dessous ; dessus, la couverture bordée de bois.
	{"key": "bunk", "name": "Couchette", "sound": "cloth", "form": "bunk", "color": Color("b98f5c"), "top_color": Color("b9604a"), "frame": Color("5b3f27"),
		"solid": true, "transparent": false, "look": "crafted", "home": true,
		"inlay": {"pattern": "bedding", "colors": [Color("b9604a"), Color("a9b87c"), Color("5b3f27"), Color("36271b")]}},
	# Une vasque de pierre claire à hauteur de taille, un peu moussue, où flotte une
	# petite barque par lieu relié ; en cubes, une barque peinte sur la pierre, un
	# cadre de mousse. Sa lumière est celle des lampes en tête de mât.
	{"key": "passage_stone", "name": "Pierre de passage", "sound": "stone", "form": "basin", "carved": true, "grain": GRAIN_STONE,
		"color": Color("d2c5ac"), "frame": Color("6d7f4b"), "mark": "passage", "mark_color": Color("7a4a2e"),
		"solid": true, "transparent": false, "look": "crafted", "aboard": ABOARD_NEVER, "passage": true,
		"light": {"color": Color("ffc27a"), "energy": 0.8, "range": 5.0, "height": 0.95}},
]


## Apparences du style mid-poly (jalon 7, clé « look » de DEFS) :
## - naturel : le relief (variations de couleur fortes, biseau sur les côtés) ;
## - feuillage : le naturel, effacé près du joueur (boules de feuillage) ;
## - fabriqué : motif net (planches, briques…), biseau sur chaque face, peu de
##   variations : un mur se lit bloc par bloc ;
## - verre et liquide : leur propre matériau (transparent, eau à facettes).
const LOOK_NATURAL := "natural"
const LOOK_FOLIAGE := "foliage"
const LOOK_CRAFTED := "crafted"
const LOOK_GLASS := "glass"
const LOOK_LIQUID := "liquid"
const LOOKS: Array[String] = [LOOK_NATURAL, LOOK_FOLIAGE, LOOK_CRAFTED, LOOK_GLASS, LOOK_LIQUID]
## Formes d'un bloc qui n'est pas posé (clé « form » de DEFS, MatterMesh). Deux
## blocs qu'un joueur peut avoir n'ont jamais la même (testé) : ils se
## reconnaissent sans leur couleur.
const FORM_BLOCK := "block"
const FORM_ROCK := "rock"
const FORM_CLOD := "clod"
const FORM_TURF := "turf"
const FORM_HEAP := "heap"
const FORM_DROP := "drop"
const FORM_PLANKS := "planks"
const FORM_TOTEM := "totem"
const FORM_LOG := "log"
const FORM_LEAVES := "leaves"
const FORM_LOAF := "loaf"
const FORM_PUDDLE := "puddle"
const FORM_MOSS := "moss"
const FORM_ORE := "ore"
const FORM_BALLS := "balls"
const FORM_BENCH := "bench"
const FORM_PANE := "pane"
const FORM_BRICKS := "bricks"
const FORM_ASHLAR := "ashlar"
const FORM_LANTERN := "lantern"
const FORM_FIRE := "fire"
const FORM_CUSHION := "cushion"
const FORM_ROLL := "roll"
const FORM_TILE := "tile"
const FORM_SAIL := "sail"
const FORM_BUNK := "bunk"
const FORM_BASIN := "basin"
const FORMS: Array[String] = [FORM_BLOCK, FORM_ROCK, FORM_CLOD, FORM_TURF, FORM_HEAP, FORM_DROP, FORM_PLANKS, FORM_TOTEM,
	FORM_LOG, FORM_LEAVES, FORM_LOAF, FORM_PUDDLE, FORM_MOSS, FORM_ORE, FORM_BALLS, FORM_BENCH, FORM_PANE, FORM_BRICKS,
	FORM_ASHLAR, FORM_LANTERN, FORM_FIRE, FORM_CUSHION, FORM_ROLL, FORM_TILE, FORM_SAIL, FORM_BUNK, FORM_BASIN]
## Matières d'un bloc sculpté posé (clé « grain » de DEFS).
const GRAIN_WOOD := "wood"
const GRAIN_STONE := "stone"
const GRAINS: Array[String] = [GRAIN_WOOD, GRAIN_STONE]
## Habillages du style mid-poly (clé « dress » de DEFS, jalon 9) : menhir à
## facettes d'une pierre de chemin, éclats autour de la Pierre-Mère.
const DRESS_WAYSTONE := "waystone"
const DRESS_MOTHER := "mother"
const DRESSES: Array[String] = [DRESS_WAYSTONE, DRESS_MOTHER]

## Matières à l'oreille (clé « sound » de DEFS).
const SOUND_NEUTRAL := "neutral"
const SOUNDS: Array[String] = ["stone", "earth", "grass", "sand", "mud", "moss", "snow", "leaves", "wood", "glass", "cloth",
	"shell", "water", SOUND_NEUTRAL]

## Où un bloc se pose (clé « aboard » de DEFS).
const ABOARD_BOTH := "both"
const ABOARD_ONLY := "only"
const ABOARD_NEVER := "never"
const ABOARD: Array[String] = [ABOARD_BOTH, ABOARD_ONLY, ABOARD_NEVER]


static func is_valid(id: int) -> bool:
	return id >= 0 and id < COUNT


## Bloc montré pour l'id `id` : lui-même s'il est connu, sinon UNKNOWN.
## L'id d'origine reste, lui, dans les sauvegardes (ChunkEdits).
static func shown(id: int) -> int:
	return id if is_valid(id) else UNKNOWN


## Bloc connu désigné par une valeur lue dans une sauvegarde : son id (entier,
## ou nombre entier relu de JSON, format 1) ou sa clé texte (text_key,
## « waystone:stone », format 2). -1 si ce n'est pas un bloc connu de ce jeu
## (id inconnu, pack absent, autre valeur).
static func id_of_saved(v: Variant) -> int:
	if v is int or (v is float and is_finite(v) and v == floorf(v)):
		return int(v) if is_valid(int(v)) else -1
	if v is String or v is StringName:
		return id_of(str(v))
	return -1


## Clé texte du bloc `id` dans les sauvegardes : WS.BASE_NAMESPACE + « key »
## de DEFS (« waystone:stone », « waystone:air », « waystone:unknown »). ""
## pour un id que ce jeu ne connaît pas.
static func text_key(id: int) -> String:
	return WS.BASE_NAMESPACE + DEFS[id]["key"] if is_valid(id) else ""


## Clé texte -> id des blocs de ce jeu, construit une fois (voir id_of).
static var _ids_by_text := {}


## Id du bloc de clé texte `text` (« waystone:stone »), -1 si ce jeu ne le
## connaît pas (bloc d'une version plus récente, d'un pack, ou clé sans
## espace de noms comme « stone »).
static func id_of(text: String) -> int:
	if _ids_by_text.is_empty():
		_ids_by_text = name_table()
	return _ids_by_text.get(text, -1)


## Table des blocs de ce jeu : { clé texte -> id } pour chaque bloc de DEFS
## (écrite dans world.json, voir BlockTable).
static func name_table() -> Dictionary:
	var table := {}
	for id in COUNT:
		table[text_key(id)] = id
	return table


## D'où vient probablement un id inconnu (message au joueur) : une version
## plus récente du jeu (ids réservés au jeu de base) ou un pack absent.
static func unknown_origin(id: int) -> String:
	if id >= 0 and id < WS.BASE_BLOCK_IDS:
		return "d'une version plus récente du jeu"
	return "d'un pack absent"


static func get_def(id: int) -> Dictionary:
	assert(is_valid(id), "Id de bloc inconnu : %d" % id)
	return DEFS[id]


static func get_display_name(id: int) -> String:
	return get_def(id)["name"]


static func is_solid(id: int) -> bool:
	return is_valid(id) and get_def(id)["solid"]


## Forme du bloc dans la main et dans l'interface (une des FORMS).
static func form_of(id: int) -> String:
	return get_def(id).get("form", FORM_BLOCK)


## Apparence du bloc dans le style mid-poly (une des LOOKS).
static func look_of(id: int) -> String:
	return get_def(id).get("look", LOOK_NATURAL)


## Couleur du minerai d'un bloc (pierres dessinées sur ses faces), transparente
## s'il n'en a pas.
static func ore_color(id: int) -> Color:
	return get_def(id).get("speckle", Color.TRANSPARENT)


## Vrai si le bloc brille dans le noir (matériau émissif).
static func is_emissive(id: int) -> bool:
	return is_valid(id) and get_def(id).get("emissive", false)


## Lumière émise par le bloc posé ({color, energy, range}), vide s'il n'éclaire pas.
static func light_of(id: int) -> Dictionary:
	return get_def(id).get("light", {}) if is_valid(id) else {}


## Où est cette lumière dans la case du bloc : au milieu, à la hauteur que dit son
## réglage (« height » de « light »).
static func light_place(id: int) -> Vector3:
	return Vector3(0.5, light_of(id).get("height", 0.5), 0.5)


## Ids des blocs qui éclairent une fois posés (totem, lanterne, feu de camp,
## pierre de passage, pierre de chemin rallumée, Pierre-Mère embrasée). Le relief n'en génère
## jamais : ce sont toujours des blocs posés par des joueurs ou par le
## serveur (pierres de chemin), donc des modifications (ChunkEdits), où on
## les cherche.
static func light_sources() -> Array[int]:
	var out: Array[int] = []
	for id in COUNT:
		if DEFS[id].has("light"):
			out.append(id)
	return out


## Blocs que le joueur peut avoir dans l'inventaire et poser, dans l'ordre
## d'affichage : tous sauf l'air, l'eau, le totem (illimité), le bloc
## inconnu, les pierres de chemin (posées par le serveur seul) et les blocs
## réservés (is_reserved).
const PLACEABLE: Array[int] = [STONE, DIRT, GRASS, SAND, PLANKS, LOG, LEAVES, CLAY, MUD, GLOWMOSS,
	COAL_ORE, SNOW, WORKBENCH, GLASS, BRICKS, CUT_STONE, LANTERN, CAMPFIRE, FEATHER_CUSHION, FELT, SHELL_MOSAIC, BUNK, SAIL,
	PASSAGE_STONE]


static func is_placeable(id: int) -> bool:
	return PLACEABLE.has(id)


## Blocs que l'on pose sans les avoir dans l'inventaire (on en a toujours) :
## le totem, qui fonde une base (jalon 5).
const UNLIMITED: Array[int] = [TOTEM]


static func is_unlimited(id: int) -> bool:
	return UNLIMITED.has(id)


## Vrai si le bloc posé montre l'objet de son icône (réglage « carved »).
static func is_carved(id: int) -> bool:
	return get_def(id).get("carved", false)


## Matière de cet objet (réglage « grain », une des GRAINS) : du bois sauf mention.
static func carved_grain(id: int) -> String:
	return get_def(id).get("grain", GRAIN_WOOD)


## Vrai si le bloc peut se poser à bord d'un radeau, et dans le monde (réglage
## « aboard »). Un bloc inconnu : ni l'un ni l'autre.
static func goes_aboard(id: int) -> bool:
	return is_valid(id) and get_def(id).get("aboard", ABOARD_BOTH) != ABOARD_NEVER


static func goes_ashore(id: int) -> bool:
	return is_valid(id) and get_def(id).get("aboard", ABOARD_BOTH) != ABOARD_ONLY


## Vrai si le pont d'un radeau se prolonge avec ce bloc (réglage « deck »).
static func is_deck(id: int) -> bool:
	return is_valid(id) and get_def(id).get("deck", false)


## Voiles que vaut ce bloc à bord (réglage « sail »), et cases qu'il garde libres
## au-dessus de lui (réglage « clear_above ») ; bloc inconnu : aucune.
static func sails_of(id: int) -> int:
	return get_def(id).get("sail", 0) if is_valid(id) else 0


static func clear_above(id: int) -> int:
	return get_def(id).get("clear_above", 0) if is_valid(id) else 0


## Vrai si ce bloc est un lit (réglage « home » : la couchette).
static func is_home(id: int) -> bool:
	return is_valid(id) and get_def(id).get("home", false)


## Vrai si l'on monte dessus sans y penser (Boots) : ni un meuble ou un feu, dont on
## s'approche pour s'en servir, ni ce qui se casse d'un rien.
static func is_step(id: int) -> bool:
	return not (is_carved(id) or is_home(id) or is_passage(id) or not light_of(id).is_empty())


## Vrai si le bloc est réservé à un jalon à venir (réglage « reserved »). S'il
## y en a dans une sauvegarde, une version plus récente les y a mis : on les
## garde comme un bloc inconnu (Inventory et Hotbar les mettent à part, sans
## les montrer ; ceux qui sont posés ne se cassent pas, is_unbreakable).
static func is_reserved(id: int) -> bool:
	return is_valid(id) and is_reserved_def(get_def(id))


## Pareil pour une définition `def` : la règle ne dépend pas des blocs qu'elle désigne
## aujourd'hui (un jour, aucun).
static func is_reserved_def(def: Dictionary) -> bool:
	return def.get("reserved", false)


## Vrai si ce bloc est une pierre de passage (réglage « passage »).
static func is_passage(id: int) -> bool:
	return is_valid(id) and get_def(id).get("passage", false)


## Ids des pierres de passage : toujours posées, comme les lumières (light_sources).
static func passages() -> Array[int]:
	var out: Array[int] = []
	out.assign(range(COUNT).filter(is_passage))
	return out


## Vrai si le bloc ne se casse pas (réglage « unbreakable ») : le bloc
## inconnu (le casser effacerait son id d'origine, qu'une version plus
## récente ou le pack absent saura de nouveau lire) et les pierres de chemin
## (elles restent à tous) ; et tout bloc réservé (rien ne le rendrait).
static func is_unbreakable(id: int) -> bool:
	return is_valid(id) and (get_def(id).get("unbreakable", false) or is_reserved(id))


## Vrai si on peut casser ce bloc (ni l'air, ni l'eau, ni un bloc incassable).
static func is_breakable(id: int) -> bool:
	return is_solid(id) and not is_unbreakable(id)


## Signe peint sur les côtés du bloc (clé de BlockLibrary.STYLE_MARKS), ""
## s'il n'en a pas, et sa couleur (celle du cadre si « mark_color » manque,
## sinon sa couleur assombrie de WS.MARK_DARKEN). Un id hors de la table (id
## brut d'une sauvegarde : pack absent) n'a pas de signe.
static func mark_of(id: int) -> String:
	return get_def(id).get("mark", "") if is_valid(id) else ""


static func mark_color(id: int) -> Color:
	if not is_valid(id):
		return Color.TRANSPARENT
	var def := get_def(id)
	return def.get("mark_color", def.get("frame", (def["color"] as Color).darkened(WS.MARK_DARKEN)))


## Motif du bloc (réglage « inlay » : {pattern, colors}), {} s'il n'en a pas.
static func inlay_of(id: int) -> Dictionary:
	return get_def(id).get("inlay", {}) if is_valid(id) else {}


## Habillage mid-poly du bloc (une des DRESSES), "" s'il n'en a pas.
static func dress_of(id: int) -> String:
	return get_def(id).get("dress", "") if is_valid(id) else ""


## Blocs qui portent un habillage (réglage « dress »).
static func dressed_blocks() -> Array[int]:
	var out: Array[int] = []
	for id in COUNT:
		if DEFS[id].has("dress"):
			out.append(id)
	return out


## Vrai si le bloc peut porter un habillage (réglage « dress_base » : le
## socle gravé sous une pierre de chemin ou sous le cœur de la Pierre-Mère).
static func is_dress_base(id: int) -> bool:
	return is_valid(id) and get_def(id).get("dress_base", false)


## Hauteur (blocs) couverte par l'habillage `dress`, le bloc habillé compris
## (en haut) : la colonne d'une pierre de chemin (son socle, puis elle), ou
## celle de la Pierre-Mère au-dessus de son socle 3 × 3 (deux socles, puis
## le cœur). 1 pour un habillage inconnu.
static func dress_span(dress: String) -> int:
	match dress:
		DRESS_WAYSTONE:
			return WS.WAYSTONE_HEIGHT
		DRESS_MOTHER:
			return WS.MOTHER_SHAPE[WS.MOTHER_SHAPE.size() - 1].y
	return 1


## Couleur de la pierre de l'habillage `dress` (menhir du style mid-poly,
## cuit une fois par habillage) : celle (« color ») du premier bloc qui le
## porte ; tous ceux qui le portent ont la même (testé). Noir pour un
## habillage qu'aucun bloc ne porte.
static func dress_color(dress: String) -> Color:
	for id in dressed_blocks():
		if dress_of(id) == dress:
			return get_def(id)["color"]
	return Color.BLACK


## Couleur du socle gravé sous les habillages : celle (« color ») du premier
## bloc « dress_base » ; tous ont la même (testé).
static func dress_base_color() -> Color:
	for id in COUNT:
		if is_dress_base(id):
			return get_def(id)["color"]
	return Color.BLACK


## Rayon visible de loin du bloc posé ({color, width, height, always}), vide
## s'il n'en a pas.
static func beam_of(id: int) -> Dictionary:
	return get_def(id).get("beam", {}) if is_valid(id) else {}


## Amorti d'une chute sur ce bloc (réglage `cushion`), de 0 à 1 ; 0 pour un
## id inconnu ou un bloc sans réglage.
static func cushion_of(id: int) -> float:
	if not is_valid(id):
		return 0.0
	return clampf(float(get_def(id).get("cushion", 0.0)), 0.0, 1.0)


## Ce qu'on glane parfois en cassant ce bloc là où la nature l'a mis (réglage
## `glean`) : {item (clé d'objet), per_mille}, {} s'il ne cache rien (id
## inconnu compris).
static func glean_of(id: int) -> Dictionary:
	return get_def(id).get("glean", {}) if is_valid(id) else {}


## Famille d'outil de ce bloc (réglage `family`), "" s'il n'en a pas (id
## inconnu compris).
static func family_of(id: int) -> String:
	return get_def(id).get("family", "") if is_valid(id) else ""


## Blocs de la famille `family`, dans l'ordre des ids (sac, tests).
static func of_family(family: String) -> Array[int]:
	var out: Array[int] = []
	for id in COUNT:
		if not family.is_empty() and family_of(id) == family:
			out.append(id)
	return out


## Matière du bloc à l'oreille (réglage « sound ») : ses pas, sa pose et sa prise sont
## les sons « waystone:step.<matière> », « place. » et « break. » (SoundCatalog).
static func sound_of(id: int) -> String:
	return get_def(id).get("sound", SOUND_NEUTRAL) if is_valid(id) else SOUND_NEUTRAL


## Ce que fait entendre le bloc posé, tout seul (réglage « hum » : « waystone:bed.<…> »),
## "" s'il se tait.
static func hum_of(id: int) -> String:
	return get_def(id).get("hum", "") if is_valid(id) else ""


## Ce que l'on récupère en cassant un bloc. Pour l'instant le bloc lui-même
## (jeu chill : on récupère l'herbe telle quelle pour décorer).
static func drop_of(id: int) -> int:
	return id


## Blocs que l'on peut remplacer en posant (on pose dans l'air ou dans l'eau).
static func is_replaceable(id: int) -> bool:
	return id == AIR or id == WATER
