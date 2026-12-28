class_name PointedChoices
extends RefCounted

const POINTED_BORDER: int = 9
const POINTED_SHADOW: int = 16
const VACATED_META: StringName = &"vacated"


static func attach(label: WordLabel, on_activated: Callable) -> void:
	label.focus_mode = Control.FOCUS_ALL
	label.mouse_filter = Control.MOUSE_FILTER_STOP
	label.mouse_entered.connect(_aim_at.bind(label))
	label.focus_entered.connect(_set_pointed.bind(label, true))
	label.focus_exited.connect(_set_pointed.bind(label, false))
	label.gui_input.connect(_on_input.bind(label, on_activated))


static func is_activation(event: InputEvent) -> bool:
	if event is InputEventMouseButton:
		return event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	return event.is_action_pressed(&"interact") or event.is_action_pressed(&"ui_accept")


static func vacate(label: WordLabel) -> void:
	label.set_meta(VACATED_META, true)
	label.release_focus()
	label.focus_mode = Control.FOCUS_NONE
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.modulate.a = 0.0
	label.remove_from_group(WordLabel.TARGET_GROUP)
	_set_pointed(label, false)


static func is_vacated(label: WordLabel) -> bool:
	return label.has_meta(VACATED_META)


static func chain(labels: Array[WordLabel]) -> void:
	for index: int in labels.size():
		var label: WordLabel = labels[index]
		label.focus_neighbor_left = label.get_path_to(labels[maxi(index - 1, 0)])
		label.focus_neighbor_right = label.get_path_to(labels[mini(index + 1, labels.size() - 1)])


static func pointed_style(shape: PaperLabel.Shape) -> StyleBoxFlat:
	var style: StyleBoxFlat = PaperLabel.style(shape)
	style.border_color = Palette.TERRACOTTA
	style.set_border_width_all(POINTED_BORDER)
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.4)
	style.shadow_size = POINTED_SHADOW
	style.shadow_offset = Vector2(0, 10)
	return style


static func _aim_at(label: WordLabel) -> void:
	if label.focus_mode != Control.FOCUS_NONE and label.is_inside_tree():
		label.grab_focus()


static func _set_pointed(label: WordLabel, pointed: bool) -> void:
	label.z_index = 1 if pointed else 0
	label.add_theme_stylebox_override(&"panel", pointed_style(label.shape) if pointed else PaperLabel.style(label.shape))


static func _on_input(event: InputEvent, label: WordLabel, on_activated: Callable) -> void:
	if is_activation(event):
		label.accept_event()
		on_activated.call(label)
