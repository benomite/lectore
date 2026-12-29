class_name PostcardReveal
extends Control

const PICTURE_MARGIN: Vector4 = Vector4(120.0, 40.0, 120.0, 150.0)
const FLIP_SECONDS: float = 0.5
const TO_ALBUM_SECONDS: float = 0.45
const TO_ALBUM_SCALE: Vector2 = Vector2(0.12, 0.12)
const SENTENCE_FONT_SIZE: int = 36

var found_id: String = ""

var _picture_holder: Control
var _sentence: WordLabel
var _tween: Tween


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_picture_holder = Control.new()
	_picture_holder.name = "PictureHolder"
	_picture_holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	_picture_holder.offset_left = PICTURE_MARGIN.x
	_picture_holder.offset_top = PICTURE_MARGIN.y
	_picture_holder.offset_right = -PICTURE_MARGIN.z
	_picture_holder.offset_bottom = -PICTURE_MARGIN.w
	_picture_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_picture_holder)
	_sentence = preload("res://scenes/ui/word_label.tscn").instantiate() as WordLabel
	_sentence.name = "Sentence"
	_sentence.set_font_size(SENTENCE_FONT_SIZE)
	_sentence.focus_mode = Control.FOCUS_ALL
	_sentence.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_sentence.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_sentence.offset_top = -120.0
	add_child(_sentence)


## La carte trouvée se retourne et se montre en grand, sa phrase sur une étiquette nette.
func show_card(card: Dictionary) -> void:
	_stop_motion()
	found_id = str(card.get("id", ""))
	for child: Node in _picture_holder.get_children():
		_picture_holder.remove_child(child)
		child.free()
	var picture: TextureRect = PostcardPicture.view(card, Vector2.ZERO)
	if picture != null:
		picture.set_anchors_preset(Control.PRESET_FULL_RECT)
		_picture_holder.add_child(picture)
	_sentence.text = str(card.get("text", ""))
	_picture_holder.scale = Vector2(0.0, 1.0)
	_picture_holder.modulate.a = 1.0
	visible = true
	_picture_holder.pivot_offset = _picture_holder.size / 2.0
	_tween = create_tween()
	_tween.tween_property(_picture_holder, "scale", Vector2.ONE, FLIP_SECONDS).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## La carte file vers l'album (en bas à droite) puis disparaît.
func send_to_album() -> void:
	if not visible:
		return
	_stop_motion()
	_picture_holder.pivot_offset = _picture_holder.size
	_tween = create_tween().set_parallel(true)
	_tween.tween_property(_picture_holder, "scale", TO_ALBUM_SCALE, TO_ALBUM_SECONDS).set_ease(Tween.EASE_IN)
	_tween.tween_property(_picture_holder, "modulate:a", 0.0, TO_ALBUM_SECONDS)
	_tween.chain().tween_callback(_hide_card)


func is_flipping() -> bool:
	return _tween != null and _tween.is_running()


func picture_view() -> TextureRect:
	return _picture_holder.get_node_or_null(^"Picture") as TextureRect


func sentence_label() -> WordLabel:
	return _sentence


func _stop_motion() -> void:
	if _tween != null:
		_tween.kill()
		_tween = null


func _hide_card() -> void:
	visible = false
	found_id = ""
