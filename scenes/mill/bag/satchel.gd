class_name Satchel
extends CanvasLayer

signal chosen(thing: StringName)
signal closed

const THINGS: Dictionary = {&"notebook": "le carnet", &"crank": "la manivelle", &"cog": "la dent de bois"}
const VEIL: Color = Color(0.29, 0.23, 0.2, 0.32)
const LEATHER: Color = Color(0.72, 0.5, 0.36)
const DARK_LEATHER: Color = Color(0.4, 0.27, 0.21)
const BRASS: Color = Color(1.1, 0.85, 0.45)
const SIZE: Vector3 = Vector3(2.5, 0.9, 0.85)
const HIDE_THICKNESS: float = 0.05
const APART: float = 0.78
const AT_REST: float = 0.74
const HELD_UP: float = 1.28
const FALLS_FROM: float = 2.6
const MOVE_RATE: float = 7.0
const TURN_RATE: float = 0.7
const FONT_SIZE: int = 30
const SHOWN_FOR: float = 2.2
const EYE: Vector3 = Vector3(0.0, 2.75, 3.7)
const LOOKED_AT: Vector3 = Vector3(0.0, 0.62, 0.0)

var held: int = 0

var _contents: Array[StringName] = []
var _pieces: Array[Node3D] = []
var _table: SubViewport = SubViewport.new()
var _eye: Camera3D = Camera3D.new()
var _name_of_the_thing: Label = Label.new()
var _closes_by_itself_in: float = INF


func _init() -> void:
	name = "Satchel"
	layer = 19
	visible = false


func _ready() -> void:
	var veil: ColorRect = ColorRect.new()
	veil.color = VEIL
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(veil)
	_set_the_table()
	_table.add_child(_sewn())
	_write_the_name()


func open(contents: Array[StringName]) -> void:
	_fill_with(contents)
	held = clampi(held, 0, maxi(contents.size() - 1, 0))
	_closes_by_itself_in = INF
	_show_the_inside()


func receive(thing: StringName, contents: Array[StringName]) -> void:
	_fill_with(contents)
	held = contents.find(thing)
	_pieces[held].position.y = FALLS_FROM
	_closes_by_itself_in = SHOWN_FOR
	_show_the_inside()


func hold(index: int) -> void:
	if _contents.is_empty():
		return
	held = posmod(index, _contents.size())
	_name_of_the_thing.text = THINGS[_contents[held]]


func choose(thing: StringName) -> void:
	hold(_contents.find(thing))
	chosen.emit(thing)


func fidget() -> void:
	var piece: Node3D = _pieces[held]
	piece.create_tween().tween_property(piece, "rotation:z", piece.rotation.z - TAU, 0.8).set_trans(Tween.TRANS_SINE)


func close() -> void:
	if visible:
		visible = false
		_table.render_target_update_mode = SubViewport.UPDATE_DISABLED
		closed.emit()


func _process(delta: float) -> void:
	if not visible:
		return
	_closes_by_itself_in -= delta
	if _closes_by_itself_in <= 0.0:
		close()
	for i: int in _pieces.size():
		var is_held: bool = i == held
		_pieces[i].position.y = lerpf(_pieces[i].position.y, HELD_UP if is_held else AT_REST, minf(1.0, MOVE_RATE * delta))
		_pieces[i].rotation.y = _pieces[i].rotation.y + TURN_RATE * delta if is_held else lerp_angle(_pieces[i].rotation.y, 0.0, minf(1.0, MOVE_RATE * delta))


func _input(event: InputEvent) -> void:
	if not visible or event.is_action(&"pause") and not event.is_action(&"cancel"):
		return
	if event is InputEventMouseMotion:
		_hold_what_is_under((event as InputEventMouseMotion).position)
	elif event.is_action_pressed(&"interact") or MillScene.is_click(event):
		_press_on_the_thing()
	elif event.is_action_pressed(&"move_right"):
		hold(held + 1)
	elif event.is_action_pressed(&"move_left"):
		hold(held - 1)
	elif event.is_action_pressed(&"cancel") or event.is_action_pressed(&"map"):
		close()
	get_viewport().set_input_as_handled()


func _press_on_the_thing() -> void:
	if _contents.is_empty() or _closes_by_itself_in < INF:
		close()
	else:
		chosen.emit(_contents[held])


func _hold_what_is_under(pointer: Vector2) -> void:
	for i: int in _pieces.size():
		if absf(_eye.unproject_position(_pieces[i].position).x - pointer.x) < _table.size.x * 0.06:
			hold(i)


func _show_the_inside() -> void:
	_table.size = Vector2i(get_viewport().get_visible_rect().size)
	_table.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	hold(held)
	visible = true


func _fill_with(contents: Array[StringName]) -> void:
	for piece: Node3D in _pieces:
		piece.queue_free()
	_pieces.clear()
	_contents = contents
	_name_of_the_thing.text = ""
	for i: int in contents.size():
		var piece: Node3D = Node3D.new()
		piece.add_child(_likeness_of(contents[i]))
		piece.position = Vector3((i - (contents.size() - 1) * 0.5) * APART, AT_REST, 0.0)
		_table.add_child(piece)
		_pieces.append(piece)


static func _likeness_of(thing: StringName) -> Node3D:
	var likeness: Node3D
	match thing:
		&"crank":
			likeness = Sluice.crank()
			likeness.scale = Vector3.ONE * 1.5
			likeness.position = Vector3(-0.2, 0.0, 0.0)
		&"cog":
			likeness = MillLoft.cog()
			likeness.scale = Vector3.ONE * 2.6
			likeness.rotation = Vector3(0.5, 0.0, 0.3)
		_:
			likeness = _closed_notebook()
	return likeness


static func _closed_notebook() -> Node3D:
	var book: Node3D = Node3D.new()
	book.add_child(Joinery.of(Joinery.PLASTER, Color(0.45, 0.6, 0.78)).board(Vector3(0.5, 0.64, 0.02), Vector3(0.0, 0.0, 0.05)).board(Vector3(0.5, 0.64, 0.02), Vector3(0.0, 0.0, -0.05)).board(Vector3(0.02, 0.64, 0.12), Vector3(-0.25, 0.0, 0.0)).built("Cover"))
	book.add_child(Joinery.of(Joinery.PLASTER, Joinery.CREAM).board(Vector3(0.47, 0.6, 0.08), Vector3.ZERO).built("Pages"))
	book.add_child(Joinery.of(Joinery.PLASTER, Color(0.95, 0.35, 0.3)).board(Vector3(0.05, 0.2, 0.01), Vector3(0.12, -0.36, 0.0)).built("Ribbon"))
	return book


static func _sewn() -> Node3D:
	var bag: Node3D = Node3D.new()
	bag.name = "Bag"
	bag.add_child(Joinery.of(Joinery.PLASTER, LEATHER).piece(SoftLeather.pouch(SIZE, 0.0), Transform3D.IDENTITY) \
			.piece(SoftLeather.flap(SIZE), Transform3D(Basis.IDENTITY, Vector3(0.0, SIZE.y, -SIZE.z * 0.46))).built("Hide"))
	var inside: Joinery = Joinery.of(Joinery.PLASTER, DARK_LEATHER).piece(SoftLeather.pouch(SIZE, HIDE_THICKNESS), Transform3D.IDENTITY)
	for side: float in [-0.7, 0.7]:
		inside.piece(SoftLeather.band(0.17, _down_the_front(side)), Transform3D.IDENTITY)
		inside.piece(SoftLeather.band(0.17, _up_the_flap(side)), Transform3D.IDENTITY)
	for side: float in [-1.0, 1.0]:
		inside.piece(SoftLeather.band(0.16, _along_the_shoulder_strap(side)), Transform3D.IDENTITY)
	bag.add_child(inside.built("Lining"))
	var brass: Joinery = Joinery.of(Joinery.PLASTER, BRASS)
	for side: float in [-0.7, 0.7]:
		brass.board(Vector3(0.23, 0.15, 0.04), Vector3(side, SIZE.y * 0.5, SIZE.z * 0.5 * SoftLeather.bulge(0.5) + 0.07))
	bag.add_child(brass.built("Buckles"))
	return bag


static func _down_the_front(side: float) -> PackedVector3Array:
	var line: PackedVector3Array = []
	for i: int in 9:
		var share: float = i / 8.0
		line.append(Vector3(side, SIZE.y * share, SIZE.z * 0.5 * SoftLeather.bulge(share) + 0.04))
	return line


static func _up_the_flap(side: float) -> PackedVector3Array:
	var line: PackedVector3Array = []
	for i: int in 9:
		line.append(SoftLeather.on_the_flap(i / 8.0, 0.03) + Vector3(side, SIZE.y, -SIZE.z * 0.46))
	return line


static func _along_the_shoulder_strap(side: float) -> PackedVector3Array:
	var line: PackedVector3Array = []
	for i: int in 13:
		var share: float = i / 12.0
		line.append(Vector3(side * (SIZE.x * 0.5 + 0.02 + share * 0.95), SIZE.y * 0.85 - sin(share * PI * 0.62) * 0.95, share * share * 0.8))
	return line


func _set_the_table() -> void:
	_table.name = "Table"
	_table.own_world_3d = true
	_table.transparent_bg = true
	_table.msaa_3d = Viewport.MSAA_4X
	_table.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_table)
	var picture: TextureRect = TextureRect.new()
	picture.texture = _table.get_texture()
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.set_anchors_preset(Control.PRESET_FULL_RECT)
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(picture)
	_eye.fov = 42.0
	_table.add_child(_eye)
	_eye.transform = Transform3D(Basis.looking_at(LOOKED_AT - EYE), EYE)
	var lamp: DirectionalLight3D = DirectionalLight3D.new()
	lamp.rotation_degrees = Vector3(-52.0, 28.0, 0.0)
	lamp.light_color = MillDaylight.MORNING["sun"]
	lamp.light_energy = MillDaylight.MORNING["strength"]
	lamp.shadow_enabled = true
	_table.add_child(lamp)
	var air: WorldEnvironment = WorldEnvironment.new()
	air.environment = Environment.new()
	air.environment.background_mode = Environment.BG_CLEAR_COLOR
	air.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.environment.ambient_light_color = MillDaylight.MORNING["shade"]
	air.environment.ambient_light_energy = 0.9
	_table.add_child(air)


func _write_the_name() -> void:
	var paper: PanelContainer = PanelContainer.new()
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paper.add_theme_stylebox_override(&"panel", DeckledPaper.tinted(Palette.OCHRE, Vector2(28.0, 8.0), 12.0))
	_name_of_the_thing.add_theme_font_size_override(&"font_size", FONT_SIZE)
	_name_of_the_thing.add_theme_color_override(&"font_color", Palette.TEXT)
	paper.add_child(_name_of_the_thing)
	add_child(paper)
	paper.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 70)
	paper.grow_horizontal = Control.GROW_DIRECTION_BOTH
	paper.grow_vertical = Control.GROW_DIRECTION_BEGIN
