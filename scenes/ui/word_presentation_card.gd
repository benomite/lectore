class_name WordPresentationCard
extends Control
## La carte qui présente un mot de la semaine (#344) : son image peinte (quand la fiche en a une), le mot en
## syllabes colorées, la phrase du village qui dit ce qu'il veut dire, l'astuce pour l'écrire. Tout est écrit
## sur des WordLabel (lus par le bouton de lecture). `Continuer` la ferme (bouton d'action ou clic).

signal closed

const WORD_LABEL: PackedScene = preload("res://scenes/ui/word_label.tscn")
const PICTURE_SIZE: Vector2 = Vector2(420.0, 420.0)
const WORD_FONT_SIZE: int = 72
const TEXT_FONT_SIZE: int = 36
const TEXT_MAX_WIDTH: float = 1150.0
const SEPARATION: int = 18
## Délai avant que `Continuer` réponde : un appui de trop ne ferme pas la carte sans qu'on l'ait vue.
var min_show_s: float = 1.0

var _opened_ms: int = 0
var _picture: TextureRect
var _word: WordLabel
var _meaning: WordLabel
var _tip: WordLabel
var _continue: WordLabel


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	var backdrop := ColorRect.new()
	backdrop.name = "Backdrop"
	backdrop.color = Color(Palette.PAPER, 0.97)
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.anchor_left = Doorstep.EXERCISE_FRAME.position.x
	add_child(backdrop)
	var column := VBoxContainer.new()
	column.name = "Column"
	column.set_anchors_preset(Control.PRESET_FULL_RECT)
	column.anchor_left = Doorstep.EXERCISE_FRAME.position.x
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override(&"separation", SEPARATION)
	add_child(column)
	_picture = TextureRect.new()
	_picture.name = "Picture"
	_picture.custom_minimum_size = PICTURE_SIZE
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_picture.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(_picture)
	_word = _add_label(column, "Word", WORD_FONT_SIZE)
	_word.colored_syllables = true
	_meaning = _add_label(column, "Meaning", TEXT_FONT_SIZE)
	_tip = _add_label(column, "Tip", TEXT_FONT_SIZE)
	_continue = _add_label(column, "Continue", TEXT_FONT_SIZE)
	_continue.focus_mode = Control.FOCUS_ALL
	_continue.mouse_filter = Control.MOUSE_FILTER_STOP
	_continue.gui_input.connect(_on_continue_input)


func _add_label(parent: Control, label_name: String, font_size: int) -> WordLabel:
	var label: WordLabel = WORD_LABEL.instantiate() as WordLabel
	label.name = label_name
	label.max_width = TEXT_MAX_WIDTH
	label.set_font_size(font_size)
	label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	parent.add_child(label)
	return label


## Montre `presentation` (WordPresentation.of) ; `continue_text` est le texte du bouton.
func show_word(presentation: Dictionary, continue_text: String) -> void:
	var texture: Texture2D = WordPresentation.picture_of(presentation)
	_picture.texture = texture
	_picture.visible = texture != null
	_word.syllables = presentation["syllables"]
	_word.text = str(presentation["word"])
	_meaning.text = str(presentation["meaning"])
	_meaning.visible = _meaning.text != ""
	_tip.text = str(presentation["tip"])
	_tip.visible = _tip.text != ""
	_continue.text = continue_text
	visible = true
	_opened_ms = Time.get_ticks_msec()
	if is_inside_tree():
		_continue.grab_focus()


func close() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


## Le rectangle (en pixels d'écran) où la carte se pose : toujours le même, à droite de l'habitant et du facteur.
func card_rect() -> Rect2:
	return (get_node("Backdrop") as Control).get_global_rect()


func picture_visible() -> bool:
	return visible and _picture.visible


func word_text() -> String:
	return _word.text if visible else ""


func syllables_shown() -> PackedStringArray:
	return _word.syllables if visible else PackedStringArray()


func meaning_text() -> String:
	return _meaning.text if visible and _meaning.visible else ""


func tip_text() -> String:
	return _tip.text if visible and _tip.visible else ""


func _on_continue_input(event: InputEvent) -> void:
	var clicked: bool = event is InputEventMouseButton and event.pressed \
		and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT
	if not (clicked or event.is_action_pressed(&"interact") or event.is_action_pressed(&"ui_accept")):
		return
	_continue.accept_event()
	if float(Time.get_ticks_msec() - _opened_ms) / 1000.0 >= min_show_s:
		close()
