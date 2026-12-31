class_name LooseShapes
extends RefCounted

const APPLE_RADIUS: float = 0.085
const APPLE_SKIN: Color = Color(1.0, 0.42, 0.34)
const LEAF: Color = Color(0.5, 0.68, 0.36)
const PETAL: Color = Color(1.0, 0.45, 0.36)
const HEART: Color = Color(0.36, 0.3, 0.34)
const PETALS: int = 5
const STEM_LENGTH: float = 0.34
const STICK_LENGTH: float = 0.62
const PEBBLE_SIZE: Vector3 = Vector3(0.15, 0.13, 0.13)


static func of(kind: StringName, chance: int) -> Node3D:
	match kind:
		&"apple":
			return _apple()
		&"stick":
			return _stick(chance)
		&"flower":
			return _flower()
	return _pebble(chance)


static func _apple() -> Node3D:
	var flesh: SphereMesh = SphereMesh.new()
	flesh.radius = APPLE_RADIUS
	flesh.height = APPLE_RADIUS * 1.8
	flesh.radial_segments = 16
	flesh.rings = 9
	var apple: Node3D = Joinery.of(Joinery.PLASTER, APPLE_SKIN).piece(flesh, Transform3D.IDENTITY).built("Apple")
	var top: Vector3 = Vector3.UP * APPLE_RADIUS * 0.82
	apple.add_child(Joinery.of(Joinery.WOOD, Joinery.DARK_OAK).pole(top, top + Vector3(0.012, 0.05, 0.0), 0.007, 0.009).built("Stalk"))
	apple.add_child(Joinery.of(Joinery.PLASTER, LEAF).piece(_petal(0.03), Transform3D(Basis(Vector3.BACK, 0.5), top + Vector3(0.035, 0.035, 0.0))).built("Leaf"))
	return apple


static func _stick(chance: int) -> Node3D:
	var bark: Joinery = Joinery.of(Joinery.WOOD, Joinery.DARK_OAK, 0.5)
	var bow: float = 0.03 + 0.02 * float(chance % 3)
	var middle: Vector3 = Vector3(bow, 0.0, 0.03)
	bark.pole(Vector3(0.0, 0.0, -STICK_LENGTH * 0.5), middle, 0.022, 0.019)
	bark.pole(middle, Vector3(-0.01, 0.0, STICK_LENGTH * 0.5), 0.019, 0.011)
	bark.pole(middle * 0.9, middle + Vector3(0.1, 0.02, 0.12), 0.011, 0.006)
	return bark.built("Stick")


static func _flower() -> Node3D:
	var flower: Node3D = Joinery.of(Joinery.PLASTER, LEAF).pole(Vector3(0.0, 0.0, -STEM_LENGTH), Vector3.ZERO, 0.007).built("Stem")
	var petals: Joinery = Joinery.of(Joinery.PLASTER, PETAL)
	for i: int in PETALS:
		petals.piece(_petal(0.05), Transform3D(Basis(Vector3.UP, TAU * i / PETALS) * Basis(Vector3.BACK, 0.4), Vector3(0.05, 0.02, 0.0).rotated(Vector3.UP, TAU * i / PETALS)))
	var head: Node3D = petals.built("Petals")
	head.rotation.x = 0.7
	flower.add_child(head)
	head.add_child(Joinery.of(Joinery.PLASTER, HEART).pole(Vector3.ZERO, Vector3.UP * 0.035, 0.022, 0.016).built("Heart"))
	return flower


static func _pebble(chance: int) -> Node3D:
	var pebble: Node3D = Node3D.new()
	pebble.name = "Pebble"
	var stone: MeshInstance3D = SteppingStones.boulder(chance)
	stone.scale = PEBBLE_SIZE
	pebble.add_child(stone)
	return pebble


static func _petal(size: float) -> SphereMesh:
	var petal: SphereMesh = SphereMesh.new()
	petal.radius = size
	petal.height = size * 0.35
	petal.radial_segments = 10
	petal.rings = 5
	return petal
