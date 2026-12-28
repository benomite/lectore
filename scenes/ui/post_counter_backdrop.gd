class_name PostCounterBackdrop
extends Control
## Le guichet du bureau de poste, peint à plat : le mur chaud avec ses casiers, puis le comptoir de bois
## où se posent la carte de tournée et la lettre. `counter_top` est la hauteur (en pixels) où commence le comptoir.

const WALL: Color = Color("#E9D2A6")
const WALL_SHADE: Color = Color("#D9BC8A")
const PIGEONHOLE: Color = Color("#B98B5B")
const PIGEONHOLE_DEPTH: Color = Color("#7A5A3C")
const COUNTER_WOOD: Color = Color("#B07A4A")
const COUNTER_EDGE: Color = Color("#7A5230")
const COUNTER_GRAIN: Color = Color("#9A683C")
const SHELF_TOP: float = 0.06
const SHELF_BOTTOM: float = 0.34
const SHELF_COLUMNS: int = 9
const SHELF_ROWS: int = 2
const EDGE_HEIGHT: float = 14.0
const GRAIN_LINES: int = 5

var counter_top: float = 600.0:
	set(value):
		counter_top = value
		queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), WALL)
	draw_rect(Rect2(0.0, counter_top - 90.0, size.x, 90.0), WALL_SHADE)
	_draw_pigeonholes()
	var counter: Rect2 = Rect2(0.0, counter_top, size.x, size.y - counter_top)
	draw_rect(counter, COUNTER_WOOD)
	draw_rect(Rect2(0.0, counter_top, size.x, EDGE_HEIGHT), COUNTER_EDGE)
	for line: int in GRAIN_LINES:
		var y: float = counter_top + EDGE_HEIGHT + (counter.size.y - EDGE_HEIGHT) * float(line + 1) / float(GRAIN_LINES + 1)
		draw_line(Vector2(0.0, y), Vector2(size.x, y), COUNTER_GRAIN, 3.0)


func _draw_pigeonholes() -> void:
	var top: float = size.y * SHELF_TOP
	var bottom: float = minf(size.y * SHELF_BOTTOM, counter_top - 120.0)
	var cell: Vector2 = Vector2(size.x / float(SHELF_COLUMNS), (bottom - top) / float(SHELF_ROWS))
	for row: int in SHELF_ROWS:
		for column: int in SHELF_COLUMNS:
			var hole: Rect2 = Rect2(Vector2(column, row) * cell, cell).grow(-8.0)
			draw_rect(hole, PIGEONHOLE_DEPTH)
			draw_rect(Rect2(hole.position + Vector2(0.0, 10.0), hole.size - Vector2(0.0, 10.0)), PIGEONHOLE)
