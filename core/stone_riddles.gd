class_name StoneRiddles
extends RefCounted
## Les énigmes des pierres de chemin (docs/histoire.md) : une pierre à énigme ne
## prend pas d'offrande, elle se rallume par un geste que sa gravure suggère.
## Logique pure : le monde est lu par une fonction case -> id de bloc.
##
## Le chemin de lueur (marais) : la nuit, des mousses luisantes qui se touchent
## (les huit cases autour, un bloc de dénivelé au plus) vont du pied de la
## pierre jusqu'à l'eau.

## Clés gardées dans waystones.json (champ « riddle » d'une pierre). Une clé
## inconnue de ce jeu y reste, et la pierre prend alors son offrande.
const MOSS_PATH := "waystone:riddle.moss_path"
## Le compagnon (forêt) : un daguet moussu nourri suit qui le mène à la pierre.
const DEER_FOLLOWS := "waystone:riddle.deer_follows"
const DEER := "waystone:moss_deer"

## La gravure de chaque énigme (carte de texte, carnet).
const GRAVURES := {
	MOSS_PATH: "L'eau dort, la mousse veille. La nuit, mène-moi sa lueur.",
	DEER_FOLLOWS: "Je n'écoute plus les pas seuls. Amène-moi la forêt.",
}
## Deux indices de plus en plus clairs, à qui revient la lire.
const HINTS := {
	MOSS_PATH: [
		"Plus bas, presque effacé : « De l'eau jusqu'à mon pied, sans un pas dans le noir. »",
		"La nuit, il faudrait des mousses luisantes qui se touchent, du bord de l'eau jusqu'au pied de la pierre.",
	],
	DEER_FOLLOWS: [
		"Plus bas, presque effacé : « Qu'un front couvert de mousse marche derrière toi. »",
		"Un daguet moussu suit qui lui donne des baies : il s'en cache dans les feuillages. Il faudrait venir avec lui jusqu'à la pierre.",
	],
}
const NOT_NIGHT := "Il fait jour : la pierre dort profondément."
## La nuit, une fois tout dit : où en est le chemin de qui n'y arrive pas.
const NO_FOOT := "Aucune lueur n'arrive encore à son pied."
const NO_WATER := "La lueur touche son pied, mais elle se perd avant l'eau."
## Titre de la carte de texte qui montre tout cela.
const CARD_TITLE := "Sur la pierre"
## Ce que la carte dit qu'elle attend.
const WAITS := {MOSS_PATH: "une lueur, la nuit", DEER_FOLLOWS: "un compagnon"}


static func is_known(riddle: String) -> bool:
	return GRAVURES.has(riddle)


## Ce que lit, devant la pierre, qui l'a déjà lue `reads` fois : la gravure, et sous
## elle les indices venus depuis. Celle de la mousse, de jour, attend la nuit ; la nuit,
## tout étant dit, elle dit où le chemin s'arrête (`at_foot` : la lueur est au pied).
static func told(riddle: String, reads: int, night: bool, at_foot := false) -> String:
	var hints: Array = HINTS[riddle]
	var lines: Array = ["« %s »" % GRAVURES[riddle]]
	lines.append_array(hints.slice(0, reads))
	if riddle == MOSS_PATH and not night:
		lines.append(NOT_NIGHT)
	elif riddle == MOSS_PATH and reads >= hints.size():
		lines.append(NO_WATER if at_foot else NO_FOOT)
	return "\n".join(lines)


## Vrai si `text`, venu du serveur, est une gravure (told) : elle se lit sur une carte
## de texte, comme un fragment, pas dans un message.
static func is_told(text: String) -> bool:
	return GRAVURES.values().any(func(g: String) -> bool: return text.begins_with("« %s »" % g))


## Mousses luisantes au pied de la pierre (socle en `stone`).
static func foot_moss(block: Callable, stone: Vector3i) -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	var r := WS.RIDDLE_FOOT_REACH
	for x in range(-r, r + 1):
		for z in range(-r, r + 1):
			for y in range(-WS.RIDDLE_FOOT_BELOW, WS.WAYSTONE_HEIGHT):
				var cell := stone + Vector3i(x, y, z)
				if int(block.call(cell)) == Blocks.GLOWMOSS:
					out.append(cell)
	return out


## Vrai si un chemin de mousse luisante relie le pied de la pierre (socle en
## `stone`) à une eau, sans s'éloigner de plus de WS.RIDDLE_REACH colonnes.
static func moss_path(block: Callable, stone: Vector3i) -> bool:
	var todo := foot_moss(block, stone)
	var seen := {}
	for cell in todo:
		seen[cell] = true
	while not todo.is_empty():
		var at: Vector3i = todo.pop_back()
		if _touches_water(block, at):
			return true
		for x in range(-1, 2):
			for z in range(-1, 2):
				for y in range(-1, 2):
					var next := at + Vector3i(x, y, z)
					if seen.has(next) or maxi(absi(next.x - stone.x), absi(next.z - stone.z)) > WS.RIDDLE_REACH:
						continue
					if int(block.call(next)) == Blocks.GLOWMOSS:
						seen[next] = true
						todo.append(next)
	return false


## Une eau à côté de la mousse, à sa hauteur ou jusqu'à deux blocs plus bas (la
## mousse posée sur la berge).
static func _touches_water(block: Callable, at: Vector3i) -> bool:
	for x in range(-1, 2):
		for z in range(-1, 2):
			for y in range(-2, 1):
				if int(block.call(at + Vector3i(x, y, z))) == Blocks.WATER:
					return true
	return false


## Vrai si un chemin de mousse peut encore se faire : des colonnes où en poser
## (`open` : Vector2i -> bool) mènent du pied de la pierre (sa colonne `stone`) à côté
## d'une colonne d'eau (`water`), à WS.RIDDLE_REACH colonnes au plus. En plan
## seulement : une pente, une falaise se montent mousse après mousse.
static func has_way(open: Callable, water: Callable, stone: Vector2i) -> bool:
	var todo: Array[Vector2i] = []
	var seen := {stone: true}
	var r := WS.RIDDLE_FOOT_REACH
	for x in range(-r, r + 1):
		for z in range(-r, r + 1):
			var c := stone + Vector2i(x, z)
			if not seen.has(c) and open.call(c):
				seen[c] = true
				todo.append(c)
	var i := 0
	while i < todo.size():
		for x in range(-1, 2):
			for z in range(-1, 2):
				var next := todo[i] + Vector2i(x, z)
				if water.call(next):
					return true
				if not seen.has(next) and maxi(absi(next.x - stone.x), absi(next.y - stone.y)) <= WS.RIDDLE_REACH:
					seen[next] = true
					if open.call(next):
						todo.append(next)
		i += 1
	return false
