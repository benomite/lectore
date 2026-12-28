extends "res://scenes/exercises/wet_letter/wet_letter.gd"

const BESIDE_THE_FIGURE: Rect2 = Rect2(0.44, 0.08, 0.53, 0.84)
const FIGURE_SPOT: Vector3 = Vector3(-2.3, 0.0, 2.0)
const SENTENCE_FONT_SIZE: int = 80
const CHOICE_FONT_SIZE: int = 68
const CLUE_FONT_SIZE: int = 54
const LONGEST_SPEECH_MS: int = 12000

@export var admiring_seconds: float = 1.8

var figure: LivingFigure = null

var _chosen: String = ""


func frame_in(_place: PlaceSet) -> Rect2:
	return BESIDE_THE_FIGURE


func performs_in(place: PlaceSet) -> bool:
	figure = LivingFigure.new()
	figure.position = FIGURE_SPOT
	place.add_child(figure)
	return true


func choose(text: String) -> void:
	if not _busy:
		_chosen = text
	await super(text)


func _ready() -> void:
	super()
	_bubble.set_font_size(CLUE_FONT_SIZE)
	_sentence.set_font_size(SENTENCE_FONT_SIZE)
	_drops.hide()
	_backdrop.color = Color.TRANSPARENT


func _present(seed: int) -> void:
	question = LivingSentence.build(_item, seed)
	question["prompt"] = _item["clue"]
	_hint.conceal()
	_stand_alone()


func _opening_line() -> String:
	return _item["clue"]


func _instruction() -> String:
	if _index > 0:
		return _item["clue"]
	return " ".join(PackedStringArray([str(context_lines.get("intro", "")), _item["clue"]])).strip_edges()


func _react_to_error(item_id: String) -> void:
	_write_the_sentence()
	_become_what_is_written()
	super(item_id)
	_flush_speech()
	await _let_the_child_admire()


func _reread(_item_id: String) -> void:
	_stand_alone()
	_sentence.text = question["sentence_blank"]
	_sentence.spoken_text = question["prompt"]
	_bubble.text = _item["clue"]
	_say_later(str(context_lines.get("hint", "")))
	_say_later(_item["clue"])


func _show_answer(item_id: String) -> void:
	_chosen = question["answer"]
	super(item_id)
	_become_what_is_written()


func _on_item_done(_item_id: String) -> void:
	_write_the_sentence()
	if figure != null:
		figure.become_with_joy(LivingSentence.verb_of(_item, _chosen))
	_choices.modulate.a = 0.0
	_bubble.text = _pick_line("success")
	_say_later(_bubble.text)
	_flush_speech()
	await _let_the_child_admire()
	if _index + 1 < request.items.size():
		_present_next()
	else:
		_item = {}


func _fill_choices(texts: PackedStringArray) -> void:
	super(texts)
	_choices.modulate.a = 1.0
	for label: WordLabel in _standing_choices():
		label.set_font_size(CHOICE_FONT_SIZE)


func _choice_syllables(text: String) -> PackedStringArray:
	return Syllabifier.split(text)


func _choice_reading(text: String) -> String:
	return MissingWord.filled(question["sentence_blank"], text)


func _items_of(rule: Dictionary) -> Array[Dictionary]:
	return LivingSentence.items_from_rule(rule)


func _template_id() -> String:
	return LivingSentence.TEMPLATE


func _write_the_sentence() -> void:
	_sentence.text = MissingWord.filled(question["sentence_blank"], _chosen)
	_sentence.spoken_text = ""
	_say_later(_sentence.text)


func _become_what_is_written() -> void:
	if figure != null:
		figure.become(LivingSentence.verb_of(_item, _chosen))


func _stand_alone() -> void:
	if figure != null:
		figure.stand_alone(_item["figure"])


func _let_the_child_admire() -> void:
	if admiring_seconds <= 0.0 or not is_inside_tree():
		return
	await get_tree().create_timer(admiring_seconds).timeout
	var speech: Node = get_node_or_null(^"/root/Speech")
	var since: int = Time.get_ticks_msec()
	while speech != null and speech.call(&"is_speaking") and Time.get_ticks_msec() - since < LONGEST_SPEECH_MS:
		await get_tree().process_frame
