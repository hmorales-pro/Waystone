extends "res://tools/vues.gd"
## Prend dans le jeu l'image de son icône : une maison au toit de mousse sur son radeau,
## à la tombée de la nuit, la lanterne allumée. À l'écran, dans une fenêtre carrée :
##   godot --path . --resolution 1024x1024 -s tools/icone_photo.gd -- --out=DOSSIER --qualite=haute
## puis tools/icone_jeu.gd en fait l'icône. Rien n'est retouché ici.

const IMAGE := "res://tools/paquet/icone.webp"
## Dans le repère du radeau : l'œil, la visée ; le champ (degrés), l'heure.
const OEIL := Vector3(-9.0, 2.6, 13.0)
const VISEE := Vector3(0.15, 2.45, 0.65)
const CHAMP := 37.0
const HEURE := 0.79


## La maison seule, au large : rien de la halte ni des personnes des autres vues.
func _preparer() -> void:
	voulues = ["aucune"]
	var large: Variant = server.vehicles.find_open_water(Vector3(870, WS.SEA_LEVEL, 1170), 24.0)
	radeau(903, large.x, large.z, 0.0)
	var bateau: Raft = game.rafts[903]
	bateau.set_structure(BlockStructure.from_blocks(_maison()), 2)
	while not bateau.is_drawn():
		await process_frame
	await photo("icone", bateau.global_transform * OEIL, bateau.global_transform * VISEE, CHAMP, HEURE)
	Image.load_from_file(out.path_join("icone.png")).save_webp(ProjectSettings.globalize_path(IMAGE), true, 0.95)


## Des blocs ordinaires, comme un joueur les poserait sur son radeau.
func _maison() -> Dictionary:
	var blocs := Raft.make_structure().get_blocks().duplicate()
	for x in range(-1, 4):
		for z in 6:
			blocs[Vector3i(x, 0, z)] = Blocks.PLANKS
		var toit: int = [3, 4, 5, 4, 3][x + 1]
		for z in 4:
			blocs[Vector3i(x, toit, z)] = Blocks.PLANKS
			if x in [-1, 3] or z in [0, 3]:
				for y in range(1, toit):
					blocs[Vector3i(x, y, z)] = Blocks.PLANKS
	for y in [1, 2]:
		blocs.erase(Vector3i(1, y, 3)) # la porte
	for z in [1, 2]:
		blocs[Vector3i(-1, 2, z)] = Blocks.GLASS
	for c: Vector3i in [Vector3i(1, 1, 1), Vector3i(1, 4, 1), Vector3i(-1, 1, 5)]:
		blocs[c] = Blocks.LANTERN
	return blocs
