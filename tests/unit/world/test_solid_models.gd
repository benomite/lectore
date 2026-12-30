extends GutTest

const TURRET_HOUSE: PackedScene = preload("res://assets/models/meshy/maison_tourelle.glb")
const HIGHEST_SHARES: Dictionary[PackedScene, float] = {
	preload("res://assets/models/meshy/maison_pierre_rosier.glb"): 0.62,
	preload("res://assets/models/meshy/maison_colombages.glb"): 0.75,
	TURRET_HOUSE: 0.4,
	preload("res://assets/models/meshy/eglise.glb"): 0.33,
}
const LOWEST_SHARE: float = 0.06
const SLITS_AROUND_WINDOWS_SHARE: float = 0.015
const SIDE_MARGIN_SHARE: float = 0.3
const PROBE_STEP: float = 0.02
const PROBE_START: float = 2.0


func test_no_wall_lets_the_eye_into_the_house() -> void:
	for building: PackedScene in HIGHEST_SHARES:
		var walls: ArrayMesh = _walls_of(building)
		for outwards: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
			assert_lt(_open_share_seen_from(outwards, walls, HIGHEST_SHARES[building]), SLITS_AROUND_WINDOWS_SHARE, "%s vu de %s" % [building.resource_path.get_file(), outwards])


func test_no_house_stands_on_a_grey_slab() -> void:
	var walls: ArrayMesh = _walls_of(TURRET_HOUSE)
	var corner: Vector3 = walls.get_aabb().position + Vector3(0.02, 1.0, 0.02)
	assert_eq(walls.generate_triangle_mesh().intersect_ray(corner, Vector3.DOWN), {})


func test_thin_walls_and_roof_edges_are_painted_on_both_sides() -> void:
	assert_string_contains(KitPainter.SHADER.code, "cull_disabled")


func _walls_of(building: PackedScene) -> ArrayMesh:
	var model: Node = autofree(building.instantiate())
	return (model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh as ArrayMesh


func _open_share_seen_from(outwards: Vector3, walls: ArrayMesh, highest_share: float) -> float:
	var surface: TriangleMesh = walls.generate_triangle_mesh()
	var bounds: AABB = walls.get_aabb()
	var across: Vector3 = Vector3.UP.cross(outwards).abs()
	var half_width: float = bounds.size.dot(across) * (0.5 - SIDE_MARGIN_SHARE)
	var probes: int = 0
	var holes: int = 0
	for height: float in _steps(bounds.position.y + bounds.size.y * LOWEST_SHARE, bounds.position.y + bounds.size.y * highest_share):
		for aside: float in _steps(-half_width, half_width):
			var spot: Vector3 = Vector3.UP * height + across * (bounds.get_center().dot(across) + aside)
			probes += 1
			var hit: Dictionary = surface.intersect_ray(spot + outwards * PROBE_START, -outwards)
			if hit.is_empty() or (hit["position"] as Vector3).dot(outwards) < bounds.get_center().dot(outwards):
				holes += 1
	return float(holes) / probes


func _steps(from: float, to: float) -> Array[float]:
	var steps: Array[float] = []
	var step: float = from
	while step <= to:
		steps.append(step)
		step += PROBE_STEP
	return steps
