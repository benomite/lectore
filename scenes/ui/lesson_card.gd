class_name LessonCard
extends Control
## La leçon d'une règle (#340), montrée sur la page de l'exercice, à côté de l'habitant qui la donne. Chaque
## étape (RuleLesson.steps) affiche son titre et ses lignes, dit la dernière à voix haute avec sa phrase
## d'exemple ; `interact` passe à l'étape suivante, la dernière referme la leçon. Chaque ligne est une cible du
## bouton de lecture : celle qui a le focus, ou la dernière arrivée, est relue (invariant n°2).

signal closed

const HEADING_SIZE: int = 44
const LINE_SIZE: int = 40
const EXAMPLE_SIZE: int = 32
const PAGE_MARGIN: float = 40.0
const LINE_WIDTH: float = 1100.0
const PICTURE_SIZE: float = 300.0
const PICTURE_GAP: int = 20

## Lit un texte à voix haute. Par défaut `Speech.speak` ; les tests le remplacent.
var speaker: Callable = _speak_with_speech

var _steps: Array[Dictionary] = []
var _index: int = -1
var _heading: WordLabel
var _lines: VBoxContainer
var _example: WordLabel
var _next: WordLabel
var _line_labels: Array[WordLabel] = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	var column := VBoxContainer.new()
	column.name = "Column"
	column.set_anchors_preset(Control.PRESET_FULL_RECT)
	column.offset_left = PAGE_MARGIN
	column.offset_right = -PAGE_MARGIN
	column.offset_top = PAGE_MARGIN
	column.offset_bottom = -PAGE_MARGIN
	column.add_theme_constant_override("separation", 22)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(column)
	_heading = _label("Heading", HEADING_SIZE)
	_heading.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(_heading)
	_lines = VBoxContainer.new()
	_lines.name = "Lines"
	_lines.add_theme_constant_override("separation", 12)
	_lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_lines)
	_example = _label("Example", EXAMPLE_SIZE)
	column.add_child(_example)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(spacer)
	_next = _label("Next", LINE_SIZE)
	_next.focus_mode = Control.FOCUS_NONE
	_next.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_next.gui_input.connect(_on_next_input)
	column.add_child(_next)


## Ouvre la leçon à sa première étape ; `next_text` est la phrase qui dit comment passer à la suite.
func open(steps: Array[Dictionary], next_text: String) -> void:
	_steps = steps
	_next.text = next_text
	visible = true
	_show_step(0)


func is_open() -> bool:
	return visible


## Passe à l'étape suivante ; la dernière referme la leçon.
func advance() -> void:
	if not visible:
		return
	if _index + 1 < _steps.size():
		_show_step(_index + 1)
	else:
		close()


func close() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


func step_index() -> int:
	return _index


func step_count() -> int:
	return _steps.size()


func heading_text() -> String:
	return _heading.text


## Les lignes montrées dans l'étape, la dernière arrivée en dernier.
func line_labels() -> Array[WordLabel]:
	return _line_labels


func example_text() -> String:
	return _example.text if _example.visible else ""


func next_label() -> WordLabel:
	return _next


## Les textes visibles dans la leçon.
func shown_texts() -> Array[String]:
	var out: Array[String] = []
	for node: Node in find_children("*", "WordLabel", true, false):
		var label: WordLabel = node as WordLabel
		if label != null and label.visible and label.text.strip_edges() != "":
			out.append(label.text)
	return out


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed(&"interact"):
		get_viewport().set_input_as_handled()
		advance()
	elif event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func _show_step(index: int) -> void:
	_index = index
	var step: Dictionary = _steps[index]
	_heading.text = str(step["heading"])
	for child: Node in _lines.get_children():
		_lines.remove_child(child)
		child.free()
	_line_labels.clear()
	for line: Dictionary in step["lines"]:
		var label: WordLabel = _label("Line", LINE_SIZE)
		label.text = str(line["text"])
		label.spoken_text = str(line["say"])
		var picture: String = str(line.get("picture", ""))
		label.max_width = LINE_WIDTH if picture == "" else LINE_WIDTH - PICTURE_SIZE - PICTURE_GAP
		label.focus_mode = Control.FOCUS_ALL
		label.gui_input.connect(_on_line_input.bind(label))
		_lines.add_child(label if picture == "" else _beside_its_picture(label, picture))
		_line_labels.append(label)
	var last: Dictionary = (step["lines"] as Array).back()
	_example.text = str(last["example"])
	_example.visible = _example.text != ""
	_example.max_width = LINE_WIDTH
	_line_labels.back().grab_focus()
	var reader: Node = get_node_or_null(^"/root/ReadAloud")
	if reader != null:
		reader.call(&"set_instruction", str(step["say"]))
	speaker.call(str(step["say"]))


func _beside_its_picture(label: WordLabel, picture: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", PICTURE_GAP)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var painting := TextureRect.new()
	painting.name = "Painting"
	painting.texture = load(LivingFigure.PAINTING_PATH % Array(picture.rsplit("_", true, 1))) as Texture2D
	painting.custom_minimum_size = Vector2.ONE * PICTURE_SIZE
	painting.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	painting.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	painting.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(painting)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(label)
	return row


func _on_line_input(event: InputEvent, label: WordLabel) -> void:
	if _is_click(event):
		label.grab_focus()
		speaker.call(label.read_text())


func _on_next_input(event: InputEvent) -> void:
	if _is_click(event):
		accept_event()
		advance()


func _is_click(event: InputEvent) -> bool:
	return event is InputEventMouseButton and event.pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT


func _label(label_name: String, font_size: int) -> WordLabel:
	var label: WordLabel = preload("res://scenes/ui/word_label.tscn").instantiate() as WordLabel
	label.name = label_name
	label.set_font_size(font_size)
	return label


func _speak_with_speech(text: String) -> void:
	var speech: Node = get_node_or_null(^"/root/Speech")
	if speech != null:
		speech.call(&"speak", text)
