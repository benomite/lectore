class_name PaintedPlank
extends StyleBox

const WOOD: Texture2D = preload("res://assets/art/ui/planche_v1.png")
const WOOD_AROUND_THE_PAPER: float = 9.0
const WOOD_WHEN_POINTED: float = 17.0
const WOOD_OF_A_SMALL_KEY: float = 0.1
const REST: Color = Color.WHITE
const POINTED: Color = Color(1.0, 0.66, 0.52)
const OUTLINE: Color = Color(0.29, 0.17, 0.1, 0.75)
const OUTLINE_WIDTH: float = 2.0
const STEP: float = 46.0
const CARVED: float = 3.0
const BRUSHED: float = 4.0
const SHADOW_DROP: Vector2 = Vector2(0.0, 6.0)
const SHADOW_WHEN_POINTED: Vector2 = Vector2(0.0, 14.0)

@export var paper: Color = Palette.LABEL_BG
@export var pointed: bool = false


static func with_margin(margin: Vector2) -> PaintedPlank:
	var plank: PaintedPlank = PaintedPlank.new()
	plank.content_margin_left = margin.x
	plank.content_margin_right = margin.x
	plank.content_margin_top = margin.y
	plank.content_margin_bottom = margin.y
	return plank


func when_pointed() -> PaintedPlank:
	var plank: PaintedPlank = duplicate() as PaintedPlank
	plank.pointed = true
	return plank


func wood_around(rect: Rect2) -> float:
	return minf(WOOD_WHEN_POINTED if pointed else WOOD_AROUND_THE_PAPER, rect.size.y * WOOD_OF_A_SMALL_KEY * (2.0 if pointed else 1.0))


func _draw(canvas: RID, rect: Rect2) -> void:
	if rect.size.x < 2.0 or rect.size.y < 2.0:
		return
	var plank: Rect2 = rect.grow(wood_around(rect))
	var wood: PackedVector2Array = _cut(plank, CARVED, 1)
	var drop: Vector2 = SHADOW_WHEN_POINTED if pointed else SHADOW_DROP
	_fill(canvas, Transform2D(0.0, drop) * wood, PaperLabel.SHADOW)
	RenderingServer.canvas_item_add_polygon(canvas, wood, PackedColorArray([POINTED if pointed else REST]), _along_the_grain(wood, plank), WOOD.get_rid())
	wood.append(wood[0])
	RenderingServer.canvas_item_add_polyline(canvas, wood, PackedColorArray([OUTLINE]), OUTLINE_WIDTH, true)
	_fill(canvas, _cut(rect, BRUSHED, 2), paper)


func _along_the_grain(outline: PackedVector2Array, plank: Rect2) -> PackedVector2Array:
	var size: Vector2 = Vector2(maxf(plank.size.x, WOOD.get_width()), plank.size.y)
	var spots: PackedVector2Array = PackedVector2Array()
	for point: Vector2 in outline:
		spots.append(((point - plank.position) / size).clamp(Vector2.ZERO, Vector2.ONE))
	return spots


func _cut(rect: Rect2, waver: float, grain: int) -> PackedVector2Array:
	var hand: RandomNumberGenerator = RandomNumberGenerator.new()
	hand.seed = grain + int(rect.size.x)
	var corners: Array[Vector2] = [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]
	var outline: PackedVector2Array = PackedVector2Array()
	for side: int in corners.size():
		var from: Vector2 = corners[side]
		var to: Vector2 = corners[(side + 1) % corners.size()]
		var inward: Vector2 = (to - from).normalized().orthogonal() * -1.0
		var pieces: int = maxi(3, int(from.distance_to(to) / STEP))
		for piece: int in pieces:
			var at: float = (piece + 0.15) / pieces
			outline.append(from.lerp(to, at) + inward * hand.randf() * waver)
	return outline


func _fill(canvas: RID, outline: PackedVector2Array, color: Color) -> void:
	RenderingServer.canvas_item_add_polygon(canvas, outline, PackedColorArray([color]))
