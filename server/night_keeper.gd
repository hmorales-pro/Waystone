class_name NightKeeper
extends RefCounted
## Qui dort, et la nuit qui passe (la règle : core/night_rest.gd). Le serveur ne croit que
## ce qu'il voit : « s'allonger » (WS.REST_EMOTE) ne suffit pas, il faut être dans un vrai
## lit (bed_of).
##
## La nuit passe en un seul pas : l'heure, le carnet, les forces, puis la sauvegarde. Aucun
## temps de jeu ne s'écoule pour le reste (radeaux, bêtes, appétit), et une coupure laisse
## la nuit d'avant ou le matin d'après. Ce qu'on en voit dure quelques secondes, chez
## chacun (SkyController.pass_night).

var server: GameServer
var rest := NightRest.new()
var _rested := {} # clés de ceux à qui l'on a dit ce qu'est un repos de jour
var _told := {} # clés de ceux dont on a annoncé le sommeil aux autres, cette nuit
var _here := {} # joueurs présents au dernier pas (clé -> ServerPlayer)


func _init(p_server: GameServer) -> void:
	server = p_server


## Le lit où `p` est couché (son adresse, core/bed.gd), ou null. Seul endroit du serveur qui
## sait où un lit peut être : à bord du radeau où il est, sinon dans le monde.
func bed_of(p: ServerPlayer) -> Variant:
	if p.emote != WS.REST_EMOTE or p.waits_aboard:
		return null
	var raft := server.vehicles.get_raft(p.raft_id)
	var cell: Variant = raft.shape.bed_under(p.raft_local) if raft != null else Bed.under(p.position, server.world.get_block)
	return [raft.id if raft != null else Bed.ASHORE, cell] if cell != null else null


func step(delta: float) -> void:
	var here := {}
	var lying := {}
	for id: int in server.players:
		var p: ServerPlayer = server.players[id]
		if p.arrived: # le pays se charge encore : il n'est pas là, et ne retient personne
			here[p.key] = p
			lying[p.key] = bed_of(p)
	var passes := rest.step(lying, server.world_time, delta)
	var came: Array = here.keys().filter(func(key: String) -> bool: return not _here.has(key))
	_here = here
	_tell(came)
	if passes:
		pass_night()


## À chacun ce qui le regarde : au dormeur, chaque fois ; aux autres, une fois par dormeur
## et par nuit ; à qui arrive (`came`) pendant que d'autres dorment, et à eux.
func _tell(came: Array) -> void:
	for key: String in rest.turned_away:
		_say(key, NightRest.TAKEN_TEXT % _here[rest.turned_away[key]].nickname)
	if not NightRest.is_night(server.world_time):
		_told.clear()
		for key: String in rest.beds:
			if not _rested.has(key):
				_rested[key] = true
				_say(key, NightRest.DAY_TEXT)
		return
	var news := false
	for key in rest.fell_asleep:
		news = news or not _told.has(key)
		_told[key] = true
		_rested[key] = true # au matin, encore au lit : rien à lui apprendre
	for key: String in _here:
		if key in rest.fell_asleep or news \
				or not came.is_empty() and not rest.beds.is_empty() and (key in came or rest.sleeps(key)):
			var others := _here.keys().filter(func(k: String) -> bool: return k != key)
			var names := func(asleep: bool) -> Array:
				return others.filter(func(k: String) -> bool: return rest.sleeps(k) == asleep) \
					.map(func(k: String) -> String: return _here[k].nickname)
			_say(key, NightRest.line(rest.sleeps(key), names.call(true), names.call(false)))


func _say(key: String, text: String) -> void:
	server.game.receive_message.rpc_id(_here[key].peer_id, text)


## Le matin, tout de suite et pour tous. Le corps : les forces reviennent de ce que ces
## heures auraient rendu à qui les aurait attendues, l'appétit ne bouge pas. Dormir n'est
## ainsi jamais moins bien que veiller, et ne coûte rien.
func pass_night() -> void:
	var before := server.world_time
	var morning := NightRest.morning_after(before)
	server.world_time = morning
	server.vehicles.moor_all() # on se réveille où l'on s'est endormi
	server.journal_keeper.time_changed(before, morning)
	var r := server.rules()
	for id: int in server.players:
		var p: ServerPlayer = server.players[id]
		if r.body_enabled() and p.body != null and p.body.sleep((morning - before) * WS.DAY_LENGTH, r.appetite_enabled()):
			server._send_body(p, Body.CAUSE_REGEN)
	server.save_all()
	print("[Serveur] Tout le monde dort : %s" % DayCycle.clock_text(morning))
	for id: int in server.players:
		server.game.receive_night_passed.rpc_id(id, morning)
