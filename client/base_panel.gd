class_name BasePanel
extends CenterContainer
## Panneau d'une base (E en visant son totem) : nom, propriétaire, invités,
## point de réapparition. Le propriétaire peut renommer et inviter ; un invité
## peut en faire son point de réapparition. Les demandes partent au serveur
## (signaux relayés par le HUD), qui valide puis renvoie la base à jour.

signal rename_requested(base_id: int, new_name: String)
signal guest_requested(base_id: int, nickname: String, add: bool)
signal home_requested(base_id: int)
signal closed

const PANEL_WIDTH := 460.0
const OWN_TEXT := "Tu es chez toi."
const HOME_TEXT := "C'est ici que tu reviens, avec {go_home}."
## Dans un monde où l'on peut s'évanouir (WorldRules.body_enabled).
const HOME_TEXT_FAINT := "C'est ici que tu reviens, avec {go_home} ou en t'évanouissant."
const CLOSE_TEXT := "Fermer ({pause})"
const TITLE_STROKE_WIDTH := 110.0

var base_id := 0
## Règles du monde (Hud.set_rules).
var rules := WorldRules.new()
var _box: VBoxContainer
## Dernières données affichées (pour ne reconstruire que si elles changent).
var _shown := ""


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiStyle.theme()
	visible = false
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = PANEL_WIDTH
	add_child(panel)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", UiStyle.GAP)
	panel.add_child(_box)


## Affiche (ou met à jour) la base. `is_owner` / `is_member` : droits du
## joueur local ; `is_home` : c'est son point de réapparition.
func show_base(base: Dictionary, is_owner: bool, is_member: bool, is_home: bool) -> void:
	var key := str([base, is_owner, is_member, is_home])
	visible = true
	if key == _shown and int(base["id"]) == base_id:
		return
	_shown = key
	base_id = int(base["id"])
	for c in _box.get_children():
		_box.remove_child(c)
		c.queue_free() # pas free() : on peut être appelé depuis un de ses boutons
	var title := UiStyle.label(str(base["name"]), UiStyle.TITLE_LABEL)
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_box.add_child(title)
	_box.add_child(UiStroke.create(TITLE_STROKE_WIDTH))
	_add_text(OWN_TEXT if is_owner else "La base de %s." % base["owner_name"])
	var guests: Array = base.get("guests", [])

	if is_owner:
		var rename := _add_field("Nouveau nom", "Renommer", WS.BASE_NAME_MAX_LENGTH)
		rename[1].pressed.connect(func() -> void: rename_requested.emit(base_id, rename[0].text))
		_add_text("Tes invités peuvent bâtir ici, et y revenir comme chez eux :")
		if guests.is_empty():
			_add_text("  personne pour l'instant")
		for g: String in guests:
			var row := HBoxContainer.new()
			var name_label := Label.new()
			name_label.text = "  " + g
			name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(name_label)
			var remove := Button.new()
			remove.text = "Retirer"
			remove.pressed.connect(func() -> void: guest_requested.emit(base_id, g, false))
			row.add_child(remove)
			_box.add_child(row)
		var invite := _add_field("Pseudo à inviter", "Inviter", WS.NICKNAME_MAX_LENGTH)
		invite[1].pressed.connect(func() -> void:
			guest_requested.emit(base_id, invite[0].text, true)
			invite[0].text = "")
	else:
		if is_member:
			_add_text("Tu es de ses invités : fais comme chez toi.")
		else:
			_add_text("Pour bâtir ici, il faut une invitation.")
		if not guests.is_empty():
			_add_text("Invités : %s" % ", ".join(guests))

	if is_member:
		if is_home:
			_add_text(KeyLabels.fill(HOME_TEXT_FAINT if rules.body_enabled() else HOME_TEXT))
		else:
			var home := Button.new()
			home.text = "En faire mon chez-moi"
			home.pressed.connect(func() -> void: home_requested.emit(base_id))
			_box.add_child(home)
	var close := Button.new()
	close.text = KeyLabels.fill(CLOSE_TEXT)
	close.size_flags_horizontal = Control.SIZE_SHRINK_END
	close.pressed.connect(close_panel)
	_box.add_child(close)


func close_panel() -> void:
	if visible:
		visible = false
		base_id = 0
		_shown = ""
		closed.emit()


func _add_text(text: String) -> void:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_box.add_child(l)


## Champ de saisie et son bouton sur une ligne : renvoie [LineEdit, Button].
func _add_field(placeholder: String, button_text: String, max_length: int) -> Array:
	var row := HBoxContainer.new()
	var edit := LineEdit.new()
	edit.placeholder_text = placeholder
	edit.max_length = max_length
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(edit)
	var button := Button.new()
	button.text = button_text
	row.add_child(button)
	edit.text_submitted.connect(func(_t: String) -> void: button.pressed.emit())
	_box.add_child(row)
	return [edit, button]


## Textes affichés (pour les tests).
func get_texts() -> PackedStringArray:
	var out := PackedStringArray()
	for c in _box.get_children():
		if c is Label:
			out.append(c.text)
		elif c is Button:
			out.append(c.text)
		elif c is HBoxContainer:
			for cc in c.get_children():
				if cc is Label or cc is Button:
					out.append(cc.text)
	return out
