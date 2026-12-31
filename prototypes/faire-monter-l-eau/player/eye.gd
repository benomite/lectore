class_name Eye
extends Camera3D
## La camera tourne autour du bonhomme, un peu au-dessus de son epaule.

const DISTANCE: float = 5.8
const OVER_THE_SHOULDER: Vector3 = Vector3(0.75, 1.9, 0.0)
const LOWEST: float = -0.65
const HIGHEST: float = 1.2

var yaw: float = 0.75
var pitch: float = 0.12

var _focus: Vector3 = Vector3.INF


func turn(by: Vector2) -> void:
	yaw = wrapf(yaw - by.x, -PI, PI)
	pitch = clampf(pitch + by.y, LOWEST, HIGHEST)


func follow(body: Vector3, delta: float) -> void:
	var around: Basis = Basis(Vector3.UP, yaw)
	_focus = body if _focus == Vector3.INF else _focus.lerp(body, minf(1.0, delta * 12.0))
	var from: Vector3 = _focus + around * OVER_THE_SHOULDER
	var back: Vector3 = around * Vector3(0.0, sin(pitch), cos(pitch))
	var far: float = DISTANCE
	for i: int in range(1, 25):
		var spot: Vector3 = from + back * DISTANCE * i / 24.0
		if spot.y < Hill.height(spot.x, spot.z) + 0.35:
			far = maxf(1.2, DISTANCE * (i - 1) / 24.0)
			break
	position = from + back * far
	basis = Basis.looking_at(-back, Vector3.UP)
