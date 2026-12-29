class_name StampAlbum
extends Control
## L'album des timbres du bureau de poste (docs/01 « Collectionner ») : une page de timbres gagnés,
## chacun avec sa peinture et son nom, une page des objets notables. Chaque timbre pas encore
## gagné laisse un cadre perforé vide, sans texte ni chiffre à atteindre (invariant n°1).
## Chaque nom est une cible du bouton de lecture (invariant n°2). Tout vient du catalogue
## `data/rewards.json` : un timbre ou un objet de plus n'appelle aucun changement de code.

signal closed

enum Page { STAMPS, OBJECTS }

const COLUMNS: int = 3
const FONT_SIZE: int = 32
const PICTURE_SIZE: Vector2 = Vector2(170, 170)
const CELL_WIDTH: float = 300.0
const STAMP_KIND: String = "stamp"

var page: Page = Page.STAMPS
var stamps_listed: Array[String] = []
var stamps_empty: Array[String] = []
var objects_listed: Array[String] = []
var objects_empty: Array[String] = []
var stamps_heading: String = ""
var objects_heading: String = ""
var back_text: String = ""

var _owned: Array = []
var _catalogue: Dictionary = {}
var _grid: GridContainer
var _title: WordLabel
var _turn: WordLabel
var _back: WordLabel
var _name_labels: Array[WordLabel] = []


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
	_grid = GridContainer.new()
	_grid.name = "Pictures"
	_grid.columns = COLUMNS
	_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 24)
	_grid.add_theme_constant_override("v_separation", 18)
	column.add_child(_grid)
	var buttons := HBoxContainer.new()
	buttons.name = "Buttons"
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 40)
	column.add_child(buttons)
	_turn = _button("TurnPage", turn_page)
	buttons.add_child(_turn)
	_back = _button("Back", close)
	buttons.add_child(_back)
	_apply_texts()
	_fill()


## Montre l'album : `owned` (ids gagnés), `catalogue` (le contenu de data/rewards.json). Reprend à la page des timbres.
func open(owned: Array, catalogue: Dictionary) -> void:
	_owned = owned
	_catalogue = catalogue
	page = Page.STAMPS
	_fill()
	visible = true
	_focus_first()


func close() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


func is_open() -> bool:
	return visible


## Tourne la page : des timbres aux objets notables, et retour.
func turn_page() -> void:
	page = Page.OBJECTS if page == Page.STAMPS else Page.STAMPS
	_fill()
	_focus_first()


func set_texts(stamps_title: String, objects_title: String, back_label: String) -> void:
	stamps_heading = stamps_title
	objects_heading = objects_title
	back_text = back_label
	_apply_texts()


func name_labels() -> Array[WordLabel]:
	return _name_labels


func turn_button() -> WordLabel:
	return _turn


func back_button() -> WordLabel:
	return _back


func heading_text() -> String:
	return _title.text if _title != null else ""


## Les textes visibles dans l'album.
func shown_texts() -> Array[String]:
	var out: Array[String] = []
	for node: Node in find_children("*", "WordLabel", true, false):
		var label: WordLabel = node as WordLabel
		if label != null and label.visible and label.text.strip_edges() != "":
			out.append(label.text)
	return out


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func _fill() -> void:
	stamps_listed.clear()
	stamps_empty.clear()
	objects_listed.clear()
	objects_empty.clear()
	_name_labels.clear()
	if _grid == null:
		return
	for child: Node in _grid.get_children():
		_grid.remove_child(child)
		child.free()
	var entries: Array = _entries_of_page()
	var listed: Array[String] = stamps_listed if page == Page.STAMPS else objects_listed
	var empty: Array[String] = stamps_empty if page == Page.STAMPS else objects_empty
	for entry: Variant in entries:
		var data: Dictionary = entry as Dictionary
		var id: String = str(data["id"])
		if _owned.has(id):
			listed.append(id)
			_grid.add_child(_cell(id, str(data.get("text", ""))))
		else:
			empty.append(id)
			_grid.add_child(_empty_frame(id))
	_apply_texts()


func _entries_of_page() -> Array:
	var source: Array = _catalogue.get("rewards", []) if page == Page.STAMPS else _catalogue.get("notable", [])
	return source.filter(func(entry: Variant) -> bool:
		return entry is Dictionary and str((entry as Dictionary).get("id", "")) != "" \
			and (page == Page.OBJECTS or str((entry as Dictionary).get("kind", "")) == STAMP_KIND))


func _apply_texts() -> void:
	if _title == null:
		return
	var on_stamps: bool = page == Page.STAMPS
	_title.text = stamps_heading if on_stamps else objects_heading
	_turn.text = objects_heading if on_stamps else stamps_heading
	_turn.visible = _turn.text != ""
	_back.text = back_text
	_back.visible = back_text != ""


func _focus_first() -> void:
	if not is_inside_tree() or not visible:
		return
	if not _name_labels.is_empty():
		_name_labels[0].grab_focus()
	else:
		_back.grab_focus()


func _cell(id: String, display_name: String) -> Control:
	var box := VBoxContainer.new()
	box.name = "Won_%s" % id
	box.custom_minimum_size = Vector2(CELL_WIDTH, 0)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 8)
	var picture := TextureRect.new()
	picture.name = "Picture"
	picture.texture = RewardPicture.of(id)
	picture.custom_minimum_size = PICTURE_SIZE
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(picture)
	var label: WordLabel = _label()
	label.name = "Name"
	label.text = display_name
	label.focus_mode = Control.FOCUS_ALL
	label.set_font_size(FONT_SIZE)
	label.max_width = CELL_WIDTH
	label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(label)
	_name_labels.append(label)
	return box


func _empty_frame(id: String) -> Control:
	var frame := PerforatedFrame.new()
	frame.name = "Empty_%s" % id
	frame.custom_minimum_size = Vector2(CELL_WIDTH, PICTURE_SIZE.y + 60.0)
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return frame


func _button(node_name: String, action: Callable) -> WordLabel:
	var button: WordLabel = _label()
	button.name = node_name
	button.focus_mode = Control.FOCUS_ALL
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	button.gui_input.connect(func(event: InputEvent) -> void:
		var clicked: bool = event is InputEventMouseButton and event.pressed \
			and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT
		if clicked or event.is_action_pressed(&"interact") or event.is_action_pressed(&"ui_accept"):
			button.accept_event()
			action.call())
	return button


func _label() -> WordLabel:
	return preload("res://scenes/ui/word_label.tscn").instantiate() as WordLabel
