class_name WheelSpray
extends Node3D

const BEAD: float = 0.03
const GRAVITY: Vector3 = Vector3(0.0, -7.0, 0.0)

var works: MillWorks

var _on_the_paddles: CPUParticles3D
var _off_the_wheel: CPUParticles3D
var _in_the_race: CPUParticles3D


func _init(mill_works: MillWorks) -> void:
	name = "Spray"
	works = mill_works


func _ready() -> void:
	_on_the_paddles = _drops(170, Vector3(0.0, 1.45, -1.75), Vector3(0.42, 0.12, 0.1), Vector3(0.0, 1.0, 0.75), 1.9)
	_off_the_wheel = _drops(150, Vector3(0.0, 0.9, 1.1), Vector3(0.44, 0.7, 0.7), Vector3(0.0, 0.0, 1.0), 0.6)
	_in_the_race = _drops(160, Vector3(0.0, 0.0, 1.5), Vector3(0.42, 0.05, 0.9), Vector3(0.0, 1.0, 0.8), 1.3)


func _process(_delta: float) -> void:
	_on_the_paddles.emitting = works.water_on_the_wheel() > 0.3
	_off_the_wheel.emitting = works.wheel_speed > MillWorks.FULL_SPEED * 0.3
	_in_the_race.emitting = _on_the_paddles.emitting


func _drops(count: int, from: Vector3, spread: Vector3, toward: Vector3, speed: float) -> CPUParticles3D:
	var bead: SphereMesh = SphereMesh.new()
	bead.radius = BEAD
	bead.height = BEAD * 2.0
	bead.radial_segments = 8
	bead.rings = 4
	bead.material = FlatPaint.of(SplashDroplets.WATER_BLUE.lightened(0.55))
	var drops: CPUParticles3D = CPUParticles3D.new()
	drops.mesh = bead
	drops.amount = count
	drops.lifetime = 0.8
	drops.position = from
	drops.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	drops.emission_box_extents = spread
	drops.direction = toward
	drops.spread = 28.0
	drops.initial_velocity_min = speed * 0.6
	drops.initial_velocity_max = speed * 1.3
	drops.gravity = GRAVITY
	drops.scale_amount_min = 0.5
	drops.scale_amount_max = 1.5
	drops.emitting = false
	drops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(drops)
	return drops
