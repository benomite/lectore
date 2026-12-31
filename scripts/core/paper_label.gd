class_name PaperLabel
extends RefCounted

enum Shape { LABEL, TAG, LETTER, SIGN, BUBBLE, NOTE, BARE }

const EDGE_WIDTH: int = 3
const EDGE_WASH: Color = Color(0.62, 0.45, 0.28, 0.45)
const SHADOW: Color = Color(0.29, 0.23, 0.2, 0.28)
const MARGIN_X: float = 24.0
const MARGIN_Y: float = 10.0
const SIGN_MARGIN: Vector2 = Vector2(16.0, 6.0)
const SIGN_CORNER: float = 10.0
const BUBBLE_MARGIN: Vector2 = Vector2(38.0, 20.0)
const NOTE_MARGIN: Vector2 = Vector2(MARGIN_X, MARGIN_Y)
const ROOMY_MARGIN_X: float = 48.0
const ROOMY_MARGIN_Y: float = 40.0


static func roomy_style(shape: Shape) -> StyleBoxFlat:
	var box: StyleBoxFlat = style(shape)
	box.content_margin_left = ROOMY_MARGIN_X
	box.content_margin_right = ROOMY_MARGIN_X
	box.content_margin_top = ROOMY_MARGIN_Y
	box.content_margin_bottom = ROOMY_MARGIN_Y
	return box


static func sheet(shape: Shape, wash: Color = Palette.OCHRE) -> StyleBox:
	match shape:
		Shape.BARE:
			return StyleBoxEmpty.new()
		Shape.LABEL:
			return PaintedPlank.with_margin(Vector2(MARGIN_X, MARGIN_Y))
		Shape.SIGN:
			return DeckledPaper.tinted(wash, SIGN_MARGIN, SIGN_CORNER)
		Shape.BUBBLE:
			return DeckledPaper.tinted(wash, BUBBLE_MARGIN)
		Shape.NOTE:
			return DeckledPaper.tinted(wash, NOTE_MARGIN)
	return style(shape)


static func style(shape: Shape) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Palette.LABEL_BG
	box.border_color = EDGE_WASH
	box.set_border_width_all(EDGE_WIDTH)
	box.anti_aliasing = true
	box.shadow_color = SHADOW
	box.shadow_size = 7
	box.shadow_offset = Vector2(0, 4)
	box.content_margin_left = MARGIN_X
	box.content_margin_right = MARGIN_X
	box.content_margin_top = MARGIN_Y
	box.content_margin_bottom = MARGIN_Y
	_round_corners(box, shape)
	return box


static func contrast_ratio(ink: Color, paper: Color) -> float:
	var ink_light: float = _relative_luminance(ink)
	var paper_light: float = _relative_luminance(paper)
	return (maxf(ink_light, paper_light) + 0.05) / (minf(ink_light, paper_light) + 0.05)


static func _round_corners(box: StyleBoxFlat, shape: Shape) -> void:
	match shape:
		Shape.TAG:
			box.corner_radius_top_left = 26
			box.corner_radius_bottom_left = 26
			box.corner_radius_top_right = 6
			box.corner_radius_bottom_right = 6
		Shape.LETTER:
			box.set_corner_radius_all(4)
		_:
			box.set_corner_radius_all(14)


static func _relative_luminance(color: Color) -> float:
	return 0.2126 * _linear(color.r) + 0.7152 * _linear(color.g) + 0.0722 * _linear(color.b)


static func _linear(channel: float) -> float:
	return channel / 12.92 if channel <= 0.03928 else pow((channel + 0.055) / 1.055, 2.4)
