class_name NotebookTag
extends PanelContainer

const FONT_SIZE: int = 26
const AWAY: float = 28.0

var _words: Label


func _ready() -> void:
	name = "NotebookTag"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override(&"panel", DeckledPaper.tinted(Palette.OCHRE, Vector2(22.0, 10.0), 12.0))
	_words = Label.new()
	_words.add_theme_font_size_override(&"font_size", FONT_SIZE)
	_words.add_theme_color_override(&"font_color", Palette.TEXT)
	add_child(_words)
	InputHints.device_changed.connect(_name_the_key.unbind(1))
	_name_the_key()
	set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, int(AWAY))
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	grow_vertical = Control.GROW_DIRECTION_BEGIN


func _name_the_key() -> void:
	_words.text = "Carnet (%s)" % InputHints.glyph(&"map")
