class_name BrushStroke
extends ColorRect

const SHADER: Shader = preload("res://shaders/brush_stroke.gdshader")
const THICKNESS: float = 30.0
const PAST_THE_WORD: float = 26.0
const RISES_UNDER_THE_WORD: float = 0.62
const DRAWN_IN: float = 0.7

var _gesture: Tween
var _words: WordLabel


func _init() -> void:
	name = "BrushStroke"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	material = ShaderMaterial.new()
	material.shader = SHADER
	_draw_up_to(0.0)


func underline(words: WordLabel, pigment: Color) -> void:
	_words = words
	material.set_shader_parameter(&"pigment_color", pigment)
	if _gesture != null:
		_gesture.kill()
	_gesture = create_tween()
	_gesture.tween_method(_draw_up_to, 0.0, 1.0, DRAWN_IN).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _process(_delta: float) -> void:
	if _words == null:
		return
	var above: Rect2 = _words.get_global_rect()
	size = Vector2(above.size.x + PAST_THE_WORD, THICKNESS)
	global_position = Vector2(above.position.x - PAST_THE_WORD * 0.4, above.end.y - THICKNESS * RISES_UNDER_THE_WORD)
	material.set_shader_parameter(&"size", size)


func _draw_up_to(share: float) -> void:
	material.set_shader_parameter(&"drawn", share)
