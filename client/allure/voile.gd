class_name VoileMesh
extends RefCounted
## La voile d'un radeau : mât, vergue, toile de laine, cordages et fanion, au repos.
## C'est le shader (voile.gdshaderinc) qui la gonfle, la tourne vers le vent et fait
## flotter le fanion. Repère : pied du mât (dessous de la case du bloc) à l'origine,
## avant du radeau en -z. Sans collision : seul le bloc du pied arrête quelque chose.

enum Sorte { BOIS, VERGUE, TOILE, CORDAGE, FANION }
## Demi-largeur de la toile (blocs), et la plus petite, quand on bâtit tout contre.
const LARGE := 1.42
const ETROITE := 0.40
## Hauteur du mât et de la vergue (blocs) : trois cases libres au-dessus du bloc.
const MAT := 3.98
const VERGUE := 3.68
const BOIS := Color("8a6242")
const CORDE := Color("c9b48a")
const FANION := Color("c4553f")
const COLONNES := 12
const RANGS := 8
const COTES := 7 # du mât, de la vergue

static var _garde := {} # Vector2i (largeurs, en centièmes) -> ArrayMesh


## Demi-largeurs de la toile de la voile `cell`, à bâbord puis à tribord, selon ce qui
## est bâti à côté d'elle dans `blocks` (Vector3i -> id) : elle s'arrête contre un mur, et
## partage la place avec une autre voile.
static func largeurs(blocks: Dictionary, cell: Vector3i) -> Vector2:
	var out := Vector2(LARGE, LARGE)
	for cote in 2:
		var d := Vector3i.LEFT if cote == 0 else Vector3i.RIGHT
		for i in range(1, ceili(LARGE) + 1):
			if Blocks.sails_of(blocks.get(cell + d * i, Blocks.AIR)) > 0:
				out[cote] = minf(out[cote], i / 2.0 - 0.02)
			for y in range(1, Blocks.clear_above(blocks.get(cell, Blocks.AIR)) + 1):
				if blocks.has(cell + d * i + Vector3i.UP * y):
					out[cote] = minf(out[cote], i - 0.55)
	return out.maxf(ETROITE)


static func maillage(large: Vector2) -> ArrayMesh:
	var cle := Vector2i((large * 100.0).round())
	if not _garde.has(cle):
		_garde[cle] = _fabrique(large)
	return _garde[cle]


static func _fabrique(large: Vector2) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_perche(st, Sorte.BOIS, Vector3(0, 0.9, 0), Vector3(0, MAT, 0), 0.085, 0.055, BOIS)
	_perche(st, Sorte.VERGUE, Vector3(-large.x - 0.09, VERGUE, -0.08), Vector3(large.y + 0.09, VERGUE, -0.08), 0.045, 0.045, BOIS.lightened(0.08))
	# De quoi tenir la vergue au mât, et la toile à la vergue.
	_perche(st, Sorte.VERGUE, Vector3(-0.10, VERGUE, -0.02), Vector3(0.10, VERGUE, -0.02), 0.095, 0.095, CORDE)
	var laces := maxi(2, roundi((large.x + large.y) / 0.47))
	for i in laces + 1:
		var x := lerpf(-large.x + 0.03, large.y - 0.03, float(i) / laces)
		_perche(st, Sorte.VERGUE, Vector3(x - 0.018, VERGUE, -0.08), Vector3(x + 0.018, VERGUE, -0.08), 0.062, 0.062, CORDE)
	# La toile : chaque côté du mât garde sa demi-largeur.
	var moyen := (large.x + large.y) * 0.5
	for c in COLONNES:
		for r in RANGS:
			var a := Vector2(c, r)
			for p: Vector2 in [a, a + Vector2(1, 0), a + Vector2(1, 1), a, a + Vector2(1, 1), a + Vector2(0, 1)]:
				_toile(st, p, large, moyen, c < COLONNES / 2)
	for cote: float in [-large.x, large.y]:
		for r in 6:
			for f in 3:
				for q: Vector2i in [Vector2i(r, f), Vector2i(r + 1, f), Vector2i(r + 1, f + 1), Vector2i(r, f), Vector2i(r + 1, f + 1), Vector2i(r, f + 1)]:
					var tour := TAU * q.y / 3.0
					st.set_color(Color(CORDE, moyen))
					st.set_uv(Vector2(q.x / 6.0, 0.0))
					st.set_uv2(Vector2(Sorte.CORDAGE, cote))
					st.set_normal(Vector3(cos(tour), 0.0, sin(tour)))
					st.add_vertex(Vector3(cote, lerpf(1.96, 0.98, q.x / 6.0), 0.0))
	for s in 6:
		for q: Vector2 in [Vector2(s, -1), Vector2(s + 1, -1), Vector2(s + 1, 1), Vector2(s, -1), Vector2(s + 1, 1), Vector2(s, 1)]:
			var u := q.x / 6.0
			st.set_color(Color(FANION, 1.0))
			st.set_uv(Vector2(u, q.y))
			st.set_uv2(Vector2(Sorte.FANION, 0.0))
			st.set_normal(Vector3.RIGHT)
			st.add_vertex(Vector3(0.0, MAT - 0.10 + 0.09 * q.y * (1.0 - u * 0.92), 0.0))
	var mesh := st.commit()
	# Le shader déplace tout : la boîte de ce qu'elle peut couvrir.
	var loin := maxf(large.x, large.y) + 0.9
	mesh.custom_aabb = AABB(Vector3(-loin, 0.0, -loin), Vector3(loin * 2.0, MAT + 0.1, loin * 2.0))
	return mesh


static func _toile(st: SurfaceTool, p: Vector2, large: Vector2, moyen: float, gauche: bool) -> void:
	var u := p.x / COLONNES * 2.0 - 1.0
	var v := p.y / RANGS
	var l := large.x if gauche else large.y
	st.set_color(Color(1, 1, 1, moyen))
	st.set_uv(Vector2(u, v))
	st.set_uv2(Vector2(Sorte.TOILE, l))
	st.set_normal(Vector3.BACK)
	st.add_vertex(Vector3(u * l, lerpf(3.62, 1.96, v), -0.10))


## Une perche ronde, d'un bout à l'autre, de rayons `ra` et `rb`.
static func _perche(st: SurfaceTool, sorte: Sorte, a: Vector3, b: Vector3, ra: float, rb: float, k: Color) -> void:
	var axe := (b - a).normalized()
	var x := (Vector3.FORWARD if absf(axe.y) > 0.5 else Vector3.UP).cross(axe).normalized()
	var z := axe.cross(x)
	var pose := func(n: Vector3, at: Vector3) -> void:
		st.set_color(Color(k, 1.0))
		st.set_uv(Vector2.ZERO)
		st.set_uv2(Vector2(sorte, 0.0))
		st.set_normal(n)
		st.add_vertex(at)
	for i in COTES:
		var n0 := x * cos(TAU * i / COTES) + z * sin(TAU * i / COTES)
		var n1 := x * cos(TAU * (i + 1) / COTES) + z * sin(TAU * (i + 1) / COTES)
		for s: Array in [[n0, a, ra], [n1, b, rb], [n1, a, ra], [n0, a, ra], [n0, b, rb], [n1, b, rb]]:
			pose.call(s[0], s[1] + s[0] * s[2])
		pose.call(axe, b + axe * rb * 0.4)
		pose.call(axe, b + n1 * rb)
		pose.call(axe, b + n0 * rb)
		pose.call(-axe, a - axe * ra * 0.4)
		pose.call(-axe, a + n0 * ra)
		pose.call(-axe, a + n1 * ra)
