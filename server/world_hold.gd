class_name WorldHold
extends RefCounted
## Ce jeu tient un monde : aucun autre ne l'ouvre pendant ce temps.
##
## Dans <monde>/.verrou/, une « prise » est un dossier numéroté (prise_12). Créer un
## dossier est la seule chose que les trois systèmes font en un coup et une seule fois :
## de deux jeux qui veulent la même prise, un seul l'a. La prise la plus haute est la
## bonne. On ne défait jamais une prise morte pour prendre sa place : on prend la
## suivante, et un jeu qui se réveille voit un numéro plus haut que le sien (state) avant
## d'écrire quoi que ce soit.
##
## Celui qui tient un monde écoute sur 127.0.0.1 (un fil à lui, port tiré par le système,
## noté dans la fiche de sa prise). Le système ferme ce port dès que le programme meurt,
## même tué net : un monde resté pris par un jeu planté se rouvre tout de suite. Un
## programme figé garde le sien : on ne le prend pas pour mort, c'est au joueur de dire.

## Où en est un monde, vu de l'extérieur : libre (jamais pris, rendu, ou son jeu est
## mort) ; tenu par un jeu qui répond ; son port est pris mais rien n'y répond ; pris sur
## un autre ordinateur ; dossier où l'on ne peut pas écrire.
enum Found { FREE, OPEN_HERE, SILENT, ELSEWHERE, IMPOSSIBLE }
## Où en est ma prise. TAKEN : une autre l'a remplacée, c'est définitif. GONE : ni prise
## ni dossier en vue (disque qui se réveille, dossier déplacé) ; rien ne s'écrit, on
## redemandera, et au bout de WS.HOLD_GONE_MS cela vaut TAKEN.
enum Held { MINE, TAKEN, GONE }

const DIR := ".verrou"
const PREFIX := "prise_"
const NOTE := "fiche.json"
const FORMAT := 1
const HOST := "127.0.0.1"
const POLL_MS := 5
const NOTE_POLL_MS := 20
const ANSWER_MAX := 200

## Ce qu'on attend d'un jeu muet, et le sommeil du témoin entre deux regards (ms) : les
## tests sont plus pressés.
static var patience_ms := WS.HOLD_ANSWER_WAIT_MS
static var tick_ms := WS.HOLD_TICK_MS

## Le dossier tenu. WorldShelf le change quand il déplace le monde.
var dir := ""
## Ma prise, 0 sans elle.
var number := 0
## Pourquoi take n'a rien pris (FREE : elle a pris).
var refusal := Found.FREE
## Vrai si ma prise est perdue parce que le dossier a disparu, et non repris par un autre.
var vanished := false

var _key := ""
var _server: TCPServer
var _thread: Thread
var _stopping := false
var _lost := false
var _gone_since := -1


## Prend le monde `p_dir` : regarder is_held, puis refusal. `force` : le joueur l'a
## confirmé alors que l'autre jeu ne répond pas, ou est sur un autre ordinateur ; un jeu
## qui répond garde toujours le sien.
static func take(p_dir: String, force := false) -> WorldHold:
	var hold := WorldHold.new()
	hold.dir = p_dir
	hold.refusal = hold._take(force)
	if not hold.is_held():
		hold._quiet()
	return hold


## Qui tient le monde `p_dir`, sans le prendre. `patience` (ms) : ce qu'on attend d'un
## jeu qui ne répond pas avant de dire SILENT.
static func look(p_dir: String, patience := patience_ms) -> Found:
	var root := p_dir.path_join(DIR)
	var top := top_of(root)
	return Found.FREE if top == 0 else _examine(root, top, patience)


func is_held() -> bool:
	return number > 0


func _take(force: bool) -> Found:
	var root := dir.path_join(DIR)
	if SafeFile.make_dir(root) != OK:
		return Found.IMPOSSIBLE
	_listen()
	var forced := false
	for i in WS.HOLD_TRIES:
		var top := top_of(root)
		if top > 0:
			var found := _examine(root, top, patience_ms)
			if found == Found.OPEN_HERE or (found != Found.FREE and not force):
				return found
			forced = found != Found.FREE
		var mine := top + 1
		if SafeFile.claim_dir(_claim(root, mine)) != OK:
			if top_of(root) >= mine: # un autre l'a eue
				continue
			return Found.IMPOSSIBLE
		number = mine
		var err := _write_note(false)
		# Une prise plus haute née pendant que l'on écrivait : la nôtre ne vaut rien.
		if top_of(root) > mine:
			_erase(root, mine)
			number = 0
			continue
		if err != OK:
			_erase(root, mine)
			number = 0
			return Found.IMPOSSIBLE
		for old in numbers_of(root):
			if old < mine:
				_erase(root, old)
		if forced: # un jeu figé qui se réveille finit d'écrire son fichier
			OS.delay_msec(WS.HOLD_FORCED_WAIT_MS)
		return Found.FREE
	return Found.IMPOSSIBLE


## Ce jeu tient-il toujours le monde ? Demandé avant chaque fichier écrit. La clé compte
## autant que le numéro : un monde effacé puis refait sous le même nom recommence les
## siens.
func state() -> Held:
	if _lost:
		return Held.TAKEN
	var root := dir.path_join(DIR)
	var top := top_of(root)
	# Une prise dont la fiche ne se lit pas n'en est pas (encore) une.
	var note := _read_note(root, top) if top > 0 else {}
	if top == number and str(note.get("cle", "")) == _key:
		_gone_since = -1
		return Held.MINE
	var now := Time.get_ticks_msec()
	if note.is_empty():
		if _gone_since < 0:
			_gone_since = now
		if now - _gone_since < WS.HOLD_GONE_MS:
			return Held.GONE
		vanished = true
	_lost = true
	return Held.TAKEN


func is_mine() -> bool:
	return state() == Held.MINE


## Rend le monde.
func release() -> void:
	if number > 0 and is_mine():
		_write_note(true)
	_quiet()
	number = 0


## Donne ma prise au dossier `to`, qui n'est encore à personne : il sera le mien dès
## qu'il aura pris sa place.
func lend_to(to: String) -> Error:
	var claim := _claim(to.path_join(DIR), number)
	var err := SafeFile.make_dir(claim)
	if err != OK:
		return err
	var note: Variant = SafeFile.read(_claim(dir.path_join(DIR), number).path_join(NOTE))
	return SafeFile.store(claim.path_join(NOTE), note) if note != null else ERR_FILE_CANT_READ


# --- Les prises -------------------------------------------------------------------------

static func _claim(root: String, n: int) -> String:
	return root.path_join(PREFIX + str(n))


static func numbers_of(root: String) -> Array[int]:
	var out: Array[int] = []
	for name in SafeFile.dirs(root):
		if name.begins_with(PREFIX) and name.trim_prefix(PREFIX).is_valid_int():
			out.append(name.trim_prefix(PREFIX).to_int())
	out.sort()
	return out


static func top_of(root: String) -> int:
	var all := numbers_of(root)
	return 0 if all.is_empty() else all[-1]


static func _erase(root: String, n: int) -> void:
	var claim := _claim(root, n)
	for f: String in [NOTE + SafeFile.TMP, NOTE]:
		if FileAccess.file_exists(claim.path_join(f)):
			SafeFile.remove(claim.path_join(f))
	SafeFile.remove(claim)


## Sans insister : une fiche tenue par un autre programme se relira à la demande suivante.
static func _read_note(root: String, n: int) -> Dictionary:
	var bytes: Variant = SafeFile.read(_claim(root, n).path_join(NOTE), false)
	var data: Variant = SafeFile.parse(bytes) if bytes != null else null
	return data if data is Dictionary else {}


func _write_note(done: bool) -> Error:
	return SafeFile.store_json(_claim(dir.path_join(DIR), number).path_join(NOTE), {"format": FORMAT, "cle": _key,
		"port": _server.get_local_port() if _server != null else 0, "machine": machine(),
		"depuis": Time.get_datetime_string_from_system(true), "libre": done})


## Cet ordinateur, sans rien dire de lui. Windows donne à beaucoup d'ordinateurs le même
## identifiant : son nom les départage.
static func machine() -> String:
	return (OS.get_unique_id() + OS.get_environment("COMPUTERNAME")).sha256_text().left(16)


static func _examine(root: String, n: int, patience: int) -> Found:
	var t0 := Time.get_ticks_msec()
	var note := _read_note(root, n)
	while note.is_empty() and Time.get_ticks_msec() - t0 < mini(patience, WS.HOLD_NOTE_WAIT_MS):
		OS.delay_msec(NOTE_POLL_MS) # prise créée, fiche pas encore écrite
		if top_of(root) != n:
			return Found.FREE # une autre a pris la suite : take recommence
		note = _read_note(root, n)
	if note.is_empty() or SaveData.is_true(note.get("libre")):
		return Found.FREE
	if str(note.get("machine")) != machine():
		return Found.ELSEWHERE
	var port := SaveData.int_of(note.get("port"))
	if port <= 0:
		return Found.SILENT
	# Le port est-il encore pris ? L'essayer répond tout de suite, sur les trois systèmes ;
	# s'y connecter prendrait deux secondes sous Windows quand il est libre.
	var probe := TCPServer.new()
	if probe.listen(port, HOST) == OK:
		probe.stop()
		return Found.FREE
	return _ask(port, str(note.get("cle")), patience)


# --- Demander, répondre -------------------------------------------------------------------

static func _question(key: String) -> String:
	return "WAYSTONE? %s\n" % key


static func _answer(key: String) -> String:
	return "WAYSTONE! %s\n" % (key + "!").sha256_text()


static func _ask(port: int, key: String, patience: int) -> Found:
	var peer := StreamPeerTCP.new()
	if peer.connect_to_host(HOST, port) != OK:
		return Found.FREE
	var t0 := Time.get_ticks_msec()
	var sent := false
	var got := ""
	while Time.get_ticks_msec() - t0 < patience:
		peer.poll()
		match peer.get_status():
			StreamPeerTCP.STATUS_CONNECTED:
				if peer.get_local_port() == port: # connecté à soi-même : personne n'écoutait
					return Found.FREE
				if not sent:
					sent = peer.put_data(_question(key).to_ascii_buffer()) == OK
				var n := peer.get_available_bytes()
				if n > 0:
					got += (peer.get_data(n)[1] as PackedByteArray).get_string_from_ascii()
				if got.contains("\n") or got.length() > ANSWER_MAX: # sinon, un autre programme a repris ce port
					return Found.OPEN_HERE if got == _answer(key) else Found.FREE
			StreamPeerTCP.STATUS_ERROR, StreamPeerTCP.STATUS_NONE:
				return Found.OPEN_HERE if got == _answer(key) else Found.FREE
		OS.delay_msec(POLL_MS)
	return Found.SILENT


func _listen() -> void:
	_key = Crypto.new().generate_random_bytes(16).hex_encode()
	_server = TCPServer.new()
	if _server.listen(0, HOST) != OK:
		_server = null # sans témoin : les autres jeux demanderont avant d'ouvrir
		return
	_thread = Thread.new()
	_thread.start(_keep)


## Le fil du témoin : répond « oui, je tiens ce monde », même quand le jeu charge.
func _keep() -> void:
	var guests: Array = []
	var question := _question(_key)
	while not _stopping:
		while _server.is_connection_available():
			guests.append([_server.take_connection(), Time.get_ticks_msec()])
		for g: Array in guests.duplicate():
			var peer: StreamPeerTCP = g[0]
			peer.poll()
			if peer.get_status() == StreamPeerTCP.STATUS_CONNECTED and peer.get_available_bytes() >= question.length():
				if (peer.get_data(question.length())[1] as PackedByteArray).get_string_from_ascii() == question:
					peer.put_data(_answer(_key).to_ascii_buffer())
				peer.disconnect_from_host()
				guests.erase(g)
			elif peer.get_status() != StreamPeerTCP.STATUS_CONNECTED or Time.get_ticks_msec() - int(g[1]) > WS.HOLD_GUEST_MS:
				guests.erase(g)
		OS.delay_msec(tick_ms)


func _quiet() -> void:
	_stopping = true
	_end(_thread, _server)
	_server = null


static func _end(thread: Thread, server: TCPServer) -> void:
	if thread != null and thread.is_started():
		thread.wait_to_finish()
	if server != null:
		server.stop()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE: # un objet compté qui s'en va n'appelle plus ses propres fonctions
		_stopping = true
		_end(_thread, _server)
