class_name ChimneySmoke
extends Node3D

const PUFFS: int = 4
const PERIOD: float = 4.0
const RISE: float = 1.6
const DRIFT: float = 0.5
const SMALLEST: float = 0.1
const LARGEST: float = 0.36
const OPACITY: float = 0.55
const COLOR: Color = Color("#E4E0E8")

@export var auto_advance: bool = true

var time: float = 0.0
var puffs: Array[MeshInstance3D] = []


func _ready() -> void:
	for i: int in PUFFS:
		var puff: MeshInstance3D = MeshInstance3D.new()
		puff.name = "Puff%d" % i
		puff.mesh = SphereMesh.new()
		puff.material_override = FlatPaint.of(COLOR)
		puff.material_override.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(puff)
		puffs.append(puff)
	_place()


func _process(delta: float) -> void:
	if auto_advance:
		advance(delta)


func advance(seconds: float) -> void:
	time += seconds
	_place()


func age_of(puff_index: int) -> float:
	return fposmod(time / PERIOD + float(puff_index) / PUFFS, 1.0)


func _place() -> void:
	for i: int in puffs.size():
		var age: float = age_of(i)
		var puff: MeshInstance3D = puffs[i]
		puff.position = Vector3(DRIFT * age, RISE * age, 0.0)
		puff.scale = Vector3.ONE * lerpf(SMALLEST, LARGEST, age)
		var material: StandardMaterial3D = puff.material_override as StandardMaterial3D
		material.albedo_color = Color(COLOR, OPACITY * (1.0 - age))
