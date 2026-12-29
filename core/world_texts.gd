class_name WorldTexts
extends RefCounted
## Tout ce que le jeu dit des mondes, de leurs copies et de la corbeille. Des phrases
## simples ; ce qui a échoué dit toujours ce qui n'a pas changé et ce qu'on peut faire.

# --- Un monde qui ne s'ouvre pas ----------------------------------------------------------
const WHY_OPEN_ELSEWHERE := "« %s » est déjà ouvert dans une autre fenêtre du jeu. Quitte-le là-bas, puis reviens ici."
const SILENT := "« %s » est peut-être encore ouvert dans une autre fenêtre du jeu, qui ne répond pas. Si tu la vois, ferme-la et réessaie. Sinon, ouvre-le ici : ce qu'elle n'avait pas enregistré ira dans une copie."
const ELSEWHERE := "La dernière fois, « %s » était ouvert sur un autre ordinateur, et n'y a pas été refermé. Si tu y joues encore, ferme-le là-bas."
const NO_ROOM := "« %s » ne peut pas s'ouvrir : le disque est plein, ou son dossier est protégé. Rien n'a changé."
const UNREADABLE := "« %s » ne s'ouvre plus : sa sauvegarde est abîmée. Rien n'est effacé."
const RETRY := "Réessayer"
const OPEN_ANYWAY := "L'ouvrir quand même"
## Le sac de ce pseudo vient d'un autre ordinateur (GameServer.check_join).
const BAG_ELSEWHERE := "Ce monde connaît déjà « %s », mais pas depuis cet ordinateur. Si c'est toi, reprends son sac. Sinon, choisis un autre pseudo."
const BAG_IS_MINE := "C'est moi, reprendre son sac"
const BAG_UNREADABLE := "Le sac de « %s » ne se lit plus dans ce monde, et aucune copie ne l'avait. Rien n'est effacé : on saura peut-être le réparer. Pour y jouer en attendant, choisis un autre pseudo."
## Ce que dit un travail qui dure, quand il n'a pas mieux à dire.
const A_MOMENT := "Un instant…"

# --- Accueil --------------------------------------------------------------------------------
const WORLDS_BUTTON := "Mes mondes…"
const OTHER_WORLD_BUTTON := "Un autre monde…"
const SEE_WORLD := "Voir ce monde"
const HOME_WAITS := "« %s » t'attend là où tu l'as laissé. %s : %s."
const HOME_MEND := "Un petit morceau est abîmé : le jeu le reprendra de sa copie en l'ouvrant."
const HOME_OPEN_ELSEWHERE := "« %s » est déjà ouvert dans une autre fenêtre du jeu. Quitte-le là-bas pour le reprendre ici, ou choisis un autre monde."

# --- À plusieurs ------------------------------------------------------------------------------
const HOST := "Héberger « %s »"
const HOST_NOTE := "Les autres te rejoignent avec ton adresse IP."
## Un nom trop long pour le bouton : il se lit dessous, en entier.
const HOST_THIS := "Héberger ce monde"
const HOST_NOTE_NAMED := "Ce sera « %s ». " + HOST_NOTE

# --- Liste ------------------------------------------------------------------------------------
const LIST_TITLE := "Mes mondes"
const LIST_TITLE_TOGETHER := "Lequel ouvrir aux autres ?"
const LIST_EMPTY := "Aucun monde ici pour l'instant."
const TRASH_BUTTON := "Corbeille (%d)"
const ROW_MORE := "•••"
const ROW_MORE_TIP := "Le renommer, le dupliquer, changer ses options, revenir en arrière, le mettre à la corbeille"
const ROW_OPEN_ELSEWHERE := "ouvert dans une autre fenêtre"
const ROW_MEND := "un morceau est abîmé : repris de sa copie en l'ouvrant"
const ROW_UNREADABLE := "ne s'ouvre plus"
const TRASHED := "« %s » est à la corbeille."
const NEW_BUTTON := "Commencer ce monde"
const NEW_BUTTON_KNOWN := "Reprendre ce monde"

# --- Fiche ------------------------------------------------------------------------------------
const PLAY := "Reprendre"
const CHOOSE := "Choisir ce monde"
const RENAME := "Renommer"
const DUPLICATE := "Dupliquer"
const GO_BACK := "Revenir en arrière…"
const TRASH := "Mettre à la corbeille"
const BACK := "Retour"
const SHOW_FOLDER := "Montrer son dossier"
# (« jour » et son nombre ne se séparent pas en fin de ligne)
const FACTS := "%s · jour\u00a0%d"
const FACTS_PLAYED := "%s · jour\u00a0%d · dernière partie %s."
const CARD_OPEN_ELSEWHERE := "Il est ouvert dans une autre fenêtre du jeu. Quitte-le là-bas, et tu pourras le reprendre ici."
const CARD_UNREADABLE := "Il ne s'ouvre plus : sa sauvegarde est abîmée, et il n'en a pas de copie. Rien n'est effacé : garde-le, on saura peut-être le réparer."
const COPIES_NONE := "Pas encore de copie : le jeu en fait tout seul quand tu joues."
const COPIES_ONE := "Une copie gardée, faite %s."
const COPIES_MANY := "%d copies gardées, la dernière %s."
const DUPLICATING := "Le double de « %s » se prépare…"
const DUPLICATED := "Voici un double de « %s ». Les deux vivent maintenant chacun de leur côté."
const DUPLICATED_PARTLY := "Voici un double de « %s », sans ce qui n'est pas du jeu dans son dossier."

# --- Options ------------------------------------------------------------------------------------
const OPTIONS_BUTTON := "Ses options…"
const OPTIONS_TITLE := "Ses options"
## Clé d'une option (WorldRules.OPTIONS) -> [son nom, ce qu'elle fait].
const OPTIONS := {
	WS.RULE_GREAT_BEASTS: ["Grandes créatures",
		"Une très grande bête, rare et paisible, à découvrir un jour en chemin. Se change quand on veut."],
	WS.RULE_WAYSTONE_TRAVEL: ["Voyager entre les pierres de chemin",
		"Pour tous ceux qui jouent ici : d'une pierre rallumée à une autre, si on l'a déjà trouvée. Se change quand on veut."],
}
## À la création, sous les règles : la ligne qui les déplie, puis les replie.
const NEW_OPTIONS := "Ses options…"
const NEW_OPTIONS_CLOSE := "Replier ses options"
const OPTION_KEPT := "C'est noté pour la prochaine partie."

# --- Nouveau nom --------------------------------------------------------------------------------
const RENAME_TITLE := "Son nouveau nom"
const RENAME_YES := "Valider"
const RENAME_NO := "Annuler"
const NAME_TAKEN := "Tu as déjà un monde « %s »."
const NAME_BECOMES := "Il s'appellera « %s »."
const NAME_LONGEST := "Un nom fait %d signes au plus."

# --- Copies ---------------------------------------------------------------------------------------
const COPIES_TITLE := "Revenir en arrière"
const COPIES_INTRO := "Le jeu garde tout seul quelques copies de « %s »."
const COPIES_QUESTION := "À quel moment revenir ?"
const COPY_DAY := "jour\u00a0%d"
const COPY_BEFORE_RETURN := "jour\u00a0%d · avant ton retour en arrière"
const COPY_CUT := "jour\u00a0%d · partie interrompue"
const COPY_BEFORE_UPDATE := "jour\u00a0%d · avant la mise à jour du jeu"
const COPY_NEWER := "d'une version plus récente du jeu"
const COPY_UNREADABLE := "ne se lit plus"
const COPY_UNDATED := "à une date inconnue"
const CONFIRM_TITLE := "Revenir en arrière ?"
const CONFIRM_TEXT := "« %s » redevient comme il était %s, au jour\u00a0%d : le pays, ton sac et ton carnet."
const CONFIRM_GUESTS := "Ceux qui y jouent avec toi reviennent au même moment."
const CONFIRM_KEPT := "Ce que tu as fait depuis n'est pas perdu : tu pourras y revenir. Ton Passeur et ses souvenirs ne changent pas."
const CONFIRM_YES := "Y revenir"
const CONFIRM_NO := "Ne rien changer"
const GOING_BACK := "« %s » revient en arrière…"
const WENT_BACK := "Le voilà comme il était %s, au jour\u00a0%d. Ce que tu avais fait depuis est dans ses copies."
const WENT_BACK_BINNED := "Le voilà comme il était %s, au jour\u00a0%d. Ce que tu avais fait depuis est à la corbeille."

# --- Corbeille --------------------------------------------------------------------------------------
const TRASH_TITLE := "Corbeille"
const TRASH_INTRO := "Les mondes mis à la corbeille attendent ici. Rien ne s'efface tout seul."
const TRASH_THROWN := "jeté %s"
const TRASH_COPIES := "ses copies seulement"
const TRASH_COPIES_LAST := "ses copies seulement · la dernière %s"
const TAKE_BACK := "Récupérer"
const TAKING_BACK := "« %s » revient de la corbeille…"
const TAKEN_BACK := "« %s » est de retour."
const TAKEN_BACK_AS := "« %s » est de retour, sous le nom « %s » : tu avais déjà un monde de ce nom."
const EMPTY := "Vider la corbeille…"
const EMPTY_TITLE := "Vider la corbeille ?"
const EMPTY_ONE := "« %s » et ses copies seront effacés pour de bon. Personne ne pourra les retrouver."
const EMPTY_MANY := "%d mondes et leurs copies seront effacés pour de bon : %s. Personne ne pourra les retrouver."
const EMPTY_YES := "Effacer pour de bon"
const EMPTY_NO := "Tout garder"
const EMPTYING := "La corbeille se vide…"
const EMPTIED := "La corbeille est vide."
const EMPTY_LEFT := "« %s » est encore là : un autre programme s'en sert. Le reste est effacé."
const EMPTY_LEFT_MANY := "%s sont encore là : un autre programme s'en sert. Le reste est effacé."
const EMPTY_LEFT_OTHER := "Il reste ici %s, et le reste est effacé. Réessaie dans un instant."
const EMPTIED_BUT := "C'est effacé. Ce qui est encore ici vient d'y arriver."
## Noms cités dans une phrase ; les autres se comptent.
const NAMES_SAID := 4

# --- Un geste qui ne s'est pas fait --------------------------------------------------------
const WHY_DISK_FULL := "Il n'y a pas assez de place sur le disque. Rien n'a changé : fais un peu de place, puis réessaie."
const WHY_IN_USE := "Un autre programme se sert de « %s ». Rien n'a changé : réessaie dans un instant."
const WHY_GONE := "« %s » n'est plus là : il a été déplacé entre-temps."
const WHY_LATER := "Un autre programme se sert de « %s ». Le jeu finira dès qu'il le lâche."
const WHY_NOT_READ := "Ouvre-le d'abord une fois : ses options se liront ensuite."
const WHY_NO_STONES := "Ce monde n'a pas de pierres de chemin."
const WHY_NEWER := "Réglage d'une version plus récente du jeu : gardé tel quel."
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
## La pause, quand partir ferait perdre quelque chose (Hud.ask_leave).
const LEAVE_LOSES := "Si tu pars maintenant, tu risques de perdre ce que tu as fait depuis %s."
const LEAVE_FAILED := "Ton monde n'a pas pu s'enregistrer."
const LEAVE_FAILED_FULL := "Ton monde n'a pas pu s'enregistrer : le disque est plein."
const LEAVE_RETRY := "Réessayer et revenir au menu"
const LEAVE_ANYWAY := "Partir sans enregistrer"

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
		WorldShelf.Why.NOT_READ: return WHY_NOT_READ
		WorldShelf.Why.NO_STONES: return WHY_NO_STONES
		WorldShelf.Why.NEWER: return WHY_NEWER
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


## Ce que dit la pause quand partir ferait perdre ce qui s'est fait depuis `since`
## (« 18 h 05 »).
static func leave_failed(taken: bool, full: bool, world: String, since: String) -> String:
	var what := save_failed(true, full, world) if taken else LEAVE_FAILED_FULL if full else LEAVE_FAILED
	return "%s %s" % [what, LEAVE_LOSES % since]


# --- Les pages du menu ----------------------------------------------------------------------

## Sous le nom d'un monde, dans la liste (`e` : WorldShelf.entry, `open` : un autre jeu le
## tient). Un état se dit à la place de la date.
static func row_note(e: Dictionary, open: bool) -> String:
	if e["state"] == WorldShelf.State.UNREADABLE:
		return ROW_UNREADABLE
	if open:
		return ROW_OPEN_ELSEWHERE
	if e["mend"]:
		return ROW_MEND
	return _joined([WorldDates.row_text(e["played_at"]), e["rules"]])


## La ligne de l'accueil pour un monde prêt.
static func home(e: Dictionary) -> String:
	var said: String = HOME_WAITS % [shown(e["name"]), e["rules"], e["summary"]]
	return said if not e["mend"] else said + "\n" + HOME_MEND


static func facts(e: Dictionary) -> String:
	var at := WorldDates.moment_text(e["played_at"])
	return FACTS % [e["rules"], e["day"]] if at.is_empty() else FACTS_PLAYED % [e["rules"], e["day"], at]


## Les copies que l'on sait lire, sur la fiche.
static func copies_note(all: Array) -> String:
	var copies := all.filter(func(c: Dictionary) -> bool: return c["readable"])
	if copies.is_empty():
		return COPIES_NONE
	var last := when(copies[0])
	return COPIES_ONE % last if copies.size() == 1 else COPIES_MANY % [copies.size(), last]


## Quand une copie a été faite, dans une phrase.
static func when(copy: Dictionary) -> String:
	var at := WorldDates.moment_text(copy["made_at"])
	return at if not at.is_empty() else COPY_UNDATED


## Au bout de la ligne d'une copie.
static func copy_note(c: Dictionary) -> String:
	if c["newer"]:
		return COPY_NEWER
	if not c["readable"]:
		return COPY_UNREADABLE
	match c["why"]:
		WorldBackups.BEFORE_RETURN: return COPY_BEFORE_RETURN % c["day"]
		WorldBackups.CUT: return COPY_CUT % c["day"]
		WorldBackups.VERSION: return COPY_BEFORE_UPDATE % c["day"]
	return COPY_DAY % c["day"]


## Sous le nom d'un monde, dans la corbeille (`e` : WorldShelf.bin).
static func trash_note(e: Dictionary) -> String:
	var at := WorldDates.day_text(e["thrown_at"])
	if e["only_copies"]:
		return TRASH_COPIES if at.is_empty() else TRASH_COPIES_LAST % at
	return _joined([TRASH_THROWN % at if not at.is_empty() else "", e["rules"] if e["known"] else "", COPY_DAY % e["day"] if e["known"] else ""])


static func empty_text(names: Array) -> String:
	return EMPTY_ONE % shown(names[0]) if names.size() == 1 else EMPTY_MANY % [names.size(), _names(names)]


## Ce qui est resté dans la corbeille qu'on vidait (`left`), sur `count` mondes.
static func empty_failed(left: Array, count: int, reason: WorldShelf.Why) -> String:
	if left.size() >= count:
		return why(reason, left[0])
	if reason != WorldShelf.Why.IN_USE:
		return EMPTY_LEFT_OTHER % _names(left)
	return EMPTY_LEFT % shown(left[0]) if left.size() == 1 else EMPTY_LEFT_MANY % _names(left)


static func _names(names: Array) -> String:
	var said := names.slice(0, NAMES_SAID).map(func(n: String) -> String: return "« %s »" % shown(n))
	if names.size() == 1:
		return said[0]
	var last := "%d autres" % (names.size() - said.size()) if names.size() > said.size() else str(said.pop_back())
	return "%s et %s" % [", ".join(said), last]


static func _joined(parts: Array) -> String:
	return " · ".join(parts.filter(func(p: String) -> bool: return not p.is_empty()))


static func capital(t: String) -> String:
	return t.left(1).to_upper() + t.substr(1)
