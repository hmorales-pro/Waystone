extends SceneTree
## Un programme qui se ferme pendant que des calculs peu pressés attendent encore leur tour,
## comme le moteur en laisse quand il prépare les matières d'un pays où l'on arrive. Lancé
## par tests/run_tests.gd (_test_close_busy), avec un dossier de données à lui
## (--donnees=nom) ; s'il ne se ferme pas, il est figé.

const DATA_DIR := "waystone-tests"
const TASK_MS := 25


## Avant les autoloads, comme tests/run_tests.gd : jamais le dossier du joueur.
func _init() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--donnees="):
			ProjectSettings.set_setting("application/config/use_custom_user_dir", true)
			ProjectSettings.set_setting("application/config/custom_user_dir_name", DATA_DIR.path_join(arg.get_slice("=", 1).validate_filename()))


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for i in 10:
		await process_frame
	for i in OS.get_processor_count() * 12:
		WorkerThreadPool.add_task(OS.delay_msec.bind(TASK_MS))
	print("FERMETURE : il se ferme")
	quit()
