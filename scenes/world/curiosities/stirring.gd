class_name Stirring
extends RefCounted

const LEAF_GREEN: Color = Color("#A7C47A")
const APPLE_RED: Color = Color("#D9584A")
const PETAL_BLUE: Color = Color("#9AA6DC")
const PETAL_VIOLET: Color = Color("#A58BD0")
const SHAKE_ANGLE: float = 0.05
const SHAKE_SECONDS: float = 0.9
const SHAKES: float = 5.0
const JIGGLE_ANGLES: Array[float] = [0.07, -0.05, 0.03, 0.0]
const JIGGLE_SECONDS: float = 0.09


static func shake(growth: PaintedGroup, index: int, crown: float, falling: Color) -> void:
	var swing: Tween = growth.create_tween()
	swing.tween_method(func(progress: float) -> void:
		growth.lean(index, sin(progress * SHAKES * TAU) * SHAKE_ANGLE * (1.0 - progress)), 0.0, 1.0, SHAKE_SECONDS)
	shower(growth, growth.spots[index] + Vector3.UP * crown, falling, false)


static func shower(host: Node3D, from: Vector3, color: Color, jumps: bool) -> void:
	var drops: SplashDroplets = SplashDroplets.new()
	drops.color = color
	drops.jumps = jumps
	host.add_child(drops)
	drops.global_position = from
	drops.finished.connect(drops.queue_free)
	drops.splash()


static func jiggle(thing: Node3D) -> void:
	var bounce: Tween = thing.create_tween()
	var upright: float = thing.rotation.z
	for angle: float in JIGGLE_ANGLES:
		bounce.tween_property(thing, "rotation:z", upright + angle, JIGGLE_SECONDS).set_trans(Tween.TRANS_SINE)
