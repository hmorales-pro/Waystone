class_name Prechauffe
extends Node3D
## Un exemplaire de ce qui n'est pas encore à l'écran à l'arrivée (cabane, feu,
## vitre, feuilles posées, arbre qu'on coupe et ses copeaux, Passeur de dos et ce qu'il tient, bête, rochers des
## filons, repère de visée, voile d'un radeau, barque d'une pierre de passage, dragon,
## lumière d'une lanterne), dessiné quelques images derrière le voile
## (ArrivalVeil) : la carte graphique prépare ses programmes là, plutôt qu'à la
## première planche posée. Affichage seul, effacé avant que le voile se lève ;
## rien n'entre dans le monde.

const COTE := 4 # blocs : côté de la cabane
const TOUJOURS := 4096.0 # blocs : dessiné même derrière l'œil

var _tache := -1
var _carre: ReliefMesh
var _relief: ReliefView
var _foret: ForetView
var _joueur: Player


static func poser(relief: ReliefView, foret: ForetView, joueur: Player) -> Prechauffe:
	var p := Prechauffe.new()
	p.name = "Prechauffe"
	p._relief = relief
	p._foret = foret
	p._joueur = joueur
	return p


func _ready() -> void:
	var k := ReliefView.key_of(floori(_joueur.global_position.x), floori(_joueur.global_position.z))
	var shape := _relief.world.shape
	var job := ReliefMesh.new()
	_carre = job
	_tache = WorkerThreadPool.add_task(func() -> void: job.build(shape, cabane(shape, k), k), true)
	_montrer(_foret.exemplaires(_joueur.global_position))
	var passeur := Passeur.new()
	passeur.setup(_joueur.avatar.appearance)
	passeur.set_held(Blocks.PLANKS)
	add_child(passeur)
	passeur.global_position = _joueur.global_position
	_relief.allure.exemplaires.append(passeur)
	if not Animals.registry().is_empty():
		var bete := AnimalView.new()
		bete.setup(0, 1, Animals.registry().keys()[0])
		add_child(bete)
		bete.global_position = _joueur.global_position
		bete.visible = true
		bete.alpha = 1.0
		bete.set_shadow(true)
		bete.set_near(true)
		_relief.allure.exemplaires.append(bete)
	if not _joueur.waystones.veins.is_empty():
		for r in rochers(_relief.allure):
			add_child(r)
			r.global_position = _joueur.global_position
	# Ce que l'on tient, en main ou au bout du bras.
	for id: Variant in [Blocks.PLANKS, Blocks.LANTERN, "waystone:axe"]:
		var tenu := MeshInstance3D.new()
		tenu.mesh = ItemMesh.of(id)
		add_child(tenu)
		tenu.global_position = _joueur.global_position
	var repere := TargetMarker.new()
	add_child(repere)
	var ici := Vector3i(_joueur.global_position)
	repere.show_target(ici, Vector3i.UP, true, ici + Vector3i.UP)
	var voile := MeshInstance3D.new()
	voile.mesh = VoileMesh.maillage(Vector2(VoileMesh.LARGE, VoileMesh.LARGE))
	voile.material_override = _relief.allure.matiere_voile()
	add_child(voile)
	voile.global_position = _joueur.global_position
	var barque := PassageBoats.new_node(_relief.allure.matiere_barque())
	PassageBoats.show_pieces(barque, PassageBoats.pieces_of(1, false, NAN, false, true))
	add_child(barque)
	barque.global_position = _joueur.global_position
	if _joueur.great_field != null: # le dragon, au plus simple : la même matière qu'en vrai
		var dragon := DragonView.new()
		dragon.mesh = DragonMesh.build(0)
		dragon.dress(_relief.allure)
		add_child(dragon)
		dragon.global_position = _joueur.global_position
	if _joueur.great_field != null and GreatBeasts.is_met(GreatBeasts.GIANT):
		for n in GiantView.specimens(_relief.allure):
			add_child(n)
			n.global_position = _joueur.global_position
	if _joueur.great_field != null and GreatBeasts.is_met(GreatBeasts.TURTLE):
		for n in TurtleView.specimens(_relief.allure):
			add_child(n)
			n.global_position = _joueur.global_position
	for n in _relief.allure.a_prechauffer():
		add_child(n)
		n.global_position = _joueur.global_position
	var facette := PackedVector3Array([Vector3.ZERO, Vector3.UP, Vector3.RIGHT])
	var cerne := MeshInstance3D.new() # le liseré et le voile d'un charbon visé
	cerne.mesh = TargetMarker.build(PackedVector3Array(), true, [], PackedVector3Array(), facette, facette)
	add_child(cerne)
	cerne.global_position = _joueur.global_position
	var lumiere := OmniLight3D.new()
	add_child(lumiere)
	lumiere.global_position = _joueur.camera.global_position


func _exit_tree() -> void:
	_relief.allure.exemplaires.clear()
	if _tache >= 0:
		WorkerThreadPool.wait_for_task_completion(_tache)
		_tache = -1


## Vrai quand tout est là, à dessiner.
func pret() -> bool:
	return _tache < 0


func _process(_delta: float) -> void:
	if _tache >= 0 and WorkerThreadPool.is_task_completed(_tache):
		WorkerThreadPool.wait_for_task_completion(_tache)
		_tache = -1
		_montrer(_relief.noeud(_carre))
	for n: Node in find_children("*", "GeometryInstance3D", true, false):
		(n as GeometryInstance3D).extra_cull_margin = TOUJOURS


func _montrer(n: Node3D) -> void:
	add_child(n)


## Un rocher de filon de chaque dessin (VeinField en demandera les maillages un à
## un, au fil de la marche), dont un éveillé avec ses fleurs.
static func rochers(allure: Allure) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	var pieces: Array = [[allure.maillage_filon(0, false, true), allure.matiere_filon(true)],
		[allure.maillage_fleurs_filon(0, false), allure.matiere_fleurs_filon()]]
	for aspect in VeinRocks.BODY.size():
		for miroir: bool in [false, true]:
			pieces.append([allure.maillage_filon(aspect, miroir, false), allure.matiere_filon(false)])
	for p: Array in pieces:
		var mi := MeshInstance3D.new()
		mi.mesh = p[0]
		mi.material_override = p[1]
		out.append(mi)
	return out


## Une cabane qui n'existe pas : murs de chaque matière, porte, vitre, toit,
## lanterne, feu, charbon, totem, établi, et un bloc montré par son cube.
static func cabane(shape: WorldShape, k: Vector2i) -> ChunkEdits:
	var edits := ChunkEdits.new()
	var o := Vector3i(k.x * ReliefMesh.SIZE + 5, 0, k.y * ReliefMesh.SIZE + 5)
	o.y = maxi(shape.surface_height(o.x, o.z), ceili(WS.SEA_LEVEL)) + 1
	var pose := func(x: int, y: int, z: int, id: int) -> void:
		edits.set_block(o + Vector3i(x, y, z), id, Blocks.AIR)
	var murs: Array[int] = [Blocks.PLANKS, Blocks.BRICKS, Blocks.CUT_STONE, Blocks.LOG]
	for z in COTE:
		for x in COTE:
			pose.call(x, 0, z, Blocks.PLANKS)
			pose.call(x, 4, z, Blocks.PLANKS)
			if x == 0 or z == 0 or x == COTE - 1 or z == COTE - 1:
				for y in range(1, 4):
					pose.call(x, y, z, murs[(x + z) % murs.size()])
	pose.call(1, 2, 0, Blocks.GLASS)
	pose.call(2, 1, COTE - 1, Blocks.AIR) # la porte
	pose.call(2, 2, COTE - 1, Blocks.AIR)
	pose.call(1, 1, 1, Blocks.LANTERN)
	pose.call(-2, 0, 0, Blocks.CAMPFIRE)
	pose.call(-2, 0, 2, Blocks.TOTEM)
	pose.call(-2, 0, 4, Blocks.WORKBENCH)
	pose.call(-2, 0, 6, Blocks.COAL_ORE) # les grappes d'une veine
	pose.call(-2, 0, 8, Blocks.FELT)
	return edits
