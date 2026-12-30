class_name AddressedParcel
extends Node3D

const BOX: PackedScene = preload("res://assets/models/meshy/mobilier/colis.glb")
const WORLD_TEXT: PackedScene = preload("res://scenes/ui/world_text.tscn")
const TAG: Vector2 = Vector2(2.75, 0.84)
const TAG_WIDTH: float = 0.3
const TAG_FORWARD: float = 0.006
const FLIGHT_SECONDS: float = 0.7
const FLIGHT_HEIGHT: float = 0.35

var address: PackedStringArray
var size: Vector3

var _tag: WorldText


static func to(lines: PackedStringArray, outside: Vector3) -> AddressedParcel:
	var parcel: AddressedParcel = AddressedParcel.new()
	parcel.name = "AddressedParcel"
	parcel.address = lines
	parcel.size = outside
	return parcel


func _ready() -> void:
	var box: PaintedModel = PaintedModel.of(BOX, 1.0)
	add_child(box)
	box.scale = size / (box.figure.transform * HeroBuilding.mesh_bounds(box.figure)).size
	_tag = WORLD_TEXT.instantiate() as WorldText
	_tag.text = "\n".join(address)
	_tag.spoken_text = spoken_address()
	_tag.sheet = TAG
	_tag.aimable = false
	_tag.scale = Vector3.ONE * TAG_WIDTH / TAG.x
	_tag.position = Vector3(0.0, size.y * 0.5, size.z * 0.5 + TAG_FORWARD)
	add_child(_tag)


func spoken_address() -> String:
	return ". ".join(address) + "."


func tag() -> WorldText:
	return _tag


func fly_to(resting: Vector3) -> void:
	var from: Transform3D = transform
	var flight: Tween = create_tween()
	flight.tween_method(func(share: float) -> void:
		transform = from.interpolate_with(Transform3D(Basis.IDENTITY, resting), share)
		position.y += sin(share * PI) * FLIGHT_HEIGHT, 0.0, 1.0, FLIGHT_SECONDS)
	await flight.finished
