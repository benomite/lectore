class_name PaintedDelivery
extends Node

signal delivered

enum Step { FIND_DOOR, RESTORE_LABEL, DONE }

const WORD_LABEL: PackedScene = preload("res://scenes/ui/word_label.tscn")
const INHABITANT_CARD: PackedScene = preload("res://scenes/ui/inhabitant_card.tscn")
const DELIVERY_PATH: String = "res://data/painted_deliveries/boulangerie.json"
const GREETING_SECONDS: float = 2.6
const BUBBLE_TOP: float = 40.0
const ADDRESS_AT: Vector2 = Vector2(60.0, 900.0)
const CAKE_CENTRE: Vector2 = Vector2(1050.0, 430.0)

var step: Step = Step.FIND_DOOR
var street: PaintedStreet = PaintedStreet.new()
var washed_label: WashedLabel
var bubble: WordLabel

var _delivery: Dictionary = {}
var _address: WordLabel
var _overlay: CanvasLayer = CanvasLayer.new()
var _card: InhabitantCard


func _ready() -> void:
	_delivery = JSON.parse_string(FileAccess.get_file_as_string(DELIVERY_PATH))
	add_child(street)
	street.paint(_delivery)
	add_child(_overlay)
	bubble = _paper(PaperLabel.Shape.BUBBLE, 44, _bubble_row())
	_address = _paper(PaperLabel.Shape.TAG, 40, _overlay)
	_address.text = _delivery["address"]
	_address.position = ADDRESS_AT
	Sound.start_ambience()
	street.door_reached.connect(_on_door_reached)
	street.controlled = true
	say(_delivery["find_door"])


func say(text: String) -> void:
	bubble.text = text
	Speech.speak(text)


func _on_door_reached(door: Dictionary) -> void:
	if step != Step.FIND_DOOR:
		return
	street.bring_out(door)
	say(door["line"])
	if door["answer"]:
		_receive_parcel(door)
	else:
		_let_postman_leave(door)


func _let_postman_leave(door: Dictionary) -> void:
	await get_tree().create_timer(GREETING_SECONDS).timeout
	street.send_back_in(door)


func _receive_parcel(door: Dictionary) -> void:
	step = Step.RESTORE_LABEL
	street.controlled = false
	await get_tree().create_timer(GREETING_SECONDS).timeout
	_address.visible = false
	washed_label = WashedLabel.new()
	washed_label.piece_refused.connect(_on_piece_refused)
	washed_label.word_restored.connect(_on_word_restored)
	_overlay.add_child(washed_label)
	_overlay.move_child(washed_label, 0)
	washed_label.open(_delivery["word"])
	_card = INHABITANT_CARD.instantiate() as InhabitantCard
	_overlay.add_child(_card)
	_card.show_inhabitant(ContextPicker.load_characters()[door["id"]])
	say(_delivery["word"]["ask"])


func _on_piece_refused() -> void:
	_card.wobble()
	say(_delivery["word"]["hint"])


func _on_word_restored() -> void:
	step = Step.DONE
	Sound.play_sfx(&"delivered")
	_card.celebrate()
	_unwrap_picture()
	say(_delivery["word"]["thanks"])
	delivered.emit()


func _unwrap_picture() -> void:
	var picture := Sprite2D.new()
	picture.texture = load(_delivery["word"]["picture"]) as Texture2D
	picture.position = CAKE_CENTRE
	picture.scale = Vector2.ZERO
	_overlay.add_child(picture)
	create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).tween_property(picture, ^"scale", Vector2.ONE * 1.1, 0.6)


func _bubble_row() -> VBoxContainer:
	var row := VBoxContainer.new()
	_overlay.add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	row.offset_top = BUBBLE_TOP
	return row


func _paper(shape: PaperLabel.Shape, font_size: int, holder: Node) -> WordLabel:
	var label: WordLabel = WORD_LABEL.instantiate() as WordLabel
	label.shape = shape
	label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	holder.add_child(label)
	label.set_font_size(font_size)
	return label
