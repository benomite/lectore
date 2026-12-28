class_name PointerFrame
extends RefCounted
## Ce que l'enfant vise ou tient se voit sans doute possible : un gros cadre terracotta, un peu plus
## grand, au-dessus des voisins ; tenu, il est en plus soulevé par une ombre. Tout passe par le style,
## l'échelle et l'ordre de dessin : jamais par la place d'un élément dans la page.
## Une étiquette visée est aussi celle que lit le bouton de lecture (ReadAloud).

const POINTED_META: StringName = &"pointer_frame_pointed"
const BASE_STYLE_META: StringName = &"pointer_frame_base_style"
const PIVOT_WIRED_META: StringName = &"pointer_frame_pivot_wired"
const SORT_WIRED_META: StringName = &"pointer_frame_sort_wired"
const SCALE_META: StringName = &"pointer_frame_scale"
const POINTED_BORDER: int = 8
const HELD_BORDER: int = 10
const POINTED_SCALE: float = 1.08
const HELD_SCALE: float = 1.18
const SHADOW_COLOR: Color = Color(0.0, 0.0, 0.0, 0.4)
const SHADOW_SIZE: int = 18
const SHADOW_OFFSET: Vector2 = Vector2(0, 14)


static func apply(control: Control, pointed: bool, held: bool = false) -> void:
	if not control.has_meta(BASE_STYLE_META):
		control.set_meta(BASE_STYLE_META, control.get_theme_stylebox(&"panel"))
	_keep_pivot_centred(control)
	control.set_meta(POINTED_META, pointed or held)
	var base: StyleBox = control.get_meta(BASE_STYLE_META) as StyleBox
	if (pointed or held) and base is StyleBoxFlat:
		control.add_theme_stylebox_override(&"panel", _framed(base as StyleBoxFlat, held))
	else:
		control.add_theme_stylebox_override(&"panel", base)
	control.set_meta(SCALE_META, HELD_SCALE if held else POINTED_SCALE if pointed else 1.0)
	_keep_scale_through_sorts(control)
	_show_scale(control)
	control.z_index = 1 if pointed or held else 0


static func is_pointed(control: Control) -> bool:
	return control.has_meta(POINTED_META) and bool(control.get_meta(POINTED_META))


static func _framed(base: StyleBoxFlat, held: bool) -> StyleBoxFlat:
	var style: StyleBoxFlat = base.duplicate() as StyleBoxFlat
	style.content_margin_left = base.get_margin(SIDE_LEFT)
	style.content_margin_right = base.get_margin(SIDE_RIGHT)
	style.content_margin_top = base.get_margin(SIDE_TOP)
	style.content_margin_bottom = base.get_margin(SIDE_BOTTOM)
	style.border_color = Palette.TERRACOTTA
	style.set_border_width_all(HELD_BORDER if held else POINTED_BORDER)
	if held:
		style.shadow_color = SHADOW_COLOR
		style.shadow_size = SHADOW_SIZE
		style.shadow_offset = SHADOW_OFFSET
	return style


static func _show_scale(control: Control) -> void:
	control.pivot_offset = control.size / 2.0
	control.scale = Vector2.ONE * float(control.get_meta(SCALE_META))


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
	control.resized.connect(func() -> void: control.pivot_offset = control.size / 2.0)
