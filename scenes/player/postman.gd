class_name Postman
extends CharacterBody3D
## Le facteur à pied, version minimale du village de test (P1-04) : le stick gauche (ou ZQSD /
## flèches) le fait marcher, dans le sens de l'écran. Xbox, Switch Pro et DualSense : voir InputHints.

## Distance parcourue entre deux bruits de pas.
const STRIDE: float = 1.1

@export var speed: float = 3.5
@export var turn_speed: float = 10.0
## Faux quand un autre que le joueur le guide (scène, test) : `walk_direction` est alors fixée de dehors.
@export var controlled: bool = true

## Direction de marche au sol (longueur ≤ 1).
var walk_direction: Vector3 = Vector3.ZERO

var _walked: float = 0.0

@onready var _model: Node3D = $Model


func _physics_process(delta: float) -> void:
	if controlled:
		var camera: Camera3D = get_viewport().get_camera_3d()
		var view: Basis = camera.global_basis if camera != null else Basis.IDENTITY
		walk_direction = screen_to_ground(input_vector(), view)
	var direction: Vector3 = Vector3(walk_direction.x, 0.0, walk_direction.z).limit_length(1.0)
	velocity = direction * speed
	move_and_slide()
	if direction.length_squared() > 0.01:
		var facing: float = atan2(direction.x, direction.z)
		_model.rotation.y = lerp_angle(_model.rotation.y, facing, 1.0 - exp(-turn_speed * delta))
		_walked += get_real_velocity().length() * delta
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
static func screen_to_ground(input: Vector2, view: Basis) -> Vector3:
	var right: Vector3 = Vector3(view.x.x, 0.0, view.x.z).normalized()
	var back: Vector3 = Vector3(view.z.x, 0.0, view.z.z).normalized()
	return (right * input.x + back * input.y).limit_length(1.0)
