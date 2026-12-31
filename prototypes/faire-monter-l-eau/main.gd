class_name Main
extends Node3D
## Essai : est-ce amusant de faire monter l'eau a sa facon, et le comprend-on sans un mot a l'ecran ?

const TICK: float = 0.05
const MOUSE_TURN: float = 0.0028
const STICK_TURN: float = 2.6
const CHESTS_OPEN_AT: float = 0.45
const PULL_SECONDS: float = 3.0
const ARM: float = 3.2
const TILT: float = 0.8
const HANGS: float = 3.0
const RIVER_SHADER: String = "shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
varying vec3 spot;
void vertex() { spot = VERTEX; }
void fragment() {
	float band = sin(spot.x * 1.1 + spot.z * 1.9 + sin(spot.x * 0.7 - TIME * 0.9) * 1.6 - TIME * 1.5);
	ALBEDO = mix(vec3(0.40, 0.59, 0.75), vec3(0.62, 0.77, 0.87), smoothstep(0.86, 0.99, band));
	ROUGHNESS = 1.0;
}"

var works: Waterworks
var hands: Hands
var walker: Walker
var eye: Eye
var ghost: Ghost
var sounds: Sounds

var _views: Dictionary = {}
var _streams: StreamsView
var _pile_views: Array[Node3D] = []
var _lids: Array[Node3D] = []
var _dot: Panel
var _seen: Dictionary = {}
var _owed: float = 0.0
var _pulling: float = 0.0
var _beam: Node3D
var _hung: Node3D
var _hung_rope: MeshInstance3D
var _chests_open: bool = false


func _ready() -> void:
	works = Start.waterworks()
	hands = Hands.new(works)
	hands.piles = Start.piles()
	hands.lever = Start.LEVER
	_light()
	_land()
	for i: int in works.basins.size():
		var garden: GardenView = GardenView.of(works.basins[i], [Vector3(0.0, 3.0, 6.0), Vector3(3.0, 7.0, -8.0), Start.SPRING][i], [4.9, 5.9, 2.0][i], [54, 86, 0][i])
		garden.flowered.connect(func(index: int) -> void: sounds.flower(index))
		add_child(garden)
	_streams = StreamsView.new()
	add_child(_streams)
	_build_the_piles()
	_build_the_lever()
	ghost = Ghost.new()
	add_child(ghost)
	sounds = Sounds.new()
	add_child(sounds)
	walker = Walker.new()
	add_child(walker)
	walker.face(Vector3(1.0, 0.0, -0.7))
	for basin: Basin in works.basins:
		walker.solid.append(Vector3(basin.at.x, Basin.RADIUS + 0.35, basin.at.z))
	eye = Eye.new()
	eye.fov = 58.0
	eye.yaw = -0.72
	add_child(eye)
	eye.make_current()
	_dot = _build_the_dot()
	hands.placed.connect(func(_piece: Piece) -> void: sounds.knock(randf_range(0.9, 1.1)))
	hands.taken.connect(func(_piece: Piece) -> void: sounds.knock(1.4))
	hands.picked_up.connect(func() -> void: sounds.knock(1.25))
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		eye.turn((event as InputEventMouseMotion).relative * MOUSE_TURN)
	elif event is InputEventMouseButton and event.is_pressed():
		var button: MouseButton = (event as InputEventMouseButton).button_index
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		elif button == MOUSE_BUTTON_LEFT:
			act()
		elif button == MOUSE_BUTTON_RIGHT:
			_let_go()
	elif event is InputEventKey and event.is_pressed() and not event.is_echo():
		match (event as InputEventKey).physical_keycode:
			KEY_SPACE, KEY_E, KEY_ENTER:
				act()
			KEY_C, KEY_BACKSPACE:
				_let_go()
			KEY_ESCAPE:
				if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
					Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
				else:
					get_tree().quit()
	elif event is InputEventJoypadButton and event.is_pressed():
		match (event as InputEventJoypadButton).button_index:
			JOY_BUTTON_A:
				act()
			JOY_BUTTON_B:
				_let_go()


func act() -> void:
	if _seen.get("does", "") == "pull":
		if _pulling <= 0.0:
			_pulling = PULL_SECONDS
			sounds.knock(0.7)
		return
	hands.act(_seen)


func _let_go() -> void:
	if hands.holding >= 0:
		sounds.knock(0.8)
	hands.let_go()


func _process(delta: float) -> void:
	delta = minf(delta, 0.1)
	eye.turn(_stick(JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y) * STICK_TURN * delta)
	walker.walk(Basis(Vector3.UP, eye.yaw) * _walk_wanted(), delta)
	eye.follow(walker.position, delta)
	_pull_the_lever(delta)
	_owed += delta
	while _owed >= TICK:
		_owed -= TICK
		works.live(TICK)
	_look(delta)
	_sync_the_views()
	_streams.show_all(works.streams, delta)
	if not _chests_open and works.basins[0].bloom() > CHESTS_OPEN_AT:
		open_the_chests()
	var flowing: float = 0.0
	for stream: Dictionary in works.streams:
		flowing += stream["flow"] / (1.0 + walker.position.distance_to(stream["to"]) * 0.2)
	sounds.listen(maxf(0.0, walker.position.y), flowing, delta)


func open_the_chests() -> void:
	_chests_open = true
	for pile: Dictionary in hands.piles:
		pile["open"] = true
	for lid: Node3D in _lids:
		create_tween().tween_property(lid, "rotation:x", -1.9, 1.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for i: int in hands.piles.size():
		var shown: Node3D = _pile_views[i]
		if not shown.visible:
			shown.visible = true
			var rest: float = shown.position.y
			shown.position.y -= 0.6
			create_tween().tween_property(shown, "position:y", rest, 1.4).set_trans(Tween.TRANS_SINE)
	sounds.knock(0.55)


func _look(delta: float) -> void:
	_seen = hands.look(eye.position, -eye.basis.z, walker.position)
	ghost.show_what(hands.holding, _seen, delta)
	walker.hold(hands.holding, hands.left)
	for i: int in hands.piles.size():
		var aimed: bool = _seen.get("does", "") == "grab" and _seen["pile"] == hands.piles[i]
		_pile_views[i].scale = _pile_views[i].scale.lerp(Vector3.ONE * (1.18 if aimed else 1.0), 0.25)
	for piece: Piece in _views:
		var aimed: bool = _seen.get("piece", null) == piece
		if aimed != _views[piece].get_meta("aimed", false):
			_views[piece].set_meta("aimed", aimed)
			(_views[piece] as PieceView).glow(aimed, _seen.get("ok", false))
	_dot.modulate.a = lerpf(_dot.modulate.a, 0.25 if _seen.is_empty() else 0.9, 0.2)


func _sync_the_views() -> void:
	for piece: Piece in works.pieces:
		if not _views.has(piece):
			_views[piece] = PieceView.of(piece)
			add_child(_views[piece])
	for piece: Piece in _views.keys():
		if not piece in works.pieces:
			_views[piece].queue_free()
			_views.erase(piece)


func _pull_the_lever(delta: float) -> void:
	works.poured_by_hand = {}
	if _pulling > 0.0:
		_pulling -= delta
	# le seau remonte de la riviere, passe au-dessus de la rigole, se vide, et revient
	var share: float = 1.0 - maxf(0.0, _pulling) / PULL_SECONDS
	var up: float = smoothstep(0.0, 0.3, share) * smoothstep(1.0, 0.85, share)
	var around: float = smoothstep(0.25, 0.5, share) * smoothstep(0.92, 0.7, share)
	var emptying: bool = share > 0.5 and share < 0.68
	if emptying:
		works.poured_by_hand = {"at": Start.lever_pours_at(), "flow": 2.6}
	_beam.rotation = Vector3(lerpf(TILT, -TILT, up), around * PI, 0.0)
	var tip: Vector3 = _beam.to_global(Vector3(0.0, 0.0, ARM))
	_hung.position = tip + Vector3.DOWN * HANGS
	_hung.rotation.x = lerpf(_hung.rotation.x, -1.9 if emptying else 0.0, minf(1.0, delta * 8.0))
	(_hung.get_child(1) as Node3D).visible = share > 0.05 and share < 0.62
	_hung_rope.position = tip + Vector3.DOWN * HANGS * 0.5


func _walk_wanted() -> Vector3:
	var way: Vector2 = _stick(JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y)
	way.x += float(_down(KEY_D, KEY_RIGHT)) - float(_down(KEY_A, KEY_LEFT))
	way.y += float(_down(KEY_S, KEY_DOWN)) - float(_down(KEY_W, KEY_UP))
	return Vector3(way.x, 0.0, way.y).limit_length(1.0)


static func _down(letter: Key, arrow: Key) -> bool:
	return Input.is_physical_key_pressed(letter) or Input.is_physical_key_pressed(arrow)


static func _stick(across: JoyAxis, along: JoyAxis) -> Vector2:
	var tilt: Vector2 = Vector2.ZERO
	for pad: int in Input.get_connected_joypads():
		tilt += Vector2(Input.get_joy_axis(pad, across), Input.get_joy_axis(pad, along))
	return tilt if tilt.length() > 0.18 else Vector2.ZERO


func _light() -> void:
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation = Vector3(-0.85, -0.75, 0.0)
	sun.light_color = Color("ffe9c4")
	sun.light_energy = 0.6
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 55.0
	sun.shadow_bias = 0.06
	add_child(sun)
	var air: Environment = Environment.new()
	air.background_mode = Environment.BG_COLOR
	air.background_color = Color("d6e3e6")
	air.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.ambient_light_color = Color("b9c6dc")
	air.ambient_light_energy = 0.42
	air.fog_enabled = true
	air.fog_light_color = Color("d6e3e6")
	air.fog_density = 0.006
	var world: WorldEnvironment = WorldEnvironment.new()
	world.environment = air
	add_child(world)


func _land() -> void:
	var ground: MeshInstance3D = MeshInstance3D.new()
	ground.mesh = Hill.mesh()
	var paint: StandardMaterial3D = StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.roughness = 1.0
	paint.metallic_specular = 0.0
	ground.material_override = paint
	add_child(ground)
	var river: MeshInstance3D = MeshInstance3D.new()
	var sheet: PlaneMesh = PlaneMesh.new()
	sheet.size = Vector2(220.0, 220.0)
	river.mesh = sheet
	var flow: ShaderMaterial = ShaderMaterial.new()
	flow.shader = Shader.new()
	flow.shader.code = RIVER_SHADER
	river.material_override = flow
	river.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(river)
	_tree(Vector3(6.4, 0.0, -10.2), 1.5, Color("6f9d45"))
	for spot: Array in [[-21, 9], [-25, 1], [-24, -20], [-8, -22], [5, -24], [13, -24], [23, -10], [25, 3], [22, 12], [14, 22], [2, 24], [-12, 24], [-24, 24], [-27, -10]]:
		_tree(Vector3(spot[0], 0.0, spot[1]), 1.0 + absf(sin(spot[0])) * 0.5, Color("9aa866").lerp(Color("c2a868"), absf(cos(spot[1]))))


func _tree(at: Vector3, size: float, leaves: Color) -> void:
	var foot: Vector3 = Hill.ground(at)
	Craft.tube(self, foot + Vector3.DOWN * 0.2, foot + Vector3.UP * 1.7 * size, 0.17 * size, Craft.DARK_WOOD, 0.1 * size)
	Craft.ball(self, 1.05 * size, foot + Vector3.UP * 2.3 * size, leaves)
	Craft.ball(self, 0.75 * size, foot + Vector3(0.7, 1.9, 0.3) * size, leaves.darkened(0.06))
	Craft.ball(self, 0.7 * size, foot + Vector3(-0.6, 2.0, -0.4) * size, leaves.lightened(0.06))


func _build_the_piles() -> void:
	for pile: Dictionary in hands.piles:
		var shown: Node3D = PieceView.sample(pile["kind"])
		shown.position = pile["at"] + Vector3.UP * 0.1
		add_child(shown)
		_pile_views.append(shown)
		if pile["open"]:
			Craft.box(self, Vector3(1.9, 0.9, 0.9), pile["at"] + Vector3.DOWN * 0.34, Craft.DARK_WOOD)
			continue
		shown.visible = false
		for side: float in [-1.0, 1.0]:
			Craft.box(self, Vector3(1.5, 0.5, 0.07), pile["at"] + Vector3(0.0, 0.25, side * 0.45), Craft.DARK_WOOD)
			Craft.box(self, Vector3(0.07, 0.5, 0.9), pile["at"] + Vector3(side * 0.75, 0.25, 0.0), Craft.DARK_WOOD)
		var lid: Node3D = Node3D.new()
		lid.position = pile["at"] + Vector3(0.0, 0.52, -0.45)
		add_child(lid)
		Craft.box(lid, Vector3(1.6, 0.09, 1.0), Vector3(0.0, 0.0, 0.47), Craft.WOOD)
		_lids.append(lid)


func _build_the_lever() -> void:
	var foot: Vector3 = Start.LEVER
	var top: Vector3 = Vector3(-4.4, 5.2, 14.2)
	Craft.tube(self, Hill.ground(top) + Vector3.DOWN * 0.2, top, 0.13, Craft.DARK_WOOD, 0.09)
	_beam = Node3D.new()
	_beam.position = top
	add_child(_beam)
	Craft.tube(_beam, Vector3(0.0, 0.0, -1.6), Vector3(0.0, 0.0, ARM), 0.08, Craft.WOOD)
	Craft.ball(_beam, 0.38, Vector3(0.0, 0.0, -1.6), Craft.STONE)
	_hung_rope = Craft.tube(self, Vector3.ZERO, Vector3.UP * HANGS, 0.03, Craft.ROPE)
	_hung = PieceView.bucket(self)
	Craft.tube(self, foot, foot + Vector3.UP * 1.1, 0.06, Craft.WOOD)
	Craft.ball(self, 0.13, foot + Vector3.UP * 1.15, Color("c8593c"))


func _build_the_dot() -> Panel:
	var layer: CanvasLayer = CanvasLayer.new()
	add_child(layer)
	var middle: CenterContainer = CenterContainer.new()
	middle.set_anchors_preset(Control.PRESET_FULL_RECT)
	middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(middle)
	var dot: Panel = Panel.new()
	dot.custom_minimum_size = Vector2(9.0, 9.0)
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var round_shape: StyleBoxFlat = StyleBoxFlat.new()
	round_shape.bg_color = Color("fffbf0")
	round_shape.set_corner_radius_all(5)
	round_shape.set_border_width_all(1)
	round_shape.border_color = Color(0.29, 0.23, 0.2, 0.6)
	dot.add_theme_stylebox_override("panel", round_shape)
	middle.add_child(dot)
	return dot
