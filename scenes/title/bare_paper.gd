class_name BarePaper
extends ColorRect

const SHADER: Shader = preload("res://shaders/bare_paper.gdshader")
const MIDDLE: Vector2 = Vector2(0.688, 0.5)
const HALF_SIZE: Vector2 = Vector2(0.485, 0.405)
const BLANK: float = 0.0
const PAINTED: float = 1.0
const TO_THE_EDGES: float = 2.0
const PAINTS_IN: float = 3.4
const WASHES_AWAY_IN: float = 0.6

var _brush: Tween


func _init() -> void:
	name = "BarePaper"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	material = ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter(&"paper_color", Palette.LABEL_BG)
	material.set_shader_parameter(&"pigment_color", Palette.RIVER_BLUE.lerp(Palette.SEPIA, 0.25))
	material.set_shader_parameter(&"middle", MIDDLE)
	material.set_shader_parameter(&"half_size", HALF_SIZE)
	_reach(BLANK)


func _ready() -> void:
	resized.connect(_keep_the_drops_round)
	_keep_the_drops_round()


func reached() -> float:
	return material.get_shader_parameter(&"reach")


func let_the_painting_appear() -> void:
	_reach(BLANK)
	_paint_to(PAINTED, PAINTS_IN, Tween.EASE_IN_OUT)


func change_the_painting(swap: Callable, then: Callable) -> void:
	_paint_to(BLANK, WASHES_AWAY_IN * minf(reached(), 1.0), Tween.EASE_IN)
	_brush.tween_callback(swap)
	_brush.tween_callback(then)


func open_onto_the_world(seconds: float, then: Callable) -> void:
	_paint_to(TO_THE_EDGES, seconds, Tween.EASE_IN_OUT)
	_brush.tween_callback(then)


func _paint_to(goal: float, seconds: float, ease_type: Tween.EaseType) -> void:
	if _brush != null:
		_brush.kill()
	_brush = create_tween()
	_brush.tween_method(_reach, reached(), goal, maxf(seconds, 0.01)).set_trans(Tween.TRANS_SINE).set_ease(ease_type)


func _reach(share: float) -> void:
	material.set_shader_parameter(&"reach", share)


func _keep_the_drops_round() -> void:
	material.set_shader_parameter(&"aspect", size.x / maxf(size.y, 1.0))
