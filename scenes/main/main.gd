class_name Main
extends Node
## Scène de départ. Elle porte aussi l'accès minimal à l'espace parent (docs/06) : la touche F10
## ouvre le réglage du son, F10 ou Échap le referment. Ce n'est pas un bouton du jeu : l'enfant ne
## le voit pas (invariant 8, contrôles minimalistes) ; le parent le connaît.

const AUDIO_SETTINGS: PackedScene = preload("res://scenes/parent/audio_settings.tscn")
const PARENT_KEY: Key = KEY_F10

## Le réglage ouvert, ou null.
var parent_panel: CanvasLayer = null


func is_parent_open() -> bool:
	return parent_panel != null


func toggle_parent() -> void:
	if parent_panel != null:
		parent_panel.queue_free()
		parent_panel = null
		return
	parent_panel = CanvasLayer.new()
	parent_panel.layer = 50
	var frame := PanelContainer.new()
	frame.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	frame.grow_horizontal = Control.GROW_DIRECTION_BOTH
	frame.grow_vertical = Control.GROW_DIRECTION_BOTH
	var margin := MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 32)
	frame.add_child(margin)
	margin.add_child(AUDIO_SETTINGS.instantiate())
	parent_panel.add_child(frame)
	add_child(parent_panel)


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.physical_keycode == PARENT_KEY or (key.physical_keycode == KEY_ESCAPE and is_parent_open()):
		toggle_parent()
		get_viewport().set_input_as_handled()
