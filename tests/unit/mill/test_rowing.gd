extends GutTest

const STEP: float = 1.0 / 60.0
const HAND_ON_THE_OAR: float = 0.16

var _mill: MillScene
var _boat: RowingBoat


func before_each() -> void:
	_mill = (load("res://scenes/mill/mill.tscn") as PackedScene).instantiate() as MillScene
	_mill.save_dir = ""
	add_child_autofree(_mill)
	_mill.works.pond_level = MillWorks.POND_FULL
	_mill.works.small_gate_open = false
	_boat = _mill.bank.boat
	await wait_physics_frames(3)


func _row_toward(goal: Vector2, seconds: float) -> void:
	for i: int in int(seconds / STEP):
		_boat.steer((goal - _boat._spot()).normalized(), STEP)


func test_the_blades_bite_while_the_back_opens_and_fly_home_above_the_water() -> void:
	var stroke: RowingStroke = RowingStroke.new()
	stroke.effort = 1.0
	stroke.phase = RowingStroke.DRIVE * 0.5
	assert_gt(stroke.power(), 0.9)
	assert_eq(stroke.depth(), 1.0)
	stroke.phase = 0.7
	assert_eq(stroke.power(), 0.0)
	assert_eq(stroke.depth(), 0.0)


func test_the_oars_come_to_rest_softly_when_nobody_rows() -> void:
	var stroke: RowingStroke = RowingStroke.new()
	for i: int in 90:
		stroke.advance(true, STEP)
	assert_eq(stroke.effort, 1.0)
	stroke.advance(false, STEP)
	assert_gt(stroke.effort, 0.9)
	for i: int in 90:
		stroke.advance(false, STEP)
	assert_eq(stroke.effort, 0.0)


func test_the_moored_boat_already_floats_clear_of_everything() -> void:
	assert_true(_boat._is_clear(_boat._spot()))


func test_the_boat_moves_where_its_bow_points_and_glides_between_two_strokes() -> void:
	_row_toward(Vector2(8.5, -17.0), 5.0)
	var before: Vector2 = _boat._spot()
	assert_gt(_boat.speed, 0.4)
	_boat.steer(Vector2.ZERO, STEP)
	var moved: Vector2 = _boat._spot() - before
	assert_gt(moved.normalized().dot(Vector2(sin(_boat.rotation.y), cos(_boat.rotation.y))), 0.95)


func test_one_can_row_from_the_jetty_to_the_island_and_back() -> void:
	var island: Vector2 = Vector2(MillPlan.island.x, MillPlan.island.y)
	var home: Vector2 = MillPlan.spot("boat")
	_row_toward(island, 14.0)
	assert_lt(MillPlan.distance_to_island(_boat.landing()), 0.4)
	_row_toward(home, 18.0)
	assert_lt(_boat._spot().distance_to(home), 2.0)


func test_the_hull_never_goes_through_the_jetty() -> void:
	_row_toward(MillPlan.spot("jetty"), 8.0)
	for along: float in RowingBoat.HULL_ENDS:
		var part: Vector3 = _boat.to_global(Vector3(0.0, 0.0, along))
		assert_gt(MillPlan.distance_to_footbridge(Vector2(part.x, part.z)), RowingBoat.BEAM * 0.25, "%s" % along)


func test_the_rower_keeps_both_hands_on_the_oars_all_along_the_stroke() -> void:
	await _boat.board(_mill.postman())
	var skeleton: Skeleton3D = _mill.postman().character().skeleton()
	Input.action_press(&"move_forward")
	for i: int in 12:
		await wait_physics_frames(12)
		await skeleton.skeleton_updated
		for side: String in RowingBody.SIDES:
			var palm: Vector3 = skeleton.to_global(Limb.origin_of(skeleton, "mixamorig_%sHand" % side))
			assert_lt(palm.distance_to(_boat._body.grips[side]), HAND_ON_THE_OAR, side)
	Input.action_release(&"move_forward")
	await _boat.leave()
	assert_true(_mill.postman().controlled)


func test_pressing_again_while_stepping_aboard_changes_nothing() -> void:
	_boat.board(_mill.postman())
	await wait_physics_frames(5)
	_mill.act()
	_mill.open_the_bag()
	assert_false(_mill.bag.visible, "la page ne s'ouvre pas au milieu de l'enjambée")
	assert_true(_boat.is_boarded())
	await wait_until(func() -> bool: return not _boat.is_stepping, 3.0)
	assert_true(_boat.is_boarded())
