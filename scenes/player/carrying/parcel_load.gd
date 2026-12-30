class_name ParcelLoad
extends Node3D

const HEIGHTS: Array[float] = [0.24, 0.2, 0.17]
const IN_THE_ARMS: Vector3 = Vector3(0.0, 0.0, 0.36)
const CHIN: float = 1.15
const ON_THE_HEAD: Vector3 = Vector3(0.0, 1.42, 0.0)
const ON_THE_BIKE: Vector3 = Vector3(0.0, 0.92, -0.62)
const SETTLE_RATE: float = 8.0
const SWAY: float = 0.03
const SWAY_RATE: float = 9.0

var _clock: float = 0.0
var _resting: Vector3 = Vector3.ZERO


func fill(addresses: Array[PackedStringArray]) -> void:
	if addresses == _addresses():
		return
	for parcel: AddressedParcel in parcels():
		parcel.free()
	var foot: float = 0.0
	for i: int in addresses.size():
		var parcel: AddressedParcel = AddressedParcel.to(addresses[addresses.size() - 1 - i], HEIGHTS[mini(i, HEIGHTS.size() - 1)])
		parcel.position.y = foot
		add_child(parcel)
		foot += parcel.height
	_show_only_the_next_address()


func parcels() -> Array[AddressedParcel]:
	var stacked: Array[AddressedParcel] = []
	for child: Node in get_children():
		stacked.append(child as AddressedParcel)
	return stacked


func top() -> AddressedParcel:
	return null if is_empty() else parcels().back()


func is_empty() -> bool:
	return get_child_count() == 0


func hand_over(holder: Node3D, resting: Vector3) -> void:
	var given: AddressedParcel = top()
	given.reparent(holder)
	_show_only_the_next_address()
	await given.fly_to(resting)


func drop_the_top() -> void:
	top().free()
	_show_only_the_next_address()


func under_the_chin() -> Vector3:
	return IN_THE_ARMS + Vector3.UP * (CHIN - tall())


func tall() -> float:
	return 0.0 if is_empty() else top().position.y + top().height


func rest_at(spot: Vector3) -> void:
	_resting = spot


func sway(moving: bool, delta: float) -> void:
	_clock += delta
	position = position.lerp(_resting, minf(1.0, SETTLE_RATE * delta))
	rotation.z = sin(_clock * SWAY_RATE) * SWAY if moving else lerpf(rotation.z, 0.0, minf(1.0, SETTLE_RATE * delta))


func _show_only_the_next_address() -> void:
	for parcel: AddressedParcel in parcels():
		parcel.tag().visible = parcel == top()


func _addresses() -> Array[PackedStringArray]:
	var written: Array[PackedStringArray] = []
	for parcel: AddressedParcel in parcels():
		written.push_front(parcel.address)
	return written
