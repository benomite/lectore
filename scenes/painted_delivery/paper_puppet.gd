class_name PaperPuppet
extends Sprite2D

const VIEWS: Dictionary = {&"front": 0, &"side": 1, &"back": 2}
const HOP_SHARE: float = 0.035
const LEAN: float = 0.05
const STEPS_PER_HEIGHT: float = 2.4

var _stride: float = 0.0
var _height: float = 1.0
var _painted_height: float = 1.0


func dress(sheet: Texture2D, feet: float, painted_height: float) -> void:
	texture = sheet
	hframes = VIEWS.size()
	centered = false
	offset = Vector2(-sheet.get_width() / 6.0, -feet)
	_painted_height = painted_height


func stand(at: Vector2, height: float) -> void:
	position = at
	_height = height
	scale = Vector2.ONE * height / _painted_height


func face(direction: Vector2) -> void:
	if absf(direction.x) >= absf(direction.y):
		frame = VIEWS[&"side"]
		flip_h = direction.x < 0.0
	else:
		frame = VIEWS[&"front"] if direction.y > 0.0 else VIEWS[&"back"]
		flip_h = false


func stride(travelled: float) -> bool:
	var before: int = int(_stride)
	_stride += travelled / _height * STEPS_PER_HEIGHT
	position.y -= absf(sin(_stride * PI)) * HOP_SHARE * _height
	rotation = sin(_stride * PI) * LEAN
	return int(_stride) != before


func rest() -> void:
	_stride = 0.0
	rotation = 0.0


func hop() -> void:
	var ground: float = position.y
	var jump: Tween = create_tween()
	for i: int in 2:
		jump.tween_property(self, ^"position:y", ground - _height * 0.12, 0.14).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		jump.tween_property(self, ^"position:y", ground, 0.14).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
