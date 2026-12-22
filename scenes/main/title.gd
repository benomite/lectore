class_name TitleScreen
extends Control
## L'écran titre : un gros bouton « Jouer », et dans un coin, discrète, l'entrée de l'espace
## parent (docs/06 « Accès »). Le verrou de l'espace parent est dans la scène qu'il ouvre.

signal play_requested
signal parent_requested

var _play: Button
var _parent: Button


func _ready() -> void:
	var background := ColorRect.new()
	background.color = Palette.PAPER
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(background)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 60)
	center.add_child(column)
	var name_label: WordLabel = preload("res://scenes/ui/word_label.tscn").instantiate()
	name_label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(name_label)
	name_label.text = "Lectore"
	_play = Button.new()
	_play.text = "Jouer"
	_play.custom_minimum_size = Vector2(420, 120)
	_play.add_theme_font_size_override("font_size", 56)
	_play.pressed.connect(func() -> void: play_requested.emit())
	column.add_child(_play)

	# L'entrée parent : petite, sans cadre, dans le coin ; un enfant ne la cherche pas.
	_parent = Button.new()
	_parent.text = "Espace parent"
	_parent.flat = true
	_parent.focus_mode = Control.FOCUS_NONE
	_parent.add_theme_font_size_override("font_size", 20)
	_parent.add_theme_color_override("font_color", Color(Palette.TEXT, 0.55))
	_parent.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 24)
	_parent.pressed.connect(func() -> void: parent_requested.emit())
	add_child(_parent)
	_play.grab_focus()


func play_button() -> Button:
	return _play


func parent_button() -> Button:
	return _parent
