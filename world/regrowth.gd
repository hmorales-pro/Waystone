class_name Regrowth
extends RefCounted
## Un arbre abattu (Felling) qui repousse de sa souche. Règle pure (seed, coordonnées,
## modifications, jours du monde), la même chez le serveur, qui rend l'arbre, et chez les
## joueurs, qui montrent où il en est : où en est une souche ne se calcule qu'ici.
##
## Le jour même, la souche ; le lendemain, des tiges ; le jour d'après, un jeune arbre ; le
## troisième, ses blocs d'origine sont rendus (GroveKeeper). On compare des jours
## (DayCycle.day_number), jamais des secondes : trois nuits dormies valent trois jours joués.
##
## Rien de ce qu'on a bâti n'est jamais remplacé : tant que quelque chose occupe l'une de ses
## cases, ou s'appuierait sur lui, il en reste aux tiges.

## Ce qu'une souche montre.
enum Stage { NONE, SHOOTS, YOUNG }


## Vrai si l'arbre `t` (WorldFeatures.tree_cell) a encore son pied d'origine. Le prendre, c'est
## dire non : il ne repoussera pas.
static func has_stump(edits: ChunkEdits, t: Vector4i) -> bool:
	return edits.get_raw_block(Vector3i(t.x, t.z, t.y)) < 0


## Vrai si l'on a mis quelque chose à la place de l'arbre abattu `f` : dans une de ses cases,
## bois et feuilles d'origine reposés compris (ils n'y étaient plus), contre son tronc ou sur
## sa cime (Felling : « il porte quelque chose »).
static func is_held(edits: ChunkEdits, f: Felling) -> bool:
	return f.carries or f.log_count() > int(f.logs[0]) or not f.leaves.is_empty() \
		or f.gone.any(func(p: Vector3i) -> bool: return Felling._placed(edits, p))


## Où en est, le jour `today`, la souche d'un arbre abattu le jour `felled` ; `held` : is_held.
## Un arbre dont le jour est venu et qui attend encore (is_due) reste jeune.
static func stage(felled: int, today: int, held: bool) -> Stage:
	var age := today - felled
	if age < WS.GROVE_SHOOTS_DAYS:
		return Stage.NONE
	return Stage.SHOOTS if held or age < WS.GROVE_YOUNG_DAYS else Stage.YOUNG


## De même, d'après la grille : rien sans souche, ni pour un arbre remis debout bloc par bloc.
## Lit tout l'arbre : dans un fil quand il y en a beaucoup.
static func stage_of(shape: WorldShape, edits: ChunkEdits, t: Vector4i, felled: int, today: int) -> Stage:
	if t.w == 0 or today - felled < WS.GROVE_SHOOTS_DAYS or not has_stump(edits, t):
		return Stage.NONE
	var f := Felling.read(shape, edits, t)
	return Stage.NONE if f.stands() else stage(felled, today, is_held(edits, f))


## Vrai si le jour est venu de rendre l'arbre abattu le jour `felled`.
static func is_due(felled: int, today: int) -> bool:
	return today - felled >= WS.GROVE_BACK_DAYS


## Ce qu'il faut rendre à la grille pour que l'arbre `f` soit entier : case -> bloc d'origine.
static func missing(f: Felling) -> Dictionary:
	var out := {}
	for i in f.logs.size():
		if not f.logs[i]:
			out[Vector3i(f.tree.x, f.tree.z + i, f.tree.y)] = Blocks.LOG
	for p in f.gone:
		out[p] = Blocks.LEAVES
	return out
