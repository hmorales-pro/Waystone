class_name WorldDates
extends RefCounted
## Quand on a joué à un monde, ou quand une copie en a été faite, en clair :
## « aujourd'hui », « hier », « il y a 3 jours », puis la date. Les dates des
## sauvegardes sont en temps universel (world.json, last_played_at) ; on les lit à
## l'heure de l'ordinateur. Fonctions pures : `now` (secondes, temps universel) et
## `bias` (minutes d'avance de l'ordinateur) sont donnés.

const MONTHS: Array[String] = ["janvier", "février", "mars", "avril", "mai", "juin", "juillet", "août", "septembre", "octobre", "novembre", "décembre"]
const TODAY := "aujourd'hui"
const YESTERDAY := "hier"
## Au-delà, on donne la date.
const DAYS_COUNTED := 6
const DAY := 86400
## Une heure ne se coupe pas en fin de ligne.
const TIED := "\u00a0"
const DATE_LENGTH := 19 # « 2026-12-25T09:07:00 »


static func now() -> int:
	return int(Time.get_unix_time_from_system())


static func bias() -> int:
	return int(Time.get_time_zone_from_system()["bias"])


## Secondes (temps universel) d'une date de sauvegarde, -1 si elle ne se lit pas.
static func seconds(utc: String) -> int:
	var re := RegEx.create_from_string("^\\d{4}-(0[1-9]|1[0-2])-(0[1-9]|[12]\\d|3[01])[T ]([01]\\d|2[0-3]):[0-5]\\d:[0-5]\\d")
	return Time.get_unix_time_from_datetime_string(utc.left(DATE_LENGTH)) if re.search(utc) != null else -1


## Le jour, "" si la date ne se lit pas. Une date à venir (horloge de l'ordinateur
## reculée) se dit telle quelle, avec son année si ce n'est pas la même.
static func day_text(utc: String, p_now := now(), p_bias := bias()) -> String:
	var at := seconds(utc)
	if at < 0:
		return ""
	var then := at + p_bias * 60
	var here := p_now + p_bias * 60
	var days := floori(float(here) / DAY) - floori(float(then) / DAY)
	if days == 0:
		return TODAY
	if days == 1:
		return YESTERDAY
	if days > 1 and days <= DAYS_COUNTED:
		return "il y a %d jours" % days
	var d := Time.get_date_dict_from_unix_time(then)
	var text := "le %s %s" % ["1er" if d["day"] == 1 else str(d["day"]), MONTHS[d["month"] - 1]]
	return text if d["year"] == Time.get_date_dict_from_unix_time(here)["year"] else "%s %d" % [text, d["year"]]


## Dans la liste : l'heure aussi quand c'est tout frais, pour deux mondes du même jour.
static func row_text(utc: String, p_now := now(), p_bias := bias()) -> String:
	var day := day_text(utc, p_now, p_bias)
	return moment_text(utc, p_now, p_bias) if day in [TODAY, YESTERDAY] else day


## Le jour et l'heure : « hier à 21 h 14 », « il y a 3 jours, à 10 h 02 ».
static func moment_text(utc: String, p_now := now(), p_bias := bias()) -> String:
	var day := day_text(utc, p_now, p_bias)
	if day.is_empty():
		return ""
	return "%s%s à %s" % [day, "," if day.begins_with("il y a") else "", hour_text(seconds(utc), p_bias)]


## L'heure de l'ordinateur à `at` (secondes, temps universel) : « 21 h 14 ».
static func hour_text(at: int, p_bias := bias()) -> String:
	var t := Time.get_time_dict_from_unix_time(at + p_bias * 60)
	return "%d%sh%s%02d" % [t["hour"], TIED, TIED, t["minute"]]
