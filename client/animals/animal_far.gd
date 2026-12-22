class_name AnimalFar
extends MultiMeshInstance3D
## Les bêtes d'une espèce vues de loin (jalon 10) : au-delà de
## animal_lod_distance, ou au-delà des animal_near_max plus proches de la
## caméra, toutes sont dessinées d'un seul coup, d'une seule pièce simplifiée
## et figée (AnimalMesh.far_mesh), à la place de chacune
## (AnimalView.far_transform). Sans ombre. Affichage seulement.

## Places gardées d'avance : le nombre de bêtes au loin change sans cesse.
const GROW := 16

var species_key := ""
## Les bêtes dessinées ici (AnimalView), dans l'ordre des places.
var shown: Array = []

var _reach := 0.0


func setup(def: Dictionary) -> void:
	species_key = def["key"]
	name = "Loin_" + species_key.validate_node_name()
	_reach = (def["size"] as Vector3).length()
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = AnimalMesh.far_mesh(def, VisualSettings.midpoly())
	multimesh.visible_instance_count = 0
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false


## Dessine ces bêtes, et elles seules, là où elles sont.
func show_beasts(views: Array) -> void:
	shown = views
	visible = not views.is_empty()
	if views.size() > multimesh.instance_count:
		multimesh.instance_count = ceili(views.size() / float(GROW)) * GROW
	multimesh.visible_instance_count = views.size()
	if views.is_empty():
		return
	var box := AABB((views[0] as AnimalView).position, Vector3.ZERO)
	for i in views.size():
		var v: AnimalView = views[i]
		multimesh.set_instance_transform(i, v.far_transform())
		box = box.expand(v.position)
	multimesh.custom_aabb = box.grow(_reach)


## Bêtes dessinées ici en ce moment.
func count() -> int:
	return shown.size()
