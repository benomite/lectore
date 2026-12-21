class_name CameraZone
extends Area3D
## Zone de caméra (docs/04, « Caméra ») : quand le facteur y entre, la `GuidedCamera` prend le plan
## de la zone. Le plan suit le facteur, mais seulement dans les bornes `follow_min`/`follow_max`
## (repère de la zone) : le cadrage reste celui qu'on a composé. L'enfant ne pilote jamais la caméra.

const GROUP: StringName = &"camera_zone"

signal target_entered(zone: CameraZone, body: Node3D)
signal target_exited(zone: CameraZone, body: Node3D)

## Position de la caméra par rapport au point suivi, dans le repère de la zone.
@export var view_offset: Vector3 = Vector3(0.0, 6.0, 11.0)
## Hauteur du point visé au-dessus du point suivi (on vise le buste, pas les pieds).
@export var look_height: float = 1.0
@export_range(20.0, 75.0) var fov: float = 40.0
## Bornes du point suivi, dans le repère de la zone.
@export var follow_min: Vector3 = Vector3(-2.0, 0.0, -1.0)
@export var follow_max: Vector3 = Vector3(2.0, 0.0, 1.0)


func _enter_tree() -> void:
	add_to_group(GROUP)


func _ready() -> void:
	body_entered.connect(func(body: Node3D) -> void: target_entered.emit(self, body))
	body_exited.connect(func(body: Node3D) -> void: target_exited.emit(self, body))


## Point suivi : la position du facteur, ramenée dans les bornes de la zone.
func focus_point(target: Vector3) -> Vector3:
	var local: Vector3 = global_transform.affine_inverse() * target
	return global_transform * local.clamp(follow_min, follow_max)


## Plan de la caméra pour un facteur en `target` (repère global).
func framing(target: Vector3) -> Transform3D:
	var focus: Vector3 = focus_point(target) + Vector3.UP * look_height
	var eye: Vector3 = focus + global_basis.orthonormalized() * view_offset
	return Transform3D(Basis.looking_at(focus - eye, Vector3.UP), eye)
