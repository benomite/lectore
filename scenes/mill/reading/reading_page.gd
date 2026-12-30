class_name ReadingPage
extends CanvasLayer

signal closed

const SHEET_WIDTH: float = 940.0
const MARGIN: Vector2 = Vector2(84.0, 56.0)
const FONT_SIZE: int = 38
const LINE_SPACING: int = 4
const VEIL: Color = Color(0.29, 0.23, 0.2, 0.22)
const DOT_RADIUS: float = 6.0
const DOT_GAP: float = 26.0
const CENTERED_HANDS: Array[String] = ["carved", "printed"]

var pages: Array[Dictionary] = []
var at: int = 0

var _sheet: PanelContainer
var _words: Label
var _dots: Control


func _init() -> void:
	layer = 20
	visible = false


func _ready() -> void:
	var veil: ColorRect = ColorRect.new()
	veil.color = VEIL
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(veil)
	var middle: CenterContainer = CenterContainer.new()
	middle.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(middle)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 34)
	middle.add_child(column)
	_sheet = PanelContainer.new()
	column.add_child(_sheet)
	_words = Label.new()
	_words.custom_minimum_size.x = SHEET_WIDTH - 2.0 * MARGIN.x
	_words.autowrap_mode = TextServer.AUTOWRAP_WORD
	_words.add_theme_font_size_override(&"font_size", FONT_SIZE)
	_words.add_theme_color_override(&"font_color", Palette.TEXT)
	_words.add_theme_constant_override(&"line_spacing", LINE_SPACING)
	_sheet.add_child(_words)
	_dots = Control.new()
	_dots.custom_minimum_size.y = DOT_RADIUS * 2.0
	_dots.draw.connect(_draw_the_dots)
	column.add_child(_dots)


func open(written: Array[Dictionary], first: int = 0) -> void:
	pages = written
	visible = true
	turn_to(first)


func turn_to(page: int) -> void:
	at = clampi(page, 0, pages.size() - 1)
	var hand: String = pages[at]["hand"]
	_words.text = pages[at]["words"]
	_words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if hand in CENTERED_HANDS else HORIZONTAL_ALIGNMENT_LEFT
	_sheet.add_theme_stylebox_override(&"panel", DeckledPaper.tinted(MillStory.WASHES[hand], MARGIN))
	_dots.queue_redraw()


func next() -> void:
	if at + 1 < pages.size():
		turn_to(at + 1)
	else:
		close()


func close() -> void:
	visible = false
	closed.emit()


func sheet_size() -> Vector2:
	return _sheet.get_combined_minimum_size()


func _input(event: InputEvent) -> void:
	if not visible or event is InputEventMouseMotion or event.is_action(&"pause") and not event.is_action(&"cancel"):
		return
	if event.is_action_pressed(&"interact") or MillScene.is_click(event):
		next()
	elif event.is_action_pressed(&"move_right"):
		turn_to(at + 1)
	elif event.is_action_pressed(&"move_left"):
		turn_to(at - 1)
	elif event.is_action_pressed(&"cancel") or event.is_action_pressed(&"map"):
		close()
	get_viewport().set_input_as_handled()


func _draw_the_dots() -> void:
	if pages.size() < 2:
		return
	var gap: float = minf(DOT_GAP, SHEET_WIDTH / pages.size())
	var start: float = _dots.size.x * 0.5 - gap * (pages.size() - 1) * 0.5
	for i: int in pages.size():
		_dots.draw_circle(Vector2(start + gap * i, DOT_RADIUS), DOT_RADIUS if i == at else DOT_RADIUS * 0.6, Palette.LABEL_BG if i == at else Color(Palette.LABEL_BG, 0.65))
