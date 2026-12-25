class_name WorldGuard
extends RefCounted
## Garde un monde tant qu'il est ouvert : le tient (WorldHold), le relit et le raccommode
## à l'ouverture (WorldMend), en fait des copies de secours (WorldBackups) et, repris par
## un autre jeu, n'y écrit plus rien. GameServer l'appelle à l'ouverture, à chaque image,
## avant et après chaque sauvegarde, et en partant. Les mondes des outils et des tests
## (« __… ») n'en ont pas.
##
## Les copies se font dans un fil, d'un instantané du reflet (WorldSave.mirror) ; tout le
## reste, sur le fil du jeu.

var world_name := ""
## Le contenu du monde relu à l'ouverture, qui devient WorldSave.mirror.
var files := {}
var hold: WorldHold
## Ce que l'ouverture a raccommodé, et ce qui est perdu (WorldMend.mend).
var mended := {"repaired": {}, "lost": []}

## La dernière fois que tout était sur le disque (secondes, temps universel) : à
## l'ouverture, puis à chaque sauvegarde réussie.
var saved_at := 0

var _server: GameServer
var _save: WorldSave
var _new := false
## Dossier des copies, "" tant qu'il n'a pas pu être noté.
var _folder := ""
## Ce que l'ouverture n'a pas pu lire (WorldBackups.read_all) : dans aucune copie.
var _left_out := []
var _thread: Thread
var _played := 0.0
var _landed := false
var _since_check := 0.0
## Repris par un autre jeu : la partie est gardée dans une copie ; son dossier a disparu.
var _cut_kept := false
var _moved := false
var _failing := false
var _told_at := 0
var _copy_failure_told := false
var _mended_told := false


func _init(server: GameServer) -> void:
	_server = server


## Le gardien de ce monde, null s'il n'en a pas.
static func for_world(server: GameServer, p_world_name: String) -> WorldGuard:
	return null if p_world_name.begins_with(WS.TOOL_WORLD_PREFIX) else WorldGuard.new(server)


# --- Ouvrir, fermer ---------------------------------------------------------------------

## Prend le monde et le prépare. Rend "" : il peut se charger (WorldSave.load_or_create) ;
## sinon pourquoi, en clair. `must_exist` : le joueur a choisi un monde qui existe, pas
## question d'en créer un autre à sa place. `force` : voir WorldHold.take.
func open(p_world_name: String, must_exist := false, force := false) -> String:
	world_name = p_world_name
	var dir := WorldSave.world_dir(world_name)
	if must_exist and WorldShelf.is_shell(dir):
		return WorldTexts.why(WorldShelf.Why.GONE, world_name)
	var taken := WorldHold.take(dir, force)
	if not taken.is_held():
		return WorldTexts.refusal(taken.refusal, world_name)
	hold = taken
	saved_at = int(Time.get_unix_time_from_system())
	_new = WorldShelf.is_shell(dir) # regardé une fois pris : un autre jeu a pu y passer
	var refusal := _clear(dir) if _new else _look_over(dir)
	if not refusal.is_empty():
		close(false)
	return refusal


## Un monde neuf ne garde rien d'un dossier resté vide (WorldShelf.is_shell) : ni une
## création coupée, ni les copies d'un autre monde du même nom.
func _clear(dir: String) -> String:
	var errors := Array(SafeFile.dirs(dir)).filter(func(d: String) -> bool: return d != WorldHold.DIR) \
		.map(func(d: String) -> Error: return SafeFile.erase_tree(dir.path_join(d))) \
		+ Array(SafeFile.files(dir)).map(func(f: String) -> Error: return SafeFile.remove(dir.path_join(f)))
	return "" if errors.all(func(err: Error) -> bool: return err == OK) else WorldTexts.NO_ROOM % WorldTexts.shown(world_name)


func _look_over(dir: String) -> String:
	var read: Variant = WorldBackups.read_all(dir, _left_out)
	if read == null:
		return WorldTexts.WHY_IN_USE % WorldTexts.shown(world_name)
	files = read
	mended = WorldMend.mend(dir, files, WorldBackups.known_folder(dir, files))
	if mended["lost"].has(WorldSave.WORLD_FILE):
		return WorldTexts.UNREADABLE % WorldTexts.shown(world_name)
	var bare := not FileAccess.file_exists(dir.path_join(WorldBackups.LINK)) # d'un jeu qui ne faisait pas de copies
	_folder = WorldBackups.own_folder(dir, files)
	# Avant toute écriture. Celle d'avant une nouvelle version du jeu est attendue : ce
	# jeu-ci va peut-être écrire ce que l'ancien ne saurait plus lire. La première d'un double
	# l'est aussi, mais elle ne se dit pas « d'avant la mise à jour ».
	var first := WorldBackups.is_first_of_version(_folder)
	var updated := first and (bare or WorldBackups.entries(_folder).any(func(e: Dictionary) -> bool: return e["state"] == OK))
	_copy(files, WorldBackups.VERSION if updated else WorldBackups.OPENED)
	while first and _thread != null and _thread.is_alive():
		OS.delay_msec(WS.HOLD_TICK_MS)
	return ""


## Ce que le monde chargé doit savoir avant d'écrire quoi que ce soit.
func watch(save: WorldSave) -> void:
	_save = save
	save.hold = hold
	save.mirror = files
	if files.has(WorldSave.WORLD_FILE):
		save.world_prints[SafeFile.print_of(files[WorldSave.WORLD_FILE])] = true


## Rend le monde. Ce qui n'a pas pu s'y écrire est gardé dans une copie, sauf si la partie
## n'a pas commencé (`played` faux). Sans effet la seconde fois.
func close(played := true) -> void:
	if hold == null:
		return
	_reap(true)
	if played and _save != null and not _cut_kept and (_save.dry or not _save.unwritten.is_empty()):
		_keep_cut()
	elif played and _new and not _folder.is_empty() and not _save.dry and WorldBackups.entries(_folder).size() <= 1:
		# La première partie de ce monde a été courte : une copie de ce qu'on y a fait.
		_copy_failure_told = true # il n'y a plus d'écran où le dire
		_copy(_save.mirror, WorldBackups.PLAYED)
		_reap(true)
	if _new and WorldShelf.is_shell(hold.dir): # il n'a pas pu naître
		SafeFile.erase_tree(hold.dir)
	hold.release()
	hold = null


# --- Pendant la partie ------------------------------------------------------------------

func tick(delta: float) -> void:
	if hold == null or _save == null:
		return
	_played += delta
	_since_check += delta
	_reap()
	if not _mended_told:
		_mended_told = true
		if not mended["repaired"].is_empty() or not mended["lost"].is_empty():
			_server.mended.emit(mended)
	if _since_check >= WS.HOLD_CHECK_INTERVAL:
		_since_check = 0.0
		if not _save.dry and _is_taken():
			_server.save_all()


## Avant une sauvegarde. Un monde repris par un autre jeu ne reçoit plus rien : la
## sauvegarde se fait alors dans le seul reflet.
func before_save() -> void:
	if hold != null and not _save.dry and _is_taken():
		_save.dry = true


## Après une sauvegarde, dont `err` est la première erreur. Rend ce qu'il en est vraiment.
func after_save(err: Error) -> Error:
	if hold == null:
		return err
	if not _save.dry and err != OK and _is_taken(): # repris pendant qu'elle se faisait
		_save.dry = true
		return _server.save_all()
	if _save.dry:
		if not _cut_kept:
			err = _keep_cut()
			if err == OK:
				_server.world_taken.emit(_moved)
			else:
				_tell_failure(err, true)
		return OK if _cut_kept else err
	if err != OK:
		if hold.state() == WorldHold.Held.MINE: # sinon, on saura bientôt ce qu'il est devenu
			_tell_failure(err, false)
		return err
	saved_at = int(Time.get_unix_time_from_system())
	if _failing:
		_failing = false
		_server.save_back.emit()
	if not _landed and _played >= WS.BACKUP_LANDED_AFTER:
		_landed = true
		WorldShelf.live_in(world_name)
	# Un monde neuf a ses copies, et la première, dès qu'il vit : une demi-heure sans elle,
	# une partie interrompue ou un fichier abîmé n'auraient rien à quoi revenir.
	var unborn := _folder.is_empty() and _thread == null
	if unborn:
		_folder = WorldBackups.own_folder(hold.dir, _save.mirror)
	if (_played >= WS.BACKUP_INTERVAL or (unborn and not _folder.is_empty())) and _thread == null:
		_played = 0.0
		_copy(_save.mirror.duplicate(), WorldBackups.PLAYED)
	return OK


func _tell_failure(err: Error, taken: bool) -> void:
	var now := Time.get_ticks_msec()
	if _failing and now - _told_at < WS.SAVE_FAILED_REMINDER * 1000.0:
		return
	_failing = true
	_told_at = now
	_server.save_failed.emit(err, taken)


## Repris par un autre jeu : plus rien ne s'écrit dans le monde.
func is_taken() -> bool:
	return _save != null and _save.dry


## Vrai si le monde n'est plus à ce jeu : une autre prise, ou plus de dossier ; ou un
## world.json que ce jeu n'a pas écrit, parce qu'une version sans verrou l'a ouvert. Un
## fichier absent ou tenu par un autre programme ne dit rien.
func _is_taken() -> bool:
	match hold.state():
		WorldHold.Held.TAKEN:
			_moved = hold.vanished
			return true
		WorldHold.Held.GONE:
			return false
	for i in WS.HOLD_DOUBT_READS:
		if i > 0:
			OS.delay_msec(WS.HOLD_DOUBT_MS)
		var there: Variant = SafeFile.read(hold.dir.path_join(WorldSave.WORLD_FILE), false)
		if there == null or _save.world_prints.has(SafeFile.print_of(there)):
			return false
	return true


# --- Copies ---------------------------------------------------------------------------------

func _copy(content: Dictionary, why: String) -> void:
	_thread = Thread.new()
	_thread.start(WorldBackups.keep.bind(_folder, content.duplicate(), world_name, why, _left_out.duplicate()), Thread.PRIORITY_LOW)


## La copie en cours, si elle est finie (`wait` : attend qu'elle le soit). Manquée, on
## joue quand même ; c'est dit une fois.
func _reap(wait := false) -> void:
	if _thread == null or (not wait and _thread.is_alive()):
		return
	var made: Dictionary = _thread.wait_to_finish()
	_thread = null
	if made["err"] != OK and not _copy_failure_told:
		_copy_failure_told = true
		_server.backup_failed.emit(WorldShelf.why_of(made["err"]) == WorldShelf.Why.DISK_FULL)


## Tout ce que ce jeu sait du monde, dans une copie : le monde lui-même n'est plus à lui,
## ou ne prend plus rien. Sans garder de place : c'est le seul exemplaire.
func _keep_cut() -> Error:
	_reap(true)
	if _folder.is_empty():
		_folder = WorldShelf.once(world_name)
	var made := WorldBackups.keep(_folder, _save.mirror, world_name, WorldBackups.CUT, _left_out, 0)
	_cut_kept = made["err"] == OK
	return made["err"]
