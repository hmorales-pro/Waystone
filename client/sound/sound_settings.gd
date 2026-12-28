class_name SoundSettings
extends RefCounted
## Volumes du joueur, gardés dans son profil (`[options] son_*`), et ce qui sort des
## haut-parleurs. Affichage seul : rien n'en part vers le serveur.

enum Mode { OUI, NON, JOURNAL }

const PREFIX := "son_"
const VOLUMES := {"general": 80, "effets": 100, "ambiance": 80, "betes": 80, "pierres": 90, "interface": 60}
const SWITCHES := {"muet": false, "mono": false, "arriere_plan": false}
const ARG := "--son="

static var _mode := -1
static var _values := {}


## `--son=oui|non|journal`. Sans l'option : du son dans le jeu ; dans un script (-s) ou
## sans écran, un journal de ce qui se serait entendu, sans rien calculer.
static func mode() -> Mode:
	if _mode < 0:
		_mode = Mode.OUI if ImageSettings.active() else Mode.JOURNAL
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with(ARG):
				_mode = _mode_of(arg.trim_prefix(ARG), _mode as Mode)
	return _mode as Mode


static func _mode_of(text: String, fallback: Mode) -> Mode:
	match text:
		"oui": return Mode.OUI
		"non": return Mode.NON
		"journal": return Mode.JOURNAL
	push_warning("--son=%s : oui, non ou journal" % text)
	return fallback


static func is_on() -> bool:
	return mode() == Mode.OUI


static func default_of(key: String) -> Variant:
	return VOLUMES.get(key, SWITCHES.get(key))


static func value(key: String) -> Variant:
	if not _values.has(key):
		_values[key] = clean(key, ImageSettings.profile().get_option(PREFIX + key, default_of(key)))
	return _values[key]


## Une valeur lue du profil, ramenée à ce qu'elle peut être.
static func clean(key: String, v: Variant) -> Variant:
	if VOLUMES.has(key):
		return clampi(roundi(v), 0, 100) if (v is int or v is float) and is_finite(v) else VOLUMES[key]
	return v if v is bool else SWITCHES.get(key)


## Change un réglage et l'applique ; `keep` : l'écrit dans le profil (au relâchement
## d'une glissière, pas à chaque point).
static func set_value(key: String, v: Variant, keep := true) -> void:
	_values[key] = clean(key, v)
	SoundMixer.apply()
	if keep:
		ImageSettings.profile().set_option(PREFIX + key, _values[key])


## Force d'un volume de 0 à 100 : au carré, la moitié de la glissière est la moitié à
## l'oreille.
static func gain(volume: int) -> float:
	var v := volume / 100.0
	return v * v


## Oublie ce qui a été lu (tests, changement de profil).
static func forget() -> void:
	_values.clear()
