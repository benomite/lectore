class_name Postman
extends CharacterBody3D
## Le facteur à pied, version minimale du village de test (P1-04) : le stick gauche (ou ZQSD /
## flèches) le fait marcher, dans le sens de l'écran. Xbox, Switch Pro et DualSense : voir InputHints.
## Il est une aquarelle (feuille de trois vues) : la vue montrée suit la direction de marche.

## La feuille du facteur porte trois vues côte à côte : face, profil (allant à droite), dos.
const SHEET_VIEWS: Dictionary = {
	&"front": Rect2(0.0, 0.0, 1.0 / 3.0, 1.0),
	&"side": Rect2(1.0 / 3.0, 0.0, 1.0 / 3.0, 1.0),
	&"back": Rect2(2.0 / 3.0, 0.0, 1.0 / 3.0, 1.0),
}

## Distance parcourue entre deux bruits de pas.
const STRIDE: float = 1.1

@export var speed: float = 3.5
## À vélo (#306), le facteur va deux fois plus vite.
const BIKE_SPEED_FACTOR: float = 2.0
## Le facteur est assis sur la selle : sa peinture monte de cette hauteur (m).
const RIDER_LIFT: float = 0.3
## Faux quand un autre que le joueur le guide (scène, test) : `walk_direction` est alors fixée de dehors.
@export var controlled: bool = true

## Direction de marche au sol (longueur ≤ 1).
var walk_direction: Vector3 = Vector3.ZERO
## Vue montrée de la feuille : `front` (il vient vers l'écran), `back` (il s'éloigne), `side`.
var view: StringName = &"front"
## Miroir de la vue de profil : vrai quand il va vers la gauche de l'écran.
var mirrored: bool = false

## Monté sur son vélo : plus vite, avec la sonnette. Il en descend devant une porte pour livrer.
var on_bike: bool = false:
	set(value):
		on_bike = value
		_seat_rider()

var _walked: float = 0.0
var _bike: Bike
var _standing_ground: float

@onready var _sprite: PaintedSprite = $Model/Sprite as PaintedSprite


func _ready() -> void:
	_standing_ground = _sprite.ground
	_bike = Bike.new()
	$Model.add_child(_bike)
	_seat_rider()


func _seat_rider() -> void:
	if _bike != null:
		_bike.visible = on_bike
		_sprite.ground = _standing_ground + (RIDER_LIFT / _sprite.size.y if on_bike else 0.0)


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
	if direction.length_squared() > 0.01:
		var shown: Dictionary = facing_view(direction, view_basis)
		view = shown["view"]
		mirrored = shown["mirrored"]
		_sprite.region = SHEET_VIEWS[view]
		_sprite.flip_h = mirrored
		var travelled: float = get_real_velocity().length() * delta
		_walked += travelled
		_bike.face(direction)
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


## La vue de la feuille qui montre un facteur marchant dans `direction` (au sol), vu par la caméra :
## vers l'écran = face, vers le fond = dos, sinon profil (miroir s'il va vers la gauche).
static func facing_view(direction: Vector3, view_basis: Basis) -> Dictionary:
	var right: Vector3 = Vector3(view_basis.x.x, 0.0, view_basis.x.z).normalized()
	var back: Vector3 = Vector3(view_basis.z.x, 0.0, view_basis.z.z).normalized()
	var across: float = direction.dot(right)
	var toward: float = direction.dot(back)
	if absf(across) >= absf(toward):
		return {"view": &"side", "mirrored": across < 0.0}
	return {"view": &"front" if toward > 0.0 else &"back", "mirrored": false}
