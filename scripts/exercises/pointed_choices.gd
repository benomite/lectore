class_name PointedChoices
extends RefCounted

const POINTED_BORDER: int = 9
const POINTED_SHADOW: int = 16
const POINTED_SCALE: float = 1.08
const SHADOW_COLOR: Color = Color(0.0, 0.0, 0.0, 0.4)
const SHADOW_OFFSET: Vector2 = Vector2(0, 10)
const VACATED_META: StringName = &"vacated"
const POINTED_META: StringName = &"pointed_choice"
const BASE_STYLE_META: StringName = &"pointed_choice_base_style"
const PIVOT_WIRED_META: StringName = &"pointed_choice_pivot_wired"
const SORT_WIRED_META: StringName = &"pointed_choice_sort_wired"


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


static func apply(control: Control, pointed: bool) -> void:
	_keep_pivot_centred(control)
	var was_pointed: bool = is_pointed(control)
	if pointed and not was_pointed:
		control.set_meta(BASE_STYLE_META, control.get_theme_stylebox(&"panel"))
		var base: StyleBox = control.get_meta(BASE_STYLE_META) as StyleBox
		if base is PaintedPlank:
			control.add_theme_stylebox_override(&"panel", (base as PaintedPlank).when_pointed())
		elif base is StyleBoxFlat:
			control.add_theme_stylebox_override(&"panel", _framed(base as StyleBoxFlat))
	elif was_pointed and not pointed:
		control.add_theme_stylebox_override(&"panel", control.get_meta(BASE_STYLE_META) as StyleBox)
	control.set_meta(POINTED_META, pointed)
	_keep_scale_through_sorts(control)
	_show_scale(control)
	control.z_index = 1 if pointed else 0


static func is_pointed(control: Control) -> bool:
	return control.has_meta(POINTED_META) and bool(control.get_meta(POINTED_META))


static func _framed(base: StyleBoxFlat) -> StyleBoxFlat:
	var style: StyleBoxFlat = base.duplicate() as StyleBoxFlat
	style.content_margin_left = base.get_margin(SIDE_LEFT)
	style.content_margin_right = base.get_margin(SIDE_RIGHT)
	style.content_margin_top = base.get_margin(SIDE_TOP)
	style.content_margin_bottom = base.get_margin(SIDE_BOTTOM)
	style.border_color = Palette.TERRACOTTA
	style.set_border_width_all(POINTED_BORDER)
	style.shadow_color = SHADOW_COLOR
	style.shadow_size = POINTED_SHADOW
	style.shadow_offset = SHADOW_OFFSET
	return style


static func _show_scale(control: Control) -> void:
	control.pivot_offset = control.size / 2.0
	control.scale = Vector2.ONE * (POINTED_SCALE if is_pointed(control) else 1.0)


static func _keep_scale_through_sorts(control: Control) -> void:
	var container: Container = control.get_parent() as Container
	if container == null or control.has_meta(SORT_WIRED_META):
		return
	control.set_meta(SORT_WIRED_META, true)
	var framed: WeakRef = weakref(control)
	container.sort_children.connect(func() -> void:
		var still_framed: Control = framed.get_ref() as Control
		if still_framed != null and still_framed.get_parent() == container:
			_show_scale(still_framed))


static func _keep_pivot_centred(control: Control) -> void:
	control.pivot_offset = control.size / 2.0
	if control.has_meta(PIVOT_WIRED_META):
		return
	control.set_meta(PIVOT_WIRED_META, true)
	var framed: WeakRef = weakref(control)
	control.resized.connect(func() -> void:
		var still_framed: Control = framed.get_ref() as Control
		if still_framed != null:
			still_framed.pivot_offset = still_framed.size / 2.0)


static func _aim_at(label: WordLabel) -> void:
	if label.focus_mode != Control.FOCUS_NONE and label.is_inside_tree():
		label.grab_focus()


static func _set_pointed(label: WordLabel, pointed: bool) -> void:
	apply(label, pointed)


static func _on_input(event: InputEvent, label: WordLabel, on_activated: Callable) -> void:
	if is_activation(event):
		label.accept_event()
		on_activated.call(label)
