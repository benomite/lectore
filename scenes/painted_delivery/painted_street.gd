class_name PaintedStreet
extends Node2D

signal door_reached(door: Dictionary)

const WORD_LABEL: PackedScene = preload("res://scenes/ui/word_label.tscn")
const POSTMAN_SHEET: Texture2D = preload("res://assets/art/perso/facteur_sheet_v1.png")
const POSTMAN_FEET: float = 1030.0
const POSTMAN_PAINTED_HEIGHT: float = 930.0
const INHABITANT_FEET: float = 1040.0
const INHABITANT_PAINTED_HEIGHT: float = 950.0
const GROWN_UP_SCALE: float = 1.35
const HEIGHTS_PER_SECOND: float = 1.5
const DEPTH_FLATTENING: float = 0.55
const DOOR_REACH: float = 0.85

var controlled: bool = false
var ground: Vector2 = Vector2.ZERO
var postman: PaperPuppet = PaperPuppet.new()

var _horizon_y: float = 0.0
var _walkable: PackedVector2Array = PackedVector2Array()
var _doors: Array = []
var _people: Dictionary = {}
var _left_door: String = ""


func paint(delivery: Dictionary) -> void:
	var backdrop := Sprite2D.new()
	backdrop.texture = load(delivery["street"]) as Texture2D
	backdrop.centered = false
	add_child(backdrop)
	_horizon_y = delivery["horizon_y"]
	for corner: Array in delivery["walkable"]:
		_walkable.append(_point(corner))
	_doors = delivery["doors"]
	for door: Dictionary in _doors:
		_hang_sign(door)
	postman.dress(POSTMAN_SHEET, POSTMAN_FEET, POSTMAN_PAINTED_HEIGHT)
	add_child(postman)
	place_postman(_point(delivery["start"]))


func place_postman(at: Vector2) -> void:
	ground = at
	postman.stand(ground, height_at(ground.y))


func height_at(depth_y: float) -> float:
	return depth_y - _horizon_y


func is_walkable(at: Vector2) -> bool:
	return Geometry2D.is_point_in_polygon(at, _walkable)


func walk(direction: Vector2, seconds: float) -> void:
	var step: Vector2 = Vector2(direction.x, direction.y * DEPTH_FLATTENING) * height_at(ground.y) * HEIGHTS_PER_SECOND * seconds
	var travelled: float = 0.0
	for slide: Vector2 in [step, Vector2(step.x, 0.0), Vector2(0.0, step.y)]:
		if not slide.is_zero_approx() and is_walkable(ground + slide):
			ground += slide
			travelled = slide.length()
			break
	postman.stand(ground, height_at(ground.y))
	postman.face(direction)
	if postman.stride(travelled):
		Sound.play_sfx(&"step")
	_notice_door()


func bring_out(door: Dictionary) -> PaperPuppet:
	var id: String = door["id"]
	if not _people.has(id):
		var person := PaperPuppet.new()
		person.dress(load("res://assets/art/perso/%s_sheet_v1.png" % id) as Texture2D, INHABITANT_FEET, INHABITANT_PAINTED_HEIGHT)
		add_child(person)
		_people[id] = person
	var doorstep: Vector2 = _point(door["doorstep"])
	var person_out: PaperPuppet = _people[id]
	person_out.stand(doorstep, height_at(doorstep.y) * GROWN_UP_SCALE)
	person_out.visible = true
	move_child(postman, -1)
	person_out.hop()
	return person_out


func send_back_in(door: Dictionary) -> void:
	(_people[door["id"]] as PaperPuppet).visible = false


func door_near() -> Dictionary:
	for door: Dictionary in _doors:
		var gap: Vector2 = _point(door["doorstep"]) - ground
		gap.y /= DEPTH_FLATTENING
		if gap.length() < height_at(ground.y) * DOOR_REACH:
			return door
	return {}


func _physics_process(delta: float) -> void:
	if not controlled:
		return
	var direction: Vector2 = Postman.input_vector()
	if direction.is_zero_approx():
		postman.rest()
		postman.stand(ground, height_at(ground.y))
	else:
		walk(direction, delta)


func _notice_door() -> void:
	var door: Dictionary = door_near()
	var id: String = door.get("id", "")
	if id == _left_door:
		return
	_left_door = id
	if not door.is_empty():
		door_reached.emit(door)


func _hang_sign(door: Dictionary) -> void:
	var sign_label: WordLabel = WORD_LABEL.instantiate() as WordLabel
	sign_label.shape = PaperLabel.Shape.SIGN
	sign_label.text = door["sign"]
	add_child(sign_label)
	sign_label.set_font_size(36)
	sign_label.reset_size()
	sign_label.position = _point(door["sign_at"]) - sign_label.get_combined_minimum_size() / 2.0


static func _point(pair: Array) -> Vector2:
	return Vector2(pair[0], pair[1])
