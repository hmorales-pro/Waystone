class_name Bed
extends RefCounted
## Un lit : un bloc où l'on s'allonge (réglage « home » : la couchette), dans le monde ou à
## bord d'un radeau. Logique pure ; le serveur (NightKeeper), le joueur (Player) et ce qu'il
## voit des autres (RemotePlayer) lisent la même : il n'y a pas de lit de terre et de lit
## de bord.
##
## Son adresse, comparée par valeur : [id de son radeau (ASHORE : à terre), sa case]. Une
## case se lit dans le repère du lit, le monde ou les cases du radeau ; `block_at(case)` y
## dit le bloc (World.get_block, BlockStructure.get_block).

const ASHORE := 0
## Rien n'y tient tant qu'un bloc (ou l'eau) est juste au-dessus.
const COVERED_TEXT := "Quelque chose est posé juste au-dessus : il n'y a pas la place de s'y allonger."

const SIDES: Array[Vector3i] = [Vector3i.RIGHT, Vector3i.LEFT, Vector3i.BACK, Vector3i.FORWARD, Vector3i.DOWN, Vector3i.UP]


## Où se tient le corps couché dans le lit `cell` : au milieu du dessus de son bloc. Le
## Passeur descend de lui-même sur le matelas (AvatarMotion.REST_ROOT).
static func lying_in(cell: Vector3i) -> Vector3:
	return Vector3(cell) + Vector3(0.5, 1.0, 0.5)


## Vrai si l'on peut être couché en `cell` : un lit, et rien dessus.
static func is_open(cell: Vector3i, block_at: Callable) -> bool:
	return Blocks.is_home(block_at.call(cell)) and block_at.call(cell + Vector3i.UP) == Blocks.AIR


## Le lit où l'on est couché quand le corps est en `at` (sa case), ou null.
static func under(at: Vector3, block_at: Callable) -> Variant:
	var cell := Vector3i((at + Vector3.DOWN * 0.5).floor())
	return cell if at.distance_to(lying_in(cell)) <= WS.BED_REACH and is_open(cell, block_at) else null


## La place debout où se relever du lit `cell` (deux cases d'air sur un sol) : la première
## que l'on atteint sans traverser un bloc, WS.BASE_RESPAWN_SEARCH cases autour ; sinon
## sur le lit même. null : on n'y tient nulle part.
static func way_out(cell: Vector3i, block_at: Callable) -> Variant:
	var stands := func(c: Vector3i) -> bool:
		return block_at.call(c) == Blocks.AIR and block_at.call(c + Vector3i.UP) == Blocks.AIR and Blocks.is_solid(block_at.call(c + Vector3i.DOWN))
	var start := cell + Vector3i.UP
	var seen := {start: true}
	var next: Array[Vector3i] = [start]
	var i := 0
	while i < next.size():
		var c := next[i]
		i += 1
		if c != start and stands.call(c):
			return c
		for d in SIDES:
			var to := c + d
			var off := (to - start).abs()
			if not seen.has(to) and maxi(off.x, maxi(off.y, off.z)) <= WS.BASE_RESPAWN_SEARCH and not Blocks.is_solid(block_at.call(to)):
				seen[to] = true
				next.append(to)
	return start if stands.call(start) else null
