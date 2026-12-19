class_name BlockSwatch
extends Panel
## Pastille d'un bloc dans l'interface (barre, sac, recettes) : la couleur du
## dessus (Blocks.swatch_color) bordée de Blocks.swatch_border. La bordure
## distingue les blocs de teinte voisine (lanterne et sable, feu de camp et
## totem, établi et terre).

const BORDER_PX := 3

var block_id := Blocks.AIR


## Pastille de taille `size` pour le bloc `id`. Elle laisse passer les clics.
static func create(id: int, size: Vector2) -> BlockSwatch:
	var s := BlockSwatch.new()
	s.custom_minimum_size = size
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s.set_block(id)
	return s


## Affiche le bloc `id` (l'air : pastille vide).
func set_block(id: int) -> void:
	block_id = id
	var style := StyleBoxFlat.new()
	if id == Blocks.AIR or not Blocks.is_valid(id):
		style.bg_color = Color.TRANSPARENT
	else:
		style.bg_color = Blocks.swatch_color(id)
		var border := Blocks.swatch_border(id)
		if border.a > 0.0:
			style.border_color = border
			style.set_border_width_all(BORDER_PX)
	add_theme_stylebox_override("panel", style)


func get_fill_color() -> Color:
	return (get_theme_stylebox("panel") as StyleBoxFlat).bg_color


## Couleur de la bordure, transparente s'il n'y en a pas.
func get_border_color() -> Color:
	var style := get_theme_stylebox("panel") as StyleBoxFlat
	return style.border_color if style.border_width_left > 0 else Color.TRANSPARENT
