class_name PaintedEnvelope
extends Control
## La lettre d'histoire avant d'être lue : une enveloppe peinte dont le rabat s'ouvre, et le papier qui en sort.
## `openness` va de 0 (fermée) à 1 (ouverte, le papier dressé).

const BODY: Color = Color("#F3E4C4")
const BODY_SHADE: Color = Color("#E2CBA0")
const FLAP: Color = Color("#EAD3A8")
const OUTLINE: Color = Color("#7A5230")
const SEAL: Color = Color("#B8472F")
const PAPER_SHEET: Color = Color("#FFFBF0")
const SIZE: Vector2 = Vector2(380.0, 215.0)
const OPENING_SECONDS: float = 0.9
const SHEET_RISE: float = 118.0
const SEAL_RADIUS: float = 22.0

var openness: float = 0.0:
	set(value):
		openness = clampf(value, 0.0, 1.0)
		queue_redraw()


func _ready() -> void:
	custom_minimum_size = SIZE + Vector2(0.0, SHEET_RISE)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func is_open() -> bool:
	return openness >= 1.0


func is_closed() -> bool:
	return openness <= 0.0


## Le rabat se soulève puis la feuille monte ; sans arbre, l'enveloppe s'ouvre d'un coup.
func open_up() -> void:
	openness = 0.0
	if not is_inside_tree():
		openness = 1.0
		return
	var tween: Tween = create_tween()
	tween.tween_property(self, "openness", 1.0, OPENING_SECONDS).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _draw() -> void:
	var origin: Vector2 = Vector2((size.x - SIZE.x) / 2.0, SHEET_RISE)
	var body: Rect2 = Rect2(origin, SIZE)
	var lift: float = smoothstep(0.5, 1.0, openness) * SHEET_RISE
	draw_rect(Rect2(body.position + Vector2(24.0, 18.0 - lift), SIZE - Vector2(48.0, 0.0)), PAPER_SHEET)
	draw_rect(body, BODY)
	draw_colored_polygon(PackedVector2Array([body.position + Vector2(0.0, SIZE.y), body.position + SIZE / 2.0 + Vector2(0.0, 20.0), body.end]), BODY_SHADE)
	draw_rect(body, OUTLINE, false, 4.0)
	var hinge_y: float = body.position.y
	var tip_y: float = hinge_y + SIZE.y * 0.55 * cos(clampf(openness * 2.0, 0.0, 1.0) * PI)
	var flap: PackedVector2Array = PackedVector2Array([Vector2(body.position.x, hinge_y), Vector2(body.end.x, hinge_y), Vector2(body.position.x + SIZE.x / 2.0, tip_y)])
	draw_colored_polygon(flap, FLAP if openness < 0.5 else BODY_SHADE)
	draw_polyline(PackedVector2Array([flap[0], flap[2], flap[1]]), OUTLINE, 4.0)
	if openness < 0.5:
		draw_circle(Vector2(body.position.x + SIZE.x / 2.0, tip_y), SEAL_RADIUS, SEAL)
