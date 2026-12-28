class_name WashedLabel
extends Control

signal piece_refused
signal word_restored

const WORD_LABEL: PackedScene = preload("res://scenes/ui/word_label.tscn")
const CLOSE_UP: Texture2D = preload("res://assets/art/decors/colis_gros_plan_v1.png")
const LABEL_CENTRE: Vector2 = Vector2(1078.0, 628.0)
const LABEL_TILT: float = -0.15
const PIECES_CENTRE: Vector2 = Vector2(1080.0, 965.0)
const PIECES_SPACING: float = 260.0
const FOCUS_SCALE: float = 1.18
const MISSING: String = "____"

var focused: int = 0
var restored: bool = false
var word_label: WordLabel

var _word: Dictionary = {}
var _pieces: Array[WordLabel] = []
var _flying: bool = false


func open(word: Dictionary) -> void:
	_word = word
	var close_up := TextureRect.new()
	close_up.texture = CLOSE_UP
	add_child(close_up)
	word_label = _label(_word["start"] + MISSING, 76, LABEL_CENTRE)
	word_label.rotation = LABEL_TILT
	for i: int in pieces().size():
		var piece: WordLabel = _label(pieces()[i], 64, _seat(i))
		piece.mouse_filter = Control.MOUSE_FILTER_STOP
		piece.mouse_entered.connect(focus.bind(i))
		piece.gui_input.connect(_on_piece_input.bind(i))
		_pieces.append(piece)
	focus(0)


func pieces() -> Array:
	return _word["pieces"]


func focus(index: int) -> void:
	if _flying or restored:
		return
	focused = posmod(index, pieces().size())
	for i: int in _pieces.size():
		_pieces[i].scale = Vector2.ONE * (FOCUS_SCALE if i == focused else 1.0)
		_pieces[i].modulate = Color.WHITE if i == focused else Color(1.0, 1.0, 1.0, 0.8)


func place_focused_piece() -> void:
	if _flying or restored:
		return
	_flying = true
	var piece: WordLabel = _pieces[focused]
	var flight: Tween = create_tween().set_trans(Tween.TRANS_QUAD)
	flight.tween_property(piece, ^"position", _centred(piece, LABEL_CENTRE + Vector2(90.0, 0.0)), 0.35)
	await flight.finished
	_flying = false
	if pieces()[focused] == _word["end"]:
		_restore(piece)
	else:
		_give_back(piece)


func _restore(piece: WordLabel) -> void:
	restored = true
	for other: WordLabel in _pieces:
		other.visible = false
	piece.queue_free()
	word_label.syllables = PackedStringArray([_word["start"], _word["end"]])
	word_label.text = _word["start"] + _word["end"]
	word_label.colored_syllables = true
	word_restored.emit()


func _give_back(piece: WordLabel) -> void:
	create_tween().set_trans(Tween.TRANS_BACK).tween_property(piece, ^"position", _centred(piece, _seat(focused)), 0.45)
	piece_refused.emit()


func _unhandled_input(event: InputEvent) -> void:
	if _pieces.is_empty() or restored:
		return
	if event.is_action_pressed(&"move_left"):
		focus(focused - 1)
	elif event.is_action_pressed(&"move_right"):
		focus(focused + 1)
	elif event.is_action_pressed(&"interact"):
		place_focused_piece()


func _on_piece_input(event: InputEvent, index: int) -> void:
	if event is InputEventMouseButton and event.is_pressed():
		focus(index)
		place_focused_piece()


func _seat(index: int) -> Vector2:
	return PIECES_CENTRE + Vector2((index - (pieces().size() - 1) / 2.0) * PIECES_SPACING, 0.0)


func _label(text: String, font_size: int, centre: Vector2) -> WordLabel:
	var label: WordLabel = WORD_LABEL.instantiate() as WordLabel
	label.text = text
	add_child(label)
	label.set_font_size(font_size)
	label.minimum_size_changed.connect(_centre.bind(label, centre))
	_centre(label, centre)
	return label


func _centre(label: WordLabel, centre: Vector2) -> void:
	label.reset_size()
	label.position = _centred(label, centre)
	label.pivot_offset = label.get_combined_minimum_size() / 2.0


func _centred(label: WordLabel, centre: Vector2) -> Vector2:
	return centre - label.get_combined_minimum_size() / 2.0
