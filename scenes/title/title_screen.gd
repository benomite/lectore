class_name TitleScreen
extends Control

signal mill_requested
signal village_requested
signal quit_requested
signal parent_requested
signal stepped_aside

const LINES_PATH: String = "res://data/round.json"
const NAME_FONT_SIZE: int = 118
const PLACE_FONT_SIZE: int = 50
const PROMISE_FONT_SIZE: int = 27
const QUIT_FONT_SIZE: int = 34
const PARENT_FONT_SIZE: int = 24
const LETTER_BY_LETTER: float = 0.2
const INK_DRIES_IN: float = 1.1
const LINE_AFTER_LINE: float = 0.16
const SETS_OUT_IN: float = 1.7
const WORDS_FADE_IN: float = 0.6

var takes_its_time: bool = true

var _mill_painting: LivingPainting
var _village_painting: LivingPainting
var _shown: LivingPainting
var _is_leaving: bool = false
var _ink: Tween
var _paper: BarePaper = BarePaper.new()
var _stroke: BrushStroke = BrushStroke.new()

@onready var _words: Control = %Words
@onready var _name: WordLabel = %Name
@onready var _mill: WordLabel = %Mill
@onready var _mill_promise: WordLabel = %MillPromise
@onready var _village: WordLabel = %Village
@onready var _village_promise: WordLabel = %VillagePromise
@onready var _quit: WordLabel = %Quit
@onready var _parent: WordLabel = %Parent


func _ready() -> void:
	_lay_the_sheet()
	_write_the_words()
	_answer_each_choice()
	visibility_changed.connect(_put_the_paintings_away_behind_another_screen)


func hang(mill: LivingPainting, village: LivingPainting) -> void:
	_mill_painting = mill
	_village_painting = village
	_shown = null


func open(first: WordLabel = _mill) -> void:
	_is_leaving = false
	visible = true
	_take_the_hand(true)
	_words.modulate.a = 1.0
	_stroke.modulate.a = 1.0
	_shown = _village_painting if first == _village else _mill_painting
	_uncover_the_shown_painting()
	ReadAloud.set_instruction(first.read_text())
	Sound.start_ambience()
	_let_the_ink_flow()
	first.grab_focus()
	_paper.let_the_painting_appear()


func open_onto_the_mill() -> void:
	_step_aside_for(_mill_painting)


func open_onto_the_village() -> void:
	_step_aside_for(_village_painting)


func _step_aside_for(place: LivingPainting) -> void:
	_is_leaving = true
	_shown = place
	_take_the_hand(false)
	if not takes_its_time:
		_uncover_the_shown_painting()
		_shown.fill_the_screen(0.0)
		_finish_stepping_aside()
		return
	if _ink != null:
		_ink.kill()
	if _shown.is_out():
		_open_onto_the_world()
	else:
		_paper.change_the_painting(_uncover_the_shown_painting, _open_onto_the_world)
	var fading: Tween = create_tween().set_parallel()
	fading.tween_property(_words, "modulate:a", 0.0, WORDS_FADE_IN)
	fading.tween_property(_stroke, "modulate:a", 0.0, WORDS_FADE_IN)


func name_label() -> WordLabel:
	return _name


func mill_button() -> WordLabel:
	return _mill


func village_button() -> WordLabel:
	return _village


func quit_button() -> WordLabel:
	return _quit


func parent_button() -> WordLabel:
	return _parent


func promises() -> Array[WordLabel]:
	return [_mill_promise, _village_promise]


func painting() -> LivingPainting:
	return _shown


func _lay_the_sheet() -> void:
	add_child(_paper)
	add_child(_stroke)
	move_child(_paper, _words.get_index())
	move_child(_stroke, _words.get_index())


func _write_the_words() -> void:
	var lines: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LINES_PATH))["lines"]
	for written: Array in [
		[_name, "title_name", NAME_FONT_SIZE],
		[_mill, "title_mill", PLACE_FONT_SIZE], [_mill_promise, "title_mill_promise", PROMISE_FONT_SIZE],
		[_village, "title_village", PLACE_FONT_SIZE], [_village_promise, "title_village_promise", PROMISE_FONT_SIZE],
		[_quit, "title_quit", QUIT_FONT_SIZE], [_parent, "title_parent", PARENT_FONT_SIZE],
	]:
		var words: WordLabel = written[0]
		words.text = lines[written[1]]
		words.set_font_size(written[2])
		words.focus_mode = Control.FOCUS_NONE if words in promises() else Control.FOCUS_ALL
	_mill.spoken_text = "%s. %s" % [_mill.text, _mill_promise.text]
	_village.spoken_text = "%s. %s" % [_village.text, _village_promise.text]


func _answer_each_choice() -> void:
	for choice: Array in [[_mill, mill_requested], [_village, village_requested], [_quit, quit_requested], [_parent, parent_requested]]:
		(choice[0] as WordLabel).gui_input.connect(_on_choice.bind(choice[1]))
	_mill_promise.gui_input.connect(_on_choice.bind(mill_requested))
	_village_promise.gui_input.connect(_on_choice.bind(village_requested))
	_mill_promise.mouse_entered.connect(_mill.grab_focus)
	_village_promise.mouse_entered.connect(_village.grab_focus)
	var column: Array[WordLabel] = _choices()
	for i: int in column.size():
		column[i].focus_entered.connect(_dwell_on.bind(column[i]))
		column[i].mouse_entered.connect(column[i].grab_focus)
		column[i].focus_neighbor_top = column[i].get_path_to(column[i - 1] if i > 0 else _name)
		column[i].focus_neighbor_bottom = column[i].get_path_to(column[mini(i + 1, column.size() - 1)])
	(_name.get_node("Text") as Label).visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	_name.focus_neighbor_bottom = _name.get_path_to(_mill)


func _choices() -> Array[WordLabel]:
	return [_mill, _village, _quit, _parent]


func _take_the_hand(is_listening: bool) -> void:
	var filter: Control.MouseFilter = Control.MOUSE_FILTER_STOP if is_listening else Control.MOUSE_FILTER_IGNORE
	mouse_filter = filter
	for words: WordLabel in _choices() + promises() + [_name]:
		words.mouse_filter = filter
		if words.has_focus() and not is_listening:
			words.release_focus()


func _on_choice(event: InputEvent, answer: Signal) -> void:
	if MillScene.is_click(event) or event.is_action_pressed(&"interact") or event.is_action_pressed(&"ui_accept"):
		accept_event()
		if not _is_leaving:
			answer.emit()


func _dwell_on(words: WordLabel) -> void:
	if _is_leaving:
		return
	_stroke.underline(words, _pigment_of(words))
	if words == _mill:
		_show(_mill_painting)
	elif words == _village:
		_show(_village_painting)


func _pigment_of(words: WordLabel) -> Color:
	return Palette.RIVER_BLUE if words == _mill else Palette.TERRACOTTA if words == _village else Palette.OCHRE


func _show(wanted: LivingPainting) -> void:
	if wanted == _shown:
		return
	_shown = wanted
	_paper.change_the_painting(_uncover_the_shown_painting, _paper.let_the_painting_appear)


func _uncover_the_shown_painting() -> void:
	for hung: LivingPainting in [_mill_painting, _village_painting]:
		if hung != _shown:
			hung.put_away()
	_shown.bring_out()
	_shown.stand_beside_the_words()


func _open_onto_the_world() -> void:
	_shown.fill_the_screen(SETS_OUT_IN)
	_paper.open_onto_the_world(SETS_OUT_IN, _finish_stepping_aside)


func _finish_stepping_aside() -> void:
	visible = false
	stepped_aside.emit()


func _put_the_paintings_away_behind_another_screen() -> void:
	if visible or _is_leaving:
		return
	Sound.stop_ambience()
	for hung: LivingPainting in [_mill_painting, _village_painting]:
		hung.put_away()


func _let_the_ink_flow() -> void:
	if _ink != null:
		_ink.kill()
	if not takes_its_time:
		return
	_ink = create_tween().set_parallel()
	var name_letters: Label = _name.get_node("Text")
	name_letters.visible_characters = 0
	_ink.tween_property(name_letters, "visible_characters", _name.text.length(), LETTER_BY_LETTER * _name.text.length())
	var after: float = LETTER_BY_LETTER * _name.text.length() * 0.5
	for words: WordLabel in [_mill, _mill_promise, _village, _village_promise, _quit, _parent]:
		words.modulate.a = 0.0
		_ink.tween_property(words, "modulate:a", 1.0, INK_DRIES_IN).set_delay(after)
		after += LINE_AFTER_LINE
