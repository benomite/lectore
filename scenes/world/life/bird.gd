class_name Bird
extends Node3D
## Un oiseau (#173) : une petite forme simple (corps et deux ailes qui battent), jamais de texte.
## Il vole d'un point à un autre en arc, se pose, ou attend en l'air. C'est `BirdFlock` qui décide
## où il va ; lui ne sait que voler.

enum State { FLYING, LANDED, HOVERING }

signal landed
signal took_off

@export var fly_speed: float = 4.0
## Hauteur de l'arc, en mètres, au milieu du vol.
@export var arc_height: float = 1.6

var state: State = State.LANDED
## L'index du perchoir où il va ou se trouve (-1 : en l'air, sans perchoir).
var perch: int = -1
## Secondes passées posé.
var rested: float = 0.0

var _from: Vector3 = Vector3.ZERO
var _to: Vector3 = Vector3.ZERO
var _flown: float = 0.0
var _lands: bool = true
var _clock: float = 0.0
var _wings: Array[MeshInstance3D] = []


func _ready() -> void:
	var body: MeshInstance3D = MeshInstance3D.new()
	body.name = "Body"
	var sphere: SphereMesh = SphereMesh.new()
	sphere.radius = 0.11
	sphere.height = 0.2
	sphere.material = _paint(Color("#6b5b6e"))
	body.mesh = sphere
	body.position.y = 0.1
	add_child(body)
	for side: float in [-1.0, 1.0]:
		var wing: MeshInstance3D = MeshInstance3D.new()
		wing.name = "Wing%s" % ("L" if side < 0.0 else "R")
		var plate: BoxMesh = BoxMesh.new()
		plate.size = Vector3(0.22, 0.02, 0.12)
		plate.material = _paint(Color("#4d4254"))
		wing.mesh = plate
		wing.position = Vector3(side * 0.14, 0.14, 0.0)
		add_child(wing)
		_wings.append(wing)
	_set_wings(0.0)


static func _paint(color: Color) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = color
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return material


## Pose l'oiseau sur un perchoir, sans vol.
func land_on(spot: Vector3, perch_index: int) -> void:
	global_position = spot
	perch = perch_index
	state = State.LANDED
	visible = true
	rested = 0.0
	_set_wings(0.0)


## Part vers `spot`. `lands` : s'y pose (sinon, il y reste en l'air).
func fly_to(spot: Vector3, lands: bool, perch_index: int = -1) -> void:
	var was_landed: bool = state == State.LANDED
	_from = global_position
	_to = spot
	_flown = 0.0
	_lands = lands
	perch = perch_index
	state = State.FLYING
	visible = true
	if was_landed:
		took_off.emit()


func step(delta: float) -> void:
	match state:
		State.LANDED:
			rested += delta
		State.HOVERING:
			_clock += delta
			_set_wings(_clock * 14.0)
		State.FLYING:
			_fly(delta)


func _fly(delta: float) -> void:
	_clock += delta
	var distance: float = _from.distance_to(_to)
	_flown += fly_speed * delta
	var progress: float = 1.0 if distance <= 0.001 else clampf(_flown / distance, 0.0, 1.0)
	var arc: float = sin(progress * PI) * arc_height
	global_position = _from.lerp(_to, progress) + Vector3.UP * arc
	var heading: Vector3 = _to - _from
	if absf(heading.x) > 0.01:
		scale.x = -1.0 if heading.x < 0.0 else 1.0
	_set_wings(_clock * 18.0)
	if progress >= 1.0:
		global_position = _to
		if _lands:
			state = State.LANDED
			rested = 0.0
			_set_wings(0.0)
			landed.emit()
		else:
			# Parti au loin, hors de l'image (#211) : il ne reste pas suspendu dans le ciel comme une
			# tache sombre ; il réapparaît en volant quand un perchoir se libère (`fly_to`).
			state = State.HOVERING
			visible = false


func _set_wings(phase: float) -> void:
	var lift: float = sin(phase) * 0.12
	for wing: MeshInstance3D in _wings:
		wing.position.y = 0.14 + lift
