class_name MenuNews
extends VBoxContainer
## Ce qui vient de se passer sur une page du menu, ou n'a pas marché, et de quoi le
## défaire ou insister. Un seul geste tient au bout de la ligne ; à deux, ils passent
## dessous. Rien à dire : rien ne se montre.

var _label := MenuPage.text("", UiStyle.NEWS_LABEL)
var _line := HBoxContainer.new()
var _under := HBoxContainer.new()


func _init() -> void:
	name = "News"
	visible = false
	add_theme_constant_override("separation", UiStyle.GAP - 4)
	_line.add_theme_constant_override("separation", UiStyle.GAP)
	_label.name = "Text"
	_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_line.add_child(_label)
	add_child(_line)
	add_child(_under)


## `offers` : voir MenuPage.offer.
func say(text: String, offers := []) -> void:
	var again := visible and text == _label.text
	_label.text = text
	visible = not text.is_empty()
	if _line.get_child_count() > 1:
		var one := _line.get_child(1)
		_line.remove_child(one)
		one.queue_free()
	MenuPage.offer(_under, offers if offers.size() > 1 else [])
	if offers.size() == 1:
		var b := MenuPage.button(offers[0][0], offers[0][1], UiStyle.SMALL_BUTTON)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_line.add_child(b)
	if again and is_inside_tree():
		MenuPage.blink(_label)


func said() -> String:
	return _label.text if visible else ""


## Les gestes proposés, dans l'ordre.
func buttons() -> Array[Node]:
	return find_children("*", "Button", true, false)


## Vrai si une question attend sa réponse (deux gestes ou plus).
func asks() -> bool:
	return _under.visible
