extends GutTest
## #249, #347 : vue d'une vraie tournée, depuis la caméra du village posée devant chaque bâtiment livrable,
## rien ne se met entre la caméra et le facteur, la scène devant la porte, la porte et les boîtes aux lettres ;
## rien ne remplit le premier plan. La clôture de l'étang faisait une grande boîte rouge devant la poste et la
## maison A, le carré de légumes et l'étal flottaient au milieu de la place devant les maisons B et C.

const ROUND: PackedScene = preload("res://scenes/main/round.tscn")
const BUILDINGS: Dictionary = {
	"PostOffice": "PostOffice",
	"HouseA": "Houses/HouseA",
	"HouseB": "Houses/HouseB",
	"HouseC": "Houses/HouseC",
	"HouseD": "Houses/HouseD",
	"HouseE": "Houses/HouseE",
	"HouseF": "Houses/HouseF",
}
## Le temps que la caméra, qui glisse à vitesse bornée, rejoigne un facteur posé à l'autre bout du village.
const SETTLE_FRAMES: int = 240
## Où le facteur se tient devant une porte : à cette distance, du côté de la façade.
const DOOR_STAND: float = 0.5
const LETTER_BOXES: Array[String] = ["PostOffice/Postbox", "PostOffice/Parcel", "PathDecor/ToHouseA/LaneMailbox"]
## Ce qui vit sur la place passe devant la caméra sans être un objet posé : le villageois, les oiseaux, Pompon.
const LIVING: Array[String] = ["Villager", "Flock", "Pompon", "Life"]
## La scène que filme la zone : le sol devant la façade du bâtiment (marge de chaque côté, profondeur
## depuis la ligne des portes), à hauteur des pieds et de la tête du facteur.
const STAGE_MARGIN: float = 0.5
const STAGE_DEPTHS: Array[float] = [1.0, 2.0, 3.0, 4.0]
const STAGE_HEIGHTS: Array[float] = [0.2, 1.6]
const STAGE_STEP: float = 0.4
## Une pièce plus basse que ça est posée à plat sur le sol (la rivière, le pont) : elle ne cache rien.
const FLAT: float = 0.06
## Part maximale du cadre sûr qu'un objet du premier plan (plus près de la caméra que le facteur) couvre.
const MAX_FOREGROUND_SHARE: float = 0.05
## Un bac est adossé quand son dos est à moins de ça du mur (ou du perron) du bâtiment, sur toute sa largeur.
const WALL_TOUCH: float = 0.1
## La hauteur à laquelle on cherche le mur derrière un bac, et le pas le long du bac.
const WALL_PROBE_HEIGHT: float = 0.35
const WALL_PROBE_STEP: float = 0.1
## Demi-largeur d'une porte : aucun bac devant.
const DOOR_HALF_WIDTH: float = 0.4

var world: Node3D
var postman: Postman
var camera: GuidedCamera


func before_each() -> void:
	var scene: RoundScene = ROUND.instantiate() as RoundScene
	scene.autostart = false
	scene.speaker = func(_t: String) -> void: pass
	scene.wait_for_speech = false
	add_child_autofree(scene)
	world = scene.get_node("Village/WorldView/World/PostOfficeSquare") as Node3D
	postman = world.get_node("Postman") as Postman
	camera = world.get_node("Camera") as GuidedCamera
	postman.controlled = false
	await wait_physics_frames(2)


func _stand(at: Vector3) -> void:
	postman.walk_direction = Vector3.ZERO
	postman.global_position = at
	await wait_physics_frames(SETTLE_FRAMES)


func _is_living(node: Node) -> bool:
	for path: String in LIVING:
		var living: Node = world.get_node_or_null(path)
		if living != null and (living == node or living.is_ancestor_of(node)):
			return true
	return false


## Les volumes posés sur la place, hors ce que la zone filme (`filmed`) : la boîte englobante de chacun.
func _volumes(filmed: Array[Node]) -> Dictionary:
	var out: Dictionary = {}
	for node: Node in world.find_children("*", "VisualInstance3D", true, false):
		var visual: VisualInstance3D = node as VisualInstance3D
		if visual is Light3D or not visual.is_visible_in_tree() or _is_living(visual):
			continue
		var skip: bool = false
		for target: Node in filmed:
			skip = skip or target == visual or target.is_ancestor_of(visual)
		if skip:
			continue
		var box: AABB = visual.global_transform * visual.get_aabb()
		if box.size.y >= FLAT:
			out[visual] = box
	return out


static func _global_bounds(model: Node3D) -> AABB:
	var meshes: Array[MeshInstance3D] = KitModel.meshes(model)
	var bounds: AABB = meshes[0].global_transform * meshes[0].mesh.get_aabb()
	for mesh: MeshInstance3D in meshes:
		bounds = bounds.merge(mesh.global_transform * mesh.mesh.get_aabb())
	return bounds


func _stage_points(building: HeroBuilding) -> Array[Vector3]:
	var bounds: AABB = _global_bounds(building.model_node())
	var points: Array[Vector3] = []
	var front: float = building.global_basis.z.z
	var x: float = bounds.position.x - STAGE_MARGIN
	while x <= bounds.end.x + STAGE_MARGIN:
		for depth: float in STAGE_DEPTHS:
			for y: float in STAGE_HEIGHTS:
				points.append(Vector3(x, y, building.global_position.z + front * depth))
		x += STAGE_STEP
	return points


func _filmed(building_name: String) -> Dictionary:
	var building: HeroBuilding = world.get_node(BUILDINGS[building_name]) as HeroBuilding
	var points: Dictionary = {}
	if building.global_basis.z.z > 0.0:
		for point: Vector3 in _stage_points(building):
			points[point] = "le sol devant %s" % building.name
	points[building.door().global_position + Vector3.UP * 1.0] = "la porte de %s" % building.name
	points[postman.global_position + Vector3.UP * 0.2] = "les pieds du facteur"
	points[postman.global_position + Vector3.UP * 1.6] = "la tête du facteur"
	for path: String in LETTER_BOXES:
		var box: Node3D = world.get_node(path) as Node3D
		var center: Vector3 = box.global_position + Vector3.UP * 0.5
		if camera.is_position_in_frustum(center):
			points[center] = path
	return points


func test_nothing_stands_between_the_camera_and_what_the_zone_films() -> void:
	for zone_name: String in BUILDINGS:
		var building: Building = world.get_node(BUILDINGS[zone_name]) as Building
		for stand: Vector3 in [building.door().global_position + building.global_basis.z * 2.5, building.door().global_position + building.global_basis.z * DOOR_STAND]:
			await _stand(stand)
			var eye: Vector3 = camera.global_position
			var filmed: Array[Node] = [postman, building]
			for path: String in LETTER_BOXES:
				filmed.append(world.get_node(path))
			var volumes: Dictionary = _volumes(filmed)
			var points: Dictionary = _filmed(zone_name)
			for visual: VisualInstance3D in volumes:
				var box: AABB = volumes[visual]
				for point: Vector3 in points:
					if box.intersects_segment(eye, point) != null:
						fail_test("%s (facteur en %s) : %s cache %s" % [zone_name, stand, world.get_path_to(visual), points[point]])
						break
	assert_true(true, "les quatre zones regardées")


## L'objet posé auquel appartient une pièce : un enfant direct d'un groupe du décor (`Scenery/Props/Market/Stall`,
## `PathDecor/ToHouseC/VegetableBed`, `Trees/Tree1`) ou un nœud de la place (`Pond`).
func _placed_object(visual: Node) -> String:
	var parts: PackedStringArray = String(world.get_path_to(visual)).split("/")
	var depth: int = 1
	match parts[0]:
		"Scenery":
			depth = 4 if parts[1] == "Props" or parts[1] == "Streets" else 3
		"PathDecor":
			depth = 3
		"Houses", "Signs":
			depth = 2
		"Trees":
			depth = 2
	return "/".join(parts.slice(0, mini(depth, parts.size())))


func _screen_box(box: AABB) -> Rect2:
	var low: Vector2 = Vector2(INF, INF)
	var high: Vector2 = Vector2(-INF, -INF)
	for corner: int in 8:
		var point: Vector3 = box.get_endpoint(corner)
		if camera.is_position_behind(point):
			continue
		var screen: Vector2 = camera.unproject_position(point)
		low = low.min(screen)
		high = high.max(screen)
	return Rect2(low, high - low) if low.x != INF else Rect2()


func test_nothing_fills_the_foreground_of_any_zone() -> void:
	var frame: Vector2 = camera.get_viewport().get_visible_rect().size
	var safe: Rect2 = Rect2(frame * camera.safe_margin, frame * (1.0 - 2.0 * camera.safe_margin))
	for zone_name: String in BUILDINGS:
		var building: Building = world.get_node(BUILDINGS[zone_name]) as Building
		await _stand(building.door().global_position + building.global_basis.z * 2.5)
		var postman_distance: float = camera.global_position.distance_to(postman.global_position)
		var objects: Dictionary = {}
		var volumes: Dictionary = _volumes([postman, building])
		for visual: VisualInstance3D in volumes:
			var box: AABB = volumes[visual]
			var nearest: float = INF
			for corner: int in 8:
				nearest = minf(nearest, camera.global_position.distance_to(box.get_endpoint(corner)))
			if nearest >= postman_distance:
				continue
			var key: String = _placed_object(visual)
			if key.begins_with("Signs/"):
				continue
			objects[key] = (objects[key] as AABB).merge(box) if objects.has(key) else box
		for key: String in objects:
			var covered: Rect2 = _screen_box(objects[key]).intersection(safe)
			var share: float = covered.get_area() / safe.get_area()
			assert_lte(share, MAX_FOREGROUND_SHARE, "%s : %s remplit %d %% du cadre au premier plan" % [zone_name, key, roundi(share * 100.0)])


func _hero_buildings() -> Array[HeroBuilding]:
	var out: Array[HeroBuilding] = []
	for path: String in BUILDINGS.values():
		out.append(world.get_node(path) as HeroBuilding)
	return out


## Le premier point du segment `from` → `to` qui touche un bâtiment (son modèle tel qu'il est peint), ou null.
func _first_wall_hit(from: Vector3, to: Vector3) -> Variant:
	var best: Variant = null
	for building: HeroBuilding in _hero_buildings():
		for mesh: MeshInstance3D in KitModel.meshes(building.model_node()):
			var to_local: Transform3D = mesh.global_transform.affine_inverse()
			var hit: Dictionary = mesh.mesh.generate_triangle_mesh().intersect_segment(to_local * from, to_local * to)
			if hit.is_empty():
				continue
			var point: Vector3 = mesh.global_transform * (hit["position"] as Vector3)
			if best == null or from.distance_to(point) < from.distance_to(best as Vector3):
				best = point
	return best


func test_every_flower_box_leans_on_a_wall_across_its_whole_width() -> void:
	var scenery: SquareScenery = world.get_node("Scenery") as SquareScenery
	assert_gte(scenery.flower_boxes.size(), 3, "des bacs à fleurs sur la place")
	for box: Node3D in scenery.flower_boxes:
		var bounds: AABB = _global_bounds(box)
		var x: float = bounds.position.x + WALL_PROBE_STEP * 0.5
		while x < bounds.end.x:
			var hit: Variant = _first_wall_hit(Vector3(x, WALL_PROBE_HEIGHT, bounds.end.z), Vector3(x, WALL_PROBE_HEIGHT, bounds.position.z - 2.0))
			assert_not_null(hit, "%s : un mur derrière le bac en x = %.2f" % [box.name, x])
			if hit != null:
				assert_almost_eq((hit as Vector3).z, bounds.position.z, WALL_TOUCH, "%s : le dos du bac touche le mur en x = %.2f" % [box.name, x])
			x += WALL_PROBE_STEP


func test_no_flower_box_stands_in_front_of_a_door() -> void:
	var scenery: SquareScenery = world.get_node("Scenery") as SquareScenery
	for box: Node3D in scenery.flower_boxes:
		var bounds: AABB = _global_bounds(box)
		for building: HeroBuilding in _hero_buildings():
			var door_x: float = building.door().global_position.x
			var clear: bool = bounds.end.x <= door_x - DOOR_HALF_WIDTH or bounds.position.x >= door_x + DOOR_HALF_WIDTH
			assert_true(clear, "%s devant la porte de %s" % [box.name, building.name])


func test_the_vegetable_bed_lies_along_a_wall_not_in_the_middle_of_the_square() -> void:
	for node: Node in world.find_children("*", "VegetableBed", true, false):
		var bed: VegetableBed = node as VegetableBed
		var center: Vector3 = Vector3(bed.global_position.x, WALL_PROBE_HEIGHT, bed.global_position.z)
		var half: Vector3 = bed.global_basis * Vector3(bed.size.x * 0.5, 0.0, bed.size.y * 0.5)
		var leans: bool = false
		for direction: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
			var reach: float = absf(half.dot(direction))
			var hit: Variant = _first_wall_hit(center, center + direction * (reach + 1.0))
			leans = leans or (hit != null and center.distance_to(hit as Vector3) - reach <= WALL_TOUCH)
		assert_true(leans, "%s : adossé au mur d'un bâtiment" % bed.get_path())
