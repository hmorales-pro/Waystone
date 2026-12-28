extends SceneTree
## Le jeu lancé pour la première fois, dans un programme à part : ses sons se calculent pour de
## vrai, et il se ferme pendant ce temps. Lancé par tests/sound_tests.gd (_test_launch), avec un
## dossier de données à lui (--donnees=nom) ; code 0 : tout est bon.

const DATA_DIR := "waystone-tests"
const PATIENCE_MS := 20000
const TASK_MS := 3000 # bien moins que le calcul des sons

var _failures := 0


## Avant les autoloads, comme tests/run_tests.gd : jamais le dossier du joueur.
func _init() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--donnees="):
			ProjectSettings.set_setting("application/config/use_custom_user_dir", true)
			ProjectSettings.set_setting("application/config/custom_user_dir_name", DATA_DIR.path_join(arg.get_slice("=", 1).validate_filename()))


func _initialize() -> void:
	_run.call_deferred()


func _check(good: bool, what: String) -> void:
	if not good:
		_failures += 1
		print("SONS : ÉCHEC ", what)


func _until(what: Callable, ms := PATIENCE_MS) -> bool:
	var start := Time.get_ticks_msec()
	while not what.call():
		if Time.get_ticks_msec() - start >= ms:
			return false
		await process_frame
	return true


## Vrai si toutes les variantes de ce son sont prêtes.
static func _is_there(key: String) -> bool:
	return (SoundBank._streams.get(key, [null]) as Array).all(func(s: Variant) -> bool: return s != null)


func _run() -> void:
	if not OS.get_user_data_dir().contains(DATA_DIR):
		printerr("--donnees=nom manque")
		quit(1)
		return
	var click := SoundCatalog.PREFIX + "ui.click"
	var other := SoundCatalog.PREFIX + "ui.open"
	var menu := SoundField.new()
	root.add_child(menu)
	_check(await _until(func() -> bool: return _is_there(click) and _is_there(other)), "les premiers sons sont prêts")
	# Un travail ordinaire du jeu (un carré du relief, une icône) n'attend pas les sons.
	var done := []
	var task := WorkerThreadPool.add_task(func() -> void: done.append(true))
	_check(await _until(func() -> bool: return not done.is_empty(), TASK_MS) and not SoundBank.is_ready(), "un travail du jeu passe pendant le calcul")
	if not done.is_empty():
		WorkerThreadPool.wait_for_task_completion(task)
	# La fenêtre passe derrière ; la partie s'arrête, on revient devant, au menu.
	_check(menu.play_flat(click) and not AudioServer.is_bus_mute(0), "un clic s'entend")
	root.propagate_notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	_check(AudioServer.is_bus_mute(0), "derrière une autre fenêtre : silence")
	root.remove_child(menu)
	_check(not menu.play_flat(other), "une scène qui s'en va ne joue plus rien")
	menu.free()
	root.add_child(SoundField.new())
	root.propagate_notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	_check(not AudioServer.is_bus_mute(0), "revenue devant, l'ancienne scène partie : le son revient")
	_check(not SoundBank.is_ready(), "le calcul n'est pas fini")
	print("SONS : il se ferme")
	quit(1 if _failures > 0 else 0)
