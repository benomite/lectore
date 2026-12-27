class_name ParentTheme
extends RefCounted

const BODY_FONT_SIZE: int = 28
const BORDER_WIDTH: int = 2
const RADIUS: int = 12

static func build() -> Theme:
	var theme := Theme.new()
	theme.default_font_size = BODY_FONT_SIZE
	theme.set_color("font_color", "Label", Palette.TEXT)
	for kind: String in ["Button", "OptionButton"]:
		_style_button(theme, kind)
	for kind: String in ["LineEdit", "TextEdit"]:
		_style_field(theme, kind)
	theme.set_stylebox("panel", "PopupMenu", _box(Palette.LABEL_BG, Palette.SEPIA, 8))
	theme.set_color("font_color", "PopupMenu", Palette.TEXT)
	theme.set_color("font_hover_color", "PopupMenu", Palette.TEXT)
	theme.set_stylebox("hover", "PopupMenu", _box(Palette.OCHRE, Palette.OCHRE, 4))
	return theme


static func _style_button(theme: Theme, kind: String) -> void:
	theme.set_stylebox("normal", kind, _box(Palette.LABEL_BG, Palette.SEPIA, RADIUS))
	theme.set_stylebox("hover", kind, _box(Palette.LINDEN.lightened(0.5), Palette.SEPIA, RADIUS))
	theme.set_stylebox("pressed", kind, _box(Palette.OCHRE, Palette.SEPIA, RADIUS))
	theme.set_stylebox("hover_pressed", kind, _box(Palette.OCHRE, Palette.SEPIA, RADIUS))
	theme.set_stylebox("disabled", kind, _box(Palette.PAPER, Palette.RIVER_BLUE, RADIUS))
	theme.set_stylebox("focus", kind, _box(Color(0, 0, 0, 0), Palette.RIVER_BLUE, RADIUS, BORDER_WIDTH + 2))
	for color_name: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		theme.set_color(color_name, kind, Palette.TEXT)
	theme.set_color("font_disabled_color", kind, Palette.SEPIA.lightened(0.4))


static func _style_field(theme: Theme, kind: String) -> void:
	theme.set_stylebox("normal", kind, _box(Palette.LABEL_BG, Palette.SEPIA, RADIUS))
	theme.set_stylebox("focus", kind, _box(Palette.LABEL_BG, Palette.RIVER_BLUE, RADIUS, BORDER_WIDTH + 2))
	theme.set_stylebox("read_only", kind, _box(Palette.PAPER, Palette.RIVER_BLUE, RADIUS))
	theme.set_color("font_color", kind, Palette.TEXT)
	theme.set_color("font_placeholder_color", kind, Palette.SEPIA.lightened(0.5))
	theme.set_color("caret_color", kind, Palette.TEXT)


static func _box(fill: Color, border: Color, radius: int, border_width: int = BORDER_WIDTH) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(border_width)
	box.set_corner_radius_all(radius)
	box.set_content_margin_all(10)
	return box
