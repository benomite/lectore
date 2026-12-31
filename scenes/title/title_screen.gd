class_name TitleScreen
extends Control

signal mill_requested
signal start_requested
signal quit_requested
signal parent_requested
signal map_requested
signal album_requested
signal stamps_requested

const LINES_PATH: String = "res://data/round.json"
const NAME_FONT_SIZE: int = 170
const MILL_FONT_SIZE: int = 72
const START_FONT_SIZE: int = 60
const MENU_FONT_SIZE: int = 42
const PARENT_FONT_SIZE: int = 28
const LETTER_BY_LETTER: float = 0.28
const INK_DRIES_IN: float = 1.1
const LINE_AFTER_LINE: float = 0.16
const SETS_OUT_IN: float = 2.6
const BACK_TO_PAPER_IN: float = 0.5

var takes_its_time: bool = true
var save_dir: String = "user://save"

var _mill_painting: MillPainting
var _village_painting: VillagePainting
var _shown: LivingPainting
var _is_leaving: bool = false
var _ink: Tween
var _paper: BarePaper = BarePaper.new()
var _stroke: BrushStroke = BrushStroke.new()
var _veil: ColorRect = ColorRect.new()

@onready var _paintings: Control = %Paintings
@onready var _words: Control = %Words
@onready var _name: WordLabel = %Name
@onready var _mill: WordLabel = %Mill
@onready var _start: WordLabel = %Start
@onready var _quit: WordLabel = %Quit
@onready var _parent: WordLabel = %Parent
@onready var _map: WordLabel = %Map
@onready var _album: WordLabel = %Album
@onready var _stamps: WordLabel = %Stamps


func _ready() -> void:
	_lay_the_sheet()
	_write_the_words()
	_answer_each_choice()
	visibility_changed.connect(_keep_the_paintings_only_while_shown)
	_keep_the_paintings_only_while_shown()


func open() -> void:
	visible = true
	_is_leaving = false
	_veil.color.a = 0.0
	ReadAloud.set_instruction(_mill.text)
	_let_the_ink_flow()
	_mill.grab_focus()
	_paper.let_the_painting_appear()


func name_label() -> WordLabel:
	return _name


func mill_button() -> WordLabel:
	return _mill


func start_button() -> WordLabel:
	return _start


func quit_button() -> WordLabel:
	return _quit


func parent_button() -> WordLabel:
	return _parent


func map_button() -> WordLabel:
	return _map


func album_button() -> WordLabel:
	return _album


func stamps_button() -> WordLabel:
	return _stamps


func painting() -> LivingPainting:
	return _shown


func _lay_the_sheet() -> void:
	add_child(_paper)
	add_child(_stroke)
	add_child(_veil)
	move_child(_paper, _words.get_index())
	move_child(_stroke, _words.get_index())
	_veil.name = "Veil"
	_veil.color = Color(MillScene.FADE_COLOR, 0.0)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_veil.set_anchors_preset(Control.PRESET_FULL_RECT)


func _write_the_words() -> void:
	var lines: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LINES_PATH))["lines"]
	for written: Array in [
		[_name, "title_name", NAME_FONT_SIZE], [_mill, "title_mill", MILL_FONT_SIZE], [_start, "title_start", START_FONT_SIZE],
		[_map, "title_map", MENU_FONT_SIZE], [_album, "title_album", MENU_FONT_SIZE], [_stamps, "title_stamps", MENU_FONT_SIZE],
		[_quit, "title_quit", MENU_FONT_SIZE], [_parent, "title_parent", PARENT_FONT_SIZE],
	]:
		var words: WordLabel = written[0]
		words.text = lines[written[1]]
		words.set_font_size(written[2])
		words.focus_mode = Control.FOCUS_ALL
		words.mouse_filter = Control.MOUSE_FILTER_STOP


func _answer_each_choice() -> void:
	_mill.gui_input.connect(_on_choice.bind(_set_out_for.bind(mill_requested)))
	_start.gui_input.connect(_on_choice.bind(_set_out_for.bind(start_requested)))
	for choice: Array in [[_map, map_requested], [_album, album_requested], [_stamps, stamps_requested], [_quit, quit_requested], [_parent, parent_requested]]:
		(choice[0] as WordLabel).gui_input.connect(_on_choice.bind((choice[1] as Signal).emit))
	var column: Array[WordLabel] = _choices()
	for i: int in column.size():
		column[i].focus_entered.connect(_dwell_on.bind(column[i]))
		column[i].mouse_entered.connect(column[i].grab_focus)
		column[i].focus_neighbor_top = column[i].get_path_to(column[i - 1] if i > 0 else _name)
		column[i].focus_neighbor_bottom = column[i].get_path_to(column[mini(i + 1, column.size() - 1)])
	(_name.get_node("Text") as Label).visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	_name.focus_neighbor_bottom = _name.get_path_to(_mill)


func _choices() -> Array[WordLabel]:
	return [_mill, _start, _map, _album, _stamps, _quit, _parent]


func _on_choice(event: InputEvent, answer: Callable) -> void:
	if MillScene.is_click(event) or event.is_action_pressed(&"interact") or event.is_action_pressed(&"ui_accept"):
		accept_event()
		if not _is_leaving:
			answer.call()


func _dwell_on(words: WordLabel) -> void:
	if _is_leaving:
		return
	_stroke.underline(words, _pigment_of(words))
	if words == _mill:
		_show(_mill_painting)
	elif words in [_start, _map, _album, _stamps]:
		_show(_the_village())


func _pigment_of(words: WordLabel) -> Color:
	return Palette.RIVER_BLUE if words == _mill else Palette.TERRACOTTA if words == _start else Palette.OCHRE


func _show(wanted: LivingPainting) -> void:
	if wanted == _shown:
		return
	var before: LivingPainting = _shown
	_shown = wanted
	_paper.change_the_painting(func() -> void:
		if before != null:
			before.put_away()
		for painting_kept: LivingPainting in _paintings.get_children():
			if painting_kept != _shown:
				painting_kept.put_away()
		_shown.bring_out())


func _the_village() -> VillagePainting:
	if _village_painting == null:
		_village_painting = VillagePainting.new()
		_paintings.add_child(_village_painting)
		_village_painting.put_away()
	return _village_painting


func _keep_the_paintings_only_while_shown() -> void:
	if is_visible_in_tree() and _mill_painting == null:
		_mill_painting = MillPainting.new(save_dir)
		_paintings.add_child(_mill_painting)
		_mill_painting.bring_out()
		_shown = _mill_painting
	elif not is_visible_in_tree() and _mill_painting != null:
		for gone: Node in _paintings.get_children():
			_paintings.remove_child(gone)
			gone.queue_free()
		Sound.stop_ambience()
		_mill_painting = null
		_village_painting = null
		_shown = null


func _let_the_ink_flow() -> void:
	if _ink != null:
		_ink.kill()
	_words.modulate.a = 1.0
	if not takes_its_time:
		return
	_ink = create_tween().set_parallel()
	var name_letters: Label = _name.get_node("Text")
	name_letters.visible_characters = 0
	_ink.tween_property(name_letters, "visible_characters", _name.text.length(), LETTER_BY_LETTER * _name.text.length())
	var after: float = LETTER_BY_LETTER * _name.text.length() * 0.5
	for words: WordLabel in _choices():
		words.modulate.a = 0.0
		_ink.tween_property(words, "modulate:a", 1.0, INK_DRIES_IN).set_delay(after)
		after += LINE_AFTER_LINE


func _set_out_for(destination: Signal) -> void:
	_is_leaving = true
	if takes_its_time:
		await _walk_into_the_painting()
	destination.emit()


func _walk_into_the_painting() -> void:
	if _ink != null:
		_ink.kill()
	_shown.set_out(SETS_OUT_IN)
	_paper.open_onto_the_world(SETS_OUT_IN)
	var leaving: Tween = create_tween().set_parallel()
	leaving.tween_property(_words, "modulate:a", 0.0, INK_DRIES_IN * 0.7)
	leaving.tween_property(_stroke, "modulate:a", 0.0, INK_DRIES_IN * 0.7)
	leaving.tween_property(_veil, "color:a", 1.0, BACK_TO_PAPER_IN).set_delay(SETS_OUT_IN - BACK_TO_PAPER_IN)
	await leaving.finished
	_stroke.modulate.a = 1.0
