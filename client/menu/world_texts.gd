class_name WorldTexts
extends RefCounted
## Tout ce que le jeu dit des mondes, de leurs copies et de la corbeille. Des phrases
## simples ; ce qui a échoué dit toujours ce qui n'a pas changé et ce qu'on peut faire.

# --- Un monde qui ne s'ouvre pas ----------------------------------------------------------
const WHY_OPEN_ELSEWHERE := "« %s » est déjà ouvert dans une autre fenêtre du jeu. Quitte-le là-bas, puis reviens ici."
const SILENT := "« %s » est peut-être encore ouvert dans une autre fenêtre du jeu, qui ne répond pas. Si tu la vois, ferme-la et réessaie."
const ELSEWHERE := "La dernière fois, « %s » était ouvert sur un autre ordinateur, et n'y a pas été refermé. Si tu y joues encore, ferme-le là-bas."
const NO_ROOM := "« %s » ne peut pas s'ouvrir : le disque est plein, ou son dossier est protégé. Rien n'a changé."
const UNREADABLE := "« %s » ne s'ouvre plus : sa sauvegarde est abîmée. Rien n'est effacé."

# --- Un geste qui ne s'est pas fait --------------------------------------------------------
const WHY_DISK_FULL := "Il n'y a pas assez de place sur le disque. Rien n'a changé : fais un peu de place, puis réessaie."
const WHY_IN_USE := "Un autre programme se sert de « %s ». Rien n'a changé : réessaie dans un instant."
const WHY_GONE := "« %s » n'est plus là : il a été déplacé entre-temps."
const WHY_LATER := "Un autre programme se sert de « %s ». Le jeu finira dès qu'il le lâche."
const WHY_OTHER := "Ça n'a pas marché, et rien n'a changé. Réessaie dans un instant."

# --- En jeu ---------------------------------------------------------------------------------
const MENDED_LAND := "Un petit morceau de « %s » ne se lisait plus. Le jeu l'a repris de la copie %s."
const MENDED_BAG := "Ton sac et ton carnet ne se lisaient plus. Le jeu les a repris de la copie %s."
const LOST_LAND := "Un petit morceau de « %s » ne se lit plus, et aucune copie ne l'avait : le pays y est comme au premier jour."
const LOST_OTHER := "Un petit morceau de « %s » ne se lit plus, et aucune copie ne l'avait. Rien n'est effacé."
const TAKEN_OVER := "« %s » a été repris dans une autre fenêtre du jeu. Pour ne rien mélanger, celle-ci s'est arrêtée. Ce que tu y avais fait est gardé dans une copie."
const MOVED := "Le dossier de « %s » n'est plus à sa place. Ce que tu y as fait est gardé dans une copie."
const TAKEN_OVER_UNSAVED := "« %s » a été repris ailleurs, et ce que tu as fait ici n'a pas encore pu être gardé. Le jeu réessaie tout seul."
const TAKEN_OVER_FULL := "« %s » a été repris ailleurs, et ce que tu as fait ici n'a pas encore pu être gardé : le disque est plein. Fais un peu de place, le jeu réessaie tout seul."
const COPY_FAILED_FULL := "Pas de copie de secours cette fois : le disque est presque plein. Ton monde, lui, est bien enregistré."
const COPY_FAILED := "La copie de secours n'a pas pu se faire. Ton monde, lui, est bien enregistré."
const SAVE_FAILED_FULL := "Ton monde ne s'enregistre plus : le disque est plein. Fais un peu de place, le jeu réessaie tout seul."
const SAVE_FAILED := "Ton monde n'a pas pu s'enregistrer. Le jeu réessaie tout seul."
const SAVE_BACK := "C'est arrangé : ton monde s'enregistre de nouveau."

## Un nom très long, dans une phrase, s'arrête là.
const NAME_SHOWN := 36


## Le nom d'un monde tel qu'une phrase le dit.
static func shown(world: String) -> String:
	return world if world.length() <= NAME_SHOWN else world.left(NAME_SHOWN - 1).strip_edges() + "…"


## Pourquoi ce monde ne s'ouvre pas ici.
static func refusal(found: WorldHold.Found, world: String) -> String:
	match found:
		WorldHold.Found.OPEN_HERE: return WHY_OPEN_ELSEWHERE % shown(world)
		WorldHold.Found.SILENT: return SILENT % shown(world)
		WorldHold.Found.ELSEWHERE: return ELSEWHERE % shown(world)
	return NO_ROOM % shown(world)


## Pourquoi un geste de WorldShelf ne s'est pas fait.
static func why(reason: WorldShelf.Why, world: String) -> String:
	match reason:
		WorldShelf.Why.NONE: return ""
		WorldShelf.Why.OPEN_ELSEWHERE: return WHY_OPEN_ELSEWHERE % shown(world)
		WorldShelf.Why.SILENT: return SILENT % shown(world)
		WorldShelf.Why.ELSEWHERE: return ELSEWHERE % shown(world)
		WorldShelf.Why.DISK_FULL: return WHY_DISK_FULL
		WorldShelf.Why.IN_USE: return WHY_IN_USE % shown(world)
		WorldShelf.Why.GONE: return WHY_GONE % shown(world)
		WorldShelf.Why.LATER: return WHY_LATER % shown(world)
	return WHY_OTHER


## Ce que l'ouverture a raccommodé (WorldMend.mend) : une phrase, "" s'il n'y a rien à en
## dire. Le sac d'abord ; `me` : le fichier du joueur qui lit.
static func mended(report: Dictionary, world: String, me: String, now := WorldDates.now(), bias := WorldDates.bias()) -> String:
	var repaired: Dictionary = report["repaired"]
	for rel: String in [me, WorldSave.WORLD_FILE] + repaired.keys():
		if repaired.has(rel):
			var when := of(WorldDates.moment_text(str(repaired[rel].get("quand", "")), now, bias))
			return MENDED_BAG % when if rel == me else MENDED_LAND % [shown(world), when]
	var lost: Array = report["lost"]
	if lost.is_empty():
		return ""
	return (LOST_LAND if str(lost[0]).begins_with(WorldSave.CHUNKS + "/") else LOST_OTHER) % shown(world)


## « la copie … » : « d'hier à 21 h 14 », « du 3 décembre à 9 h 05 ».
static func of(moment: String) -> String:
	if moment.is_empty():
		return "de secours"
	return "du " + moment.trim_prefix("le ") if moment.begins_with("le ") else "d'" + moment


static func save_failed(taken: bool, full: bool, world: String) -> String:
	if taken:
		return (TAKEN_OVER_FULL if full else TAKEN_OVER_UNSAVED) % shown(world)
	return SAVE_FAILED_FULL if full else SAVE_FAILED
