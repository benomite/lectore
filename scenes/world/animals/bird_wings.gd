class_name BirdWings
extends Node3D

enum Flight { FOLDED, BEATING, GLIDING }

const FEATHER: Texture2D = preload("res://assets/art/nature/plume_v1.png")
const SPARROW: Dictionary = {"shoulder": Vector3(0.25, 0.66, 0.2), "span": 1.0, "long_feathers": Color("#7A5136"), "short_feathers": Color("#B87B4C")}
const BLUE_BIRD: Dictionary = {"shoulder": Vector3(0.25, 0.66, 0.2), "span": 1.0, "long_feathers": Color("#3F6FC4"), "short_feathers": Color("#6FA6EE")}
const HEN: Dictionary = {"shoulder": Vector3(0.2, 0.58, 0.14), "span": 0.62, "long_feathers": Color("#8A4A1E"), "short_feathers": Color("#C96A28")}
const DUCK: Dictionary = {"shoulder": Vector3(0.18, 0.6, 0.1), "span": 0.75, "long_feathers": Color("#E4DACB"), "short_feathers": Color("#FFFAF0")}
const SHADE_UNDER_A_WING: Color = Color("#D8DCEE")
const FOREARM: float = 0.34
const OPENING_RATE: float = 9.0
const BEAT_RATE: float = 21.0
const SHOULDER_BEAT: float = 0.8
const WRIST_BEAT: float = 0.5
const WRIST_DELAY: float = 1.0
const RAISED: float = 0.18
const GLIDING_RAISE: float = 0.12
const FOLDED_SHOULDER: float = 1.25
const FOLDED_WRIST: float = 0.35
const HALF_CLOSED_ON_THE_WAY_UP: float = 0.55
const NEARLY_FOLDED: float = 0.03

var openness: float = 0.0

var _clock: float = 0.0
var _beating: float = 0.0
var _shoulders: Array[Node3D] = []
var _wrists: Array[Node3D] = []


static func on(model: PaintedModel, plumage: Dictionary) -> BirdWings:
	var wings: BirdWings = BirdWings.new()
	wings.name = "Wings"
	wings.scale = Vector3.ONE * model.height
	for side: float in [1.0, -1.0]:
		wings._grow(side, plumage)
	model.add_child(wings)
	wings.move(0.0, Flight.FOLDED)
	return wings


func move(seconds: float, flight: Flight) -> void:
	_clock += seconds
	var ease_in: float = 1.0 - exp(-OPENING_RATE * seconds)
	openness = lerpf(openness, 0.0 if flight == Flight.FOLDED else 1.0, ease_in)
	_beating = lerpf(_beating, 1.0 if flight == Flight.BEATING else 0.0, ease_in)
	visible = openness > NEARLY_FOLDED
	var beat: float = _clock * BEAT_RATE
	var raised: float = lerpf(GLIDING_RAISE, RAISED + sin(beat) * SHOULDER_BEAT, _beating) * openness
	var wrist_raised: float = sin(beat - WRIST_DELAY) * WRIST_BEAT * _beating * openness
	var closing: float = maxf(0.0, cos(beat)) * HALF_CLOSED_ON_THE_WAY_UP * _beating
	var folded: float = 1.0 - openness
	for i: int in _shoulders.size():
		var side: float = 1.0 if i == 0 else -1.0
		_shoulders[i].rotation = Vector3(0.0, side * (folded * FOLDED_SHOULDER + closing * 0.3), side * raised)
		_wrists[i].rotation = Vector3(0.0, side * (folded * FOLDED_WRIST + closing), side * wrist_raised)


func _grow(side: float, plumage: Dictionary) -> void:
	var shoulder: Node3D = Node3D.new()
	var at: Vector3 = plumage["shoulder"]
	shoulder.position = Vector3(at.x * side, at.y, at.z)
	shoulder.scale = Vector3.ONE * float(plumage["span"])
	add_child(shoulder)
	shoulder.add_child(_painted(BirdFeathers.of_the_forearm(side, plumage)))
	var wrist: Node3D = Node3D.new()
	wrist.position.x = FOREARM * side
	shoulder.add_child(wrist)
	wrist.add_child(_painted(BirdFeathers.of_the_hand(side, plumage)))
	_shoulders.append(shoulder)
	_wrists.append(wrist)


func _painted(feathers: ArrayMesh) -> MeshInstance3D:
	var part: MeshInstance3D = MeshInstance3D.new()
	part.mesh = feathers
	var paint: ShaderMaterial = ShaderMaterial.new()
	paint.shader = LeafRosette.LEAVES
	paint.set_shader_parameter(&"painting", FEATHER)
	paint.set_shader_parameter(&"rustle", 0.0)
	paint.set_shader_parameter(&"shadow_color", SHADE_UNDER_A_WING)
	feathers.surface_set_material(0, paint)
	return part
