class_name ParcelLoad
extends Node3D

const SIZES: Array[Vector3] = [Vector3(0.38, 0.16, 0.27), Vector3(0.36, 0.14, 0.25), Vector3(0.34, 0.12, 0.23)]
const AGAINST_THE_BELLY: Vector3 = Vector3(0.0, 0.81, 0.29)
const PALM: float = 0.03
const GRIP_HEIGHT: float = 0.09
const GRIP_BACK: float = -0.08
const ON_THE_BIKE: Vector3 = Vector3(0.0, Bike.RACK_HEIGHT, -0.57)
const SETTLE_RATE: float = 8.0

var _resting: Vector3 = Vector3.ZERO
var _settled: Vector3 = Vector3.ZERO


func fill(addresses: Array[PackedStringArray]) -> void:
	if addresses == _addresses():
		return
	for parcel: AddressedParcel in parcels():
		parcel.free()
	var foot: float = 0.0
	for i: int in addresses.size():
		var parcel: AddressedParcel = AddressedParcel.to(addresses[addresses.size() - 1 - i], SIZES[mini(i, SIZES.size() - 1)])
		parcel.position.y = foot
		add_child(parcel)
		foot += parcel.size.y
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



func grip(side: float) -> Vector3:
	var lowest: AddressedParcel = parcels()[0]
	return lowest.to_global(Vector3(side * (lowest.size.x * 0.5 + PALM), GRIP_HEIGHT, GRIP_BACK))


func rest_at(spot: Vector3) -> void:
	_resting = spot


func settle(delta: float) -> void:
	_settled = _settled.lerp(_resting, minf(1.0, SETTLE_RATE * delta))
	position = _settled


func lean_on_the_chest(sway: Vector3) -> void:
	position = _settled + sway


func _show_only_the_next_address() -> void:
	for parcel: AddressedParcel in parcels():
		parcel.tag().visible = parcel == top()


func _addresses() -> Array[PackedStringArray]:
	var written: Array[PackedStringArray] = []
	for parcel: AddressedParcel in parcels():
		written.push_front(parcel.address)
	return written
