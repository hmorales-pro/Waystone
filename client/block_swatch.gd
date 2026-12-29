class_name BlockSwatch
extends Control
## Pastille d'un bloc dans l'interface (barre, sac, recettes) : son icône
## (BlockIcons), la matière qu'on tient en main. Vide pour l'air. Dans la barre, elle
## montre aussi un objet (set_entry, ItemIcons).

## Ce qu'elle montre : id de bloc ou clé d'objet.
var entry: Variant = Blocks.AIR
var _icon: Texture2D


## Pastille de taille `size` pour le bloc `id`. Elle laisse passer les clics.
static func create(id: int, size: Vector2) -> BlockSwatch:
	var s := BlockSwatch.new()
	s.custom_minimum_size = size
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Réduite pour l'affichage : lissée (le filtre du projet garde les pixels).
	s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	s.set_block(id)
	return s


## Affiche le bloc `id` (l'air : pastille vide).
func set_block(id: int) -> void:
	set_entry(id)


## Affiche une entrée, bloc ou objet.
func set_entry(p_entry: Variant) -> void:
	if Items.same_entry(p_entry, entry) and _icon != null:
		return
	entry = p_entry
	_icon = BlockIcons.icon(entry) if entry is int else ItemIcons.icon(str(entry))
	queue_redraw()


func _draw() -> void:
	if _icon == null:
		return
	# Carrée, aussi grande que la pastille le permet, centrée.
	var side := minf(size.x, size.y)
	draw_texture_rect(_icon, Rect2((size - Vector2(side, side)) / 2.0, Vector2(side, side)), false)


func get_icon() -> Texture2D:
	return _icon
