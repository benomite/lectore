class_name YardBuilder
extends RefCounted

const SETTLES: int = 3
const STEP_BACK: float = 2.0

var yard: BuildingYard

var _test: GutTest


func _init(test: GutTest, place: BuildingYard) -> void:
	_test = test
	yard = place


func put(kind: StringName, where: Vector2, facing: Vector2 = Vector2.UP) -> MachinePart:
	await pick_up(kind)
	await aim_at(where, facing)
	var planned: MachinePart = yard.hand.plan()
	yard.act()
	await _hands_are_free()
	return planned


func pick_up(kind: StringName) -> void:
	var lying: Array[BuildingPiece] = yard.hand.pieces.filter(func(piece: BuildingPiece) -> bool: return piece.kind == kind and piece.part == null)
	var spot: Vector2 = Vector2(lying[0].global_position.x, lying[0].global_position.z)
	await _stand(spot + Vector2(0.0, BuildingHand.LOOKS_AHEAD), Vector2.UP)
	yard.act()
	await _hands_are_free()
	_test.assert_eq(yard.hand.held.kind if yard.hand.held != null else &"", kind, "what the postman took")


func tie(from: Vector2, to: Vector2) -> void:
	await pick_up(PartShapes.ROPE)
	for end: Vector2 in [from, to]:
		await _stand(end + Vector2(0.0, 1.2), Vector2.UP)
		yard.act()
		await _hands_are_free()


func aim_at(where: Vector2, facing: Vector2) -> void:
	await _stand(where - facing * STEP_BACK, facing)
	yard._camera.look_from(yard._camera.yaw, atan(FreeCamera.LOOK_HEIGHT / STEP_BACK))
	await _test.wait_process_frames(SETTLES)


func _stand(where: Vector2, facing: Vector2) -> void:
	yard.postman().global_position = YardPlan.on_ground(where)
	yard._camera.look_from(atan2(-facing.x, -facing.y), yard._camera.pitch)
	await _test.wait_process_frames(SETTLES)


func _hands_are_free() -> void:
	while yard.hand.is_busy:
		await _test.wait_process_frames(1)
	await _test.wait_process_frames(SETTLES)
