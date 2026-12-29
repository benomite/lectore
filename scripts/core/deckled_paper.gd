class_name DeckledPaper
extends StyleBox

const STEP: float = 22.0
const TEAR: float = 3.0
const CORNER: float = 26.0
const CORNER_STEPS: int = 6
const SHADOW_DROP: Vector2 = Vector2(0.0, 7.0)
const WASH_SPREADS: Array[float] = [15.0, 9.0, 4.0]
const WASH_ALPHA: float = 0.3
const WASH_WANDER: float = 5.0
const EDGE_WIDTH: float = 2.0

var paper: Color = Palette.LABEL_BG
var wash: Color = Palette.OCHRE
var corner: float = CORNER


static func tinted(tint: Color, margin: Vector2, rounded: float = CORNER) -> DeckledPaper:
	var sheet: DeckledPaper = DeckledPaper.new()
	sheet.wash = tint
	sheet.corner = rounded
	sheet.content_margin_left = margin.x
	sheet.content_margin_right = margin.x
	sheet.content_margin_top = margin.y
	sheet.content_margin_bottom = margin.y
	return sheet


func _draw(canvas: RID, rect: Rect2) -> void:
	if rect.size.x < 2.0 or rect.size.y < 2.0:
		return
	_fill(canvas, _outline(Rect2(rect.position + SHADOW_DROP, rect.size), TEAR, 1), PaperLabel.SHADOW)
	for i: int in WASH_SPREADS.size():
		_fill(canvas, _outline(rect.grow(WASH_SPREADS[i]), WASH_WANDER, 2 + i), Color(wash, WASH_ALPHA))
	var sheet: PackedVector2Array = _outline(rect, TEAR, 0)
	_fill(canvas, sheet, paper)
	sheet.append(sheet[0])
	RenderingServer.canvas_item_add_polyline(canvas, sheet, PackedColorArray([Color(wash.darkened(0.35), 0.55)]), EDGE_WIDTH, true)


func _outline(rect: Rect2, wander: float, seed_value: int) -> PackedVector2Array:
	var hand: RandomNumberGenerator = RandomNumberGenerator.new()
	hand.seed = seed_value
	var outline: PackedVector2Array = PackedVector2Array()
	var round_by: float = minf(corner, minf(rect.size.x, rect.size.y) * 0.5)
	var inner: Rect2 = rect.grow(-round_by)
	var centers: Array[Vector2] = [Vector2(inner.end.x, inner.position.y), inner.end, Vector2(inner.position.x, inner.end.y), inner.position]
	for side: int in centers.size():
		for step: int in CORNER_STEPS:
			var angle: float = -PI * 0.5 + PI * 0.5 * (side + float(step) / (CORNER_STEPS - 1))
			outline.append(centers[side] + Vector2.from_angle(angle) * (round_by - hand.randf() * wander * 0.5))
		var start: Vector2 = centers[side] + Vector2.from_angle(PI * 0.5 * side) * round_by
		var end: Vector2 = centers[(side + 1) % centers.size()] + Vector2.from_angle(PI * 0.5 * side) * round_by
		var pieces: int = int(start.distance_to(end) / STEP)
		var inward: Vector2 = -Vector2.from_angle(PI * 0.5 * side)
		for piece: int in range(1, pieces):
			outline.append(start.lerp(end, float(piece) / pieces) + inward * hand.randf() * wander)
	return outline


func _fill(canvas: RID, outline: PackedVector2Array, color: Color) -> void:
	RenderingServer.canvas_item_add_polygon(canvas, outline, PackedColorArray([color]))
