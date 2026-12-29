class_name PostcardAlbum
extends Control
## L'album des cartes postales (docs/01 « Collectionner ») : chaque carte trouvée montre sa peinture
## avec sa devinette et sa phrase sur des étiquettes nettes ; chaque carte pas encore
## trouvée laisse une carte blanche, sans texte, sans cadenas ni signe moins (invariant n°1).
## Chaque étiquette est une cible du bouton de lecture : celle qui a le focus (ou sous le curseur)
## est lue (invariant n°2). Accepte n'importe quel nombre de cartes : tout vient de `cards`.

signal closed

const COLUMNS: int = 3
const FONT_SIZE: int = 28
const PICTURE_SIZE: Vector2 = Vector2(330.0, 220.0)
const SLOT_HEIGHT: float = PICTURE_SIZE.y
const LABEL_WIDTH: float = PICTURE_SIZE.x

## Ids des cartes montrées, et des emplacements restés vides, dans l'ordre de `data/postcards.json`.
var listed: Array[String] = []
var empty: Array[String] = []
## Le titre de l'album et l'étiquette « Retour » (lus dans data/round.json par celui qui l'ouvre).
var heading: String = ""
var back_text: String = ""

var _grid: GridContainer
var _back: WordLabel
var _title: WordLabel
var _riddle_labels: Array[WordLabel] = []
var _text_labels: Array[WordLabel] = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var paper := ColorRect.new()
	paper.name = "Paper"
	paper.color = Color(Palette.PAPER, 0.98)
	paper.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(paper)
	var column := VBoxContainer.new()
	column.name = "Column"
	column.set_anchors_preset(Control.PRESET_FULL_RECT)
	column.offset_left = 80.0
	column.offset_right = -80.0
	column.offset_top = 30.0
	column.offset_bottom = -30.0
	column.add_theme_constant_override("separation", 20)
	add_child(column)
	_title = _label()
	_title.name = "Heading"
	column.add_child(_title)
	var scroll := ScrollContainer.new()
	scroll.name = "Scroll"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	_grid = GridContainer.new()
	_grid.name = "Cards"
	_grid.columns = COLUMNS
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 24)
	_grid.add_theme_constant_override("v_separation", 18)
	scroll.add_child(_grid)
	_back = _label()
	_back.name = "Back"
	_back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_back.focus_mode = Control.FOCUS_ALL
	_back.mouse_filter = Control.MOUSE_FILTER_STOP
	_back.gui_input.connect(_on_back_input)
	column.add_child(_back)
	_apply_texts()


## Remplace le contenu : `found` (ids trouvés), `cards` (la liste de data/postcards.json).
func show_cards(found: Array, cards: Array) -> void:
	listed.clear()
	empty.clear()
	_riddle_labels.clear()
	_text_labels.clear()
	if _grid == null:
		return
	for child: Node in _grid.get_children():
		_grid.remove_child(child)
		child.free()
	for card: Variant in cards:
		if not (card is Dictionary) or str((card as Dictionary).get("id", "")) == "":
			continue
		var data: Dictionary = card as Dictionary
		var id: String = str(data["id"])
		if found.has(id):
			listed.append(id)
			_grid.add_child(_card(id, data))
		else:
			empty.append(id)
			_grid.add_child(_slot(id))


## Montre l'album ; le premier texte (ou « Retour ») a le focus pour que le bouton de lecture le lise.
func open(found: Array, cards: Array) -> void:
	show_cards(found, cards)
	visible = true
	if is_inside_tree():
		if not _riddle_labels.is_empty():
			_riddle_labels[0].grab_focus()
		else:
			_back.grab_focus()


func close() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


func is_open() -> bool:
	return visible


func riddle_labels() -> Array[WordLabel]:
	return _riddle_labels


func text_labels() -> Array[WordLabel]:
	return _text_labels


func back_button() -> WordLabel:
	return _back


## Les textes visibles dans l'album (devinettes et phrases des cartes trouvées, titre et « Retour »).
func shown_texts() -> Array[String]:
	var out: Array[String] = []
	for node: Node in find_children("*", "WordLabel", true, false):
		var label: WordLabel = node as WordLabel
		if label != null and label.text.strip_edges() != "":
			out.append(label.text)
	return out


func set_texts(title_text: String, back_label: String) -> void:
	heading = title_text
	back_text = back_label
	_apply_texts()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func _apply_texts() -> void:
	if _title != null:
		_title.text = heading
		_title.visible = heading != ""
	if _back != null:
		_back.text = back_text
		_back.visible = back_text != ""


func _on_back_input(event: InputEvent) -> void:
	var clicked: bool = event is InputEventMouseButton and event.pressed \
		and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT
	if clicked or event.is_action_pressed(&"interact") or event.is_action_pressed(&"ui_accept"):
		accept_event()
		close()


func _card(id: String, data: Dictionary) -> Control:
	var box := VBoxContainer.new()
	box.name = "Card_%s" % id
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 8)
	var picture: TextureRect = PostcardPicture.view(data, PICTURE_SIZE)
	if picture != null:
		box.add_child(picture)
	var riddle: WordLabel = _label()
	riddle.name = "Riddle"
	riddle.text = str(data.get("riddle", ""))
	var text: WordLabel = _label()
	text.name = "Text"
	text.text = str(data.get("text", ""))
	for label: WordLabel in [riddle, text]:
		label.focus_mode = Control.FOCUS_ALL
		label.set_font_size(FONT_SIZE)
		label.custom_minimum_size = Vector2(LABEL_WIDTH, 0)
		label.max_width = LABEL_WIDTH
		box.add_child(label)
	_riddle_labels.append(riddle)
	_text_labels.append(text)
	return box


# Un emplacement vide : un papier creux, sans texte, sans symbole.
func _slot(id: String) -> Control:
	var slot := ColorRect.new()
	slot.name = "Empty_%s" % id
	slot.color = Color(Palette.SEPIA, 0.18)
	slot.custom_minimum_size = Vector2(LABEL_WIDTH, SLOT_HEIGHT)
	slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return slot


func _label() -> WordLabel:
	var label: WordLabel = preload("res://scenes/ui/word_label.tscn").instantiate() as WordLabel
	return label
