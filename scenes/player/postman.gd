class_name Postman
extends CharacterBody3D
## Le facteur à pied, version minimale du village de test (P1-04) : le stick gauche (ou ZQSD /
## flèches) le fait marcher, dans le sens de l'écran. Xbox, Switch Pro et DualSense : voir InputHints.
## Son modèle peint (`PaintedCharacter`) se tourne vers là où il va, court à pied et pédale assis.

## Distance parcourue entre deux bruits de pas.
const STRIDE: float = 1.1

@export var speed: float = 3.5
## À vélo (#306), le facteur va deux fois plus vite.
const BIKE_SPEED_FACTOR: float = 2.0
const RIDER_LIFT: float = 0.42
const RUN_CLIP_SPEED: float = 3.2
## Faux quand un autre que le joueur le guide (scène, test) : `walk_direction` est alors fixée de dehors.
@export var controlled: bool = true

## Direction de marche au sol (longueur ≤ 1).
var walk_direction: Vector3 = Vector3.ZERO

## Monté sur son vélo : plus vite, avec la sonnette. Il en descend devant une porte pour livrer.
var on_bike: bool = false:
	set(value):
		on_bike = value
		_seat_rider()

var _walked: float = 0.0
var _bike: Bike
var _standing_height: float

@onready var _character: PaintedCharacter = $Model as PaintedCharacter


func _ready() -> void:
	_standing_height = _character.figure.position.y
	_bike = Bike.new()
	_character.add_child(_bike)
	_seat_rider()


func _seat_rider() -> void:
	if _bike != null:
		_bike.visible = on_bike
		_character.figure.position.y = _standing_height + (RIDER_LIFT if on_bike else 0.0)
		_take_pose(false)


func character() -> PaintedCharacter:
	return _character


func _take_pose(moving: bool) -> void:
	if on_bike:
		_character.take_pose(&"sit")
	elif moving:
		_character.take_pose(&"run", velocity.length() / RUN_CLIP_SPEED)
	else:
		_character.take_pose(&"stand")


func current_speed() -> float:
	return speed * (BIKE_SPEED_FACTOR if on_bike else 1.0)


## La sonnette : seulement à vélo.
func ring_bell() -> bool:
	if not on_bike:
		return false
	_play_sfx(&"bell")
	return true


func bike() -> Bike:
	return _bike


func _unhandled_input(event: InputEvent) -> void:
	if controlled and event.is_action_pressed(&"bell") and ring_bell():
		get_viewport().set_input_as_handled()


func _physics_process(delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	var view_basis: Basis = camera.global_basis if camera != null else Basis.IDENTITY
	if controlled:
		walk_direction = screen_to_ground(input_vector(), view_basis)
	var direction: Vector3 = Vector3(walk_direction.x, 0.0, walk_direction.z).limit_length(1.0)
	velocity = direction * current_speed()
	move_and_slide()
	_take_pose(direction.length_squared() > 0.01)
	if direction.length_squared() > 0.01:
		_character.face(direction)
		var travelled: float = get_real_velocity().length() * delta
		_walked += travelled
		_bike.roll(travelled)
		if _walked >= STRIDE:
			_walked = 0.0
			_play_sfx(&"step")
	else:
		_walked = STRIDE * 0.5  # le premier pas sonne vite après le départ


func _play_sfx(sound: StringName) -> void:
	var player: Node = get_node_or_null(^"/root/Sound")
	if player != null:
		player.call(&"play_sfx", sound)


static func input_vector() -> Vector2:
	return Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")


## Pousser le stick vers le haut fait marcher vers le fond de l'écran, quel que soit le plan.
static func screen_to_ground(input: Vector2, view_basis: Basis) -> Vector3:
	var right: Vector3 = Vector3(view_basis.x.x, 0.0, view_basis.x.z).normalized()
	var back: Vector3 = Vector3(view_basis.z.x, 0.0, view_basis.z.z).normalized()
	return (right * input.x + back * input.y).limit_length(1.0)

