class_name PerforatedFrame
extends Control
## Le cadre vide d'un timbre pas encore gagné : un pointillé de timbre-poste, sans texte, sans chiffre, sans symbole.

const DASH_LENGTH: float = 10.0
const LINE_WIDTH: float = 4.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var inner: Rect2 = Rect2(Vector2.ZERO, size).grow(-LINE_WIDTH)
	var corners: PackedVector2Array = [inner.position, Vector2(inner.end.x, inner.position.y), inner.end, Vector2(inner.position.x, inner.end.y)]
	for i: int in corners.size():
		draw_dashed_line(corners[i], corners[(i + 1) % corners.size()], Color(Palette.SEPIA, 0.6), LINE_WIDTH, DASH_LENGTH)
