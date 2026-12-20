class_name BlockSwatch
extends Panel
## Pastille d'un bloc dans l'interface (barre, sac, recettes).
## - Ancien style : la couleur du dessus (Blocks.swatch_color) bordée de
##   Blocks.swatch_border. La bordure distingue les blocs de teinte voisine
##   (lanterne et sable, feu de camp et totem, établi et terre).
## - Style mid-poly (VisualSettings.midpoly()) : l'icône du bloc (BlockIcons), un petit
##   cube peint comme le bloc posé ; couleur et bordure restent connues (tests).

const BORDER_PX := 3

var block_id := Blocks.AIR
var _fill := Color.TRANSPARENT
var _border := Color.TRANSPARENT
var _icon: Texture2D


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
	_fill = Color.TRANSPARENT
	_border = Color.TRANSPARENT
	_icon = null
	if id != Blocks.AIR and Blocks.is_valid(id):
		_fill = Blocks.swatch_color(id)
		_border = Blocks.swatch_border(id)
		if VisualSettings.midpoly():
			_icon = BlockIcons.icon(id)
	if _icon != null:
		add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	else:
		var style := StyleBoxFlat.new()
		style.bg_color = _fill
		if _border.a > 0.0:
			style.border_color = _border
			style.set_border_width_all(BORDER_PX)
		add_theme_stylebox_override("panel", style)
	queue_redraw()


func _draw() -> void:
	if _icon == null:
		return
	# Icône carrée, aussi grande que la pastille le permet, centrée.
	var side := minf(size.x, size.y)
	draw_texture_rect(_icon, Rect2((size - Vector2(side, side)) / 2.0, Vector2(side, side)), false)


func get_fill_color() -> Color:
	return _fill


## Couleur de la bordure, transparente s'il n'y en a pas.
func get_border_color() -> Color:
	return _border


## Icône affichée (style mid-poly), null sinon.
func get_icon() -> Texture2D:
	return _icon
