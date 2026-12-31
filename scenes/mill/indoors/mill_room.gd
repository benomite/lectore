class_name MillRoom
extends Node3D

const SIZE: Vector2 = Vector2(7.0, 5.5)
const SIDES: Dictionary = {&"north": Vector2(0, -1), &"south": Vector2(0, 1), &"west": Vector2(-1, 0), &"east": Vector2(1, 0)}
const FLOOR_BOARDS: Texture2D = preload("res://assets/art/faces/wall_wood_v1.png")
const DARKNESS: Color = Color("#4B3A33")
const DARKNESS_SIZE: float = 34.0
const DEEPEST_PIECE: float = 1.05
const DAYLIGHT: Color = Color("#FFF3CF")
const WARM_LIGHT: Color = Color(1.0, 0.84, 0.62)

var walls: Dictionary = {}


func _init() -> void:
	for side: StringName in SIDES:
		var wall: Node3D = Node3D.new()
		wall.name = String(side).capitalize()
		walls[side] = wall
		add_child(wall)


func _process(_delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera != null and camera.global_position.distance_to(global_position) < DARKNESS_SIZE:
		stand_open_to(camera.global_position)


func stand_open_to(seen_from: Vector3) -> void:
	var eye: Vector3 = to_local(seen_from)
	for side: StringName in SIDES:
		(walls[side] as Node3D).visible = Vector2(eye.x, eye.z).dot(SIDES[side]) < _reach(side) - DEEPEST_PIECE


func raise(wall_height: float, painting: Texture2D, tint: Color) -> void:
	var paint: ShaderMaterial = PaintedFace.material(PaintedFace.WALL, painting, 2.6)
	paint.set_shader_parameter(&"tint", tint)
	var barriers: Array[CollisionShape3D] = []
	for side: StringName in SIDES:
		var out: Vector2 = SIDES[side]
		var wide: float = SIZE.x if out.x == 0.0 else SIZE.y
		var face: QuadMesh = QuadMesh.new()
		face.size = Vector2(wide, wall_height)
		add_child(_plane(face, paint, Transform3D(_facing_in(side), against(side, 0.0, wall_height * 0.5, 0.0))))
		var barrier: CollisionShape3D = Solids.box(Vector3(wide if out.x == 0.0 else 0.4, 4.0, wide if out.y == 0.0 else 0.4))
		barrier.position += against(side, 0.0, 0.0, -0.2)
		barriers.append(barrier)
	Solids.furniture(self, barriers)
	_lay_the_floor()


func against(side: StringName, along: float, height: float, away: float) -> Vector3:
	var out: Vector2 = SIDES[side]
	var spot: Vector2 = out * (_reach(side) - away)
	return Vector3(spot.x + (along if out.x == 0.0 else 0.0), height, spot.y + (along if out.y == 0.0 else 0.0))


func hang(piece: Node3D, side: StringName, along: float, height: float, away: float) -> Node3D:
	piece.transform = Transform3D(_facing_in(side), against(side, along, height, away))
	(walls[side] as Node3D).add_child(piece)
	return piece


func stand(piece: Node3D, at: Vector3, turn: float = 0.0, beside: StringName = &"") -> Node3D:
	piece.position = at
	piece.rotation.y = turn
	(walls.get(beside, self) as Node3D).add_child(piece)
	return piece


func block(size: Vector3, at: Vector3) -> void:
	var box: CollisionShape3D = Solids.box(size)
	box.position += at
	Solids.furniture(self, [box])


func open_a_window(side: StringName, along: float, height: float, size: Vector2) -> void:
	var window: Node3D = Node3D.new()
	window.name = "Window"
	var pane: QuadMesh = QuadMesh.new()
	pane.size = size
	var light: MeshInstance3D = _plane(pane, FlatPaint.of(DAYLIGHT), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.01)))
	window.add_child(light)
	var frame: Joinery = Joinery.of(Joinery.WOOD, Color(0.62, 0.78, 0.9))
	for edge: float in [-0.5, 0.0, 0.5]:
		frame.board(Vector3(0.07, size.y + 0.1, 0.07), Vector3(edge * size.x, 0.0, 0.03))
		frame.board(Vector3(size.x + 0.1, 0.07, 0.07), Vector3(0.0, edge * size.y, 0.03))
	frame.board(Vector3(size.x + 0.3, 0.06, 0.24), Vector3(0.0, -size.y * 0.5 - 0.06, 0.1))
	window.add_child(frame.built("Frame"))
	hang(window, side, along, height, 0.0)


func light_from(at: Vector3, energy: float, reach: float) -> OmniLight3D:
	var lamp: OmniLight3D = OmniLight3D.new()
	lamp.light_color = WARM_LIGHT
	lamp.light_energy = energy
	lamp.omni_range = reach
	lamp.position = at
	add_child(lamp)
	return lamp


func pin_a_paper(side: StringName, along: float, height: float, size: Vector2, wash: Color) -> Node3D:
	var paper: Node3D = WrittenPaper.of(size, wash)
	hang(paper, side, along, height, 0.02)
	paper.rotate_object_local(Vector3.RIGHT, PI * 0.5)
	return paper


func _lay_the_floor() -> void:
	var paint: ShaderMaterial = PaintedFace.material(PaintedFace.WALL, FLOOR_BOARDS, 2.0)
	paint.set_shader_parameter(&"tint", Color(0.94, 0.78, 0.62))
	for part: Rect2 in floor_parts():
		var boards: PlaneMesh = PlaneMesh.new()
		boards.size = part.size
		add_child(_plane(boards, paint, Transform3D(Basis.IDENTITY, Vector3(part.get_center().x, 0.0, part.get_center().y))))


func floor_parts() -> Array[Rect2]:
	return [Rect2(-SIZE * 0.5, SIZE)]


func shut_out_the_sky() -> void:
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3.ONE * DARKNESS_SIZE
	var dark: StandardMaterial3D = FlatPaint.of(DARKNESS)
	dark.cull_mode = BaseMaterial3D.CULL_FRONT
	dark.disable_fog = true
	add_child(_plane(box, dark, Transform3D.IDENTITY))


static func _plane(face: Mesh, paint: Material, placed: Transform3D) -> MeshInstance3D:
	var plane: MeshInstance3D = MeshInstance3D.new()
	plane.mesh = face
	plane.material_override = paint
	plane.transform = placed
	plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return plane


static func _facing_in(side: StringName) -> Basis:
	var out: Vector2 = SIDES[side]
	return Basis(Vector3.UP, atan2(-out.x, -out.y))


static func _reach(side: StringName) -> float:
	return (SIZE.x if (SIDES[side] as Vector2).x != 0.0 else SIZE.y) * 0.5
