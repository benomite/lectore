class_name Oar
extends Node3D

const HANDLE: float = 0.4
const SHAFT: float = 1.15
const BLADE: Vector3 = Vector3(0.42, 0.15, 0.025)
const FARTHEST_SWEEP: float = 0.4
const DIPS: float = 0.33
const RISES: float = 0.13
const AT_REST: float = 0.6
const LIES_FLAT: float = 1.35

var side: float


static func on(which_side: float, rowlock: Vector3) -> Oar:
	var oar: Oar = Oar.new()
	oar.side = which_side
	oar.position = rowlock
	return oar


func _ready() -> void:
	add_child(Joinery.of(Joinery.WOOD, Joinery.OAK).pole(Vector3(-HANDLE - 0.06, 0.0, 0.0), Vector3(SHAFT, 0.0, 0.0), 0.024) \
			.board(BLADE, Vector3(SHAFT + BLADE.x * 0.4, 0.0, 0.0)).built("Wood"))
	follow(RowingStroke.new(), 0.0)


func follow(stroke: RowingStroke, strength: float) -> void:
	var sweep: float = FARTHEST_SWEEP * (1.0 - 2.0 * stroke.pulled()) * strength * stroke.effort
	var depth: float = lerpf(AT_REST, stroke.depth(), stroke.effort)
	var dip: float = lerpf(RISES, DIPS, depth)
	var shaft: Vector3 = Vector3(side * cos(sweep) * cos(dip), -sin(dip), sin(sweep) * cos(dip))
	var along: Vector3 = Vector3.UP.cross(shaft).normalized()
	basis = Basis(shaft, along.cross(shaft).normalized() * -1.0, along) * Basis(Vector3.RIGHT, LIES_FLAT * (1.0 - depth))


func grip() -> Vector3:
	return to_global(Vector3(-HANDLE, 0.0, 0.0))


func blade() -> Vector3:
	return to_global(Vector3(SHAFT + BLADE.x * 0.5, 0.0, 0.0))
