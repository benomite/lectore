extends GutTest
## #199 : ce qui faisait encore carton sur la place. Vues des 4 zones de caméra, les maisons du fond et
## des rues sont peintes dans la palette chaude de la rangée de façades (porte, fenêtres, cheminée) ;
## les couronnes d'arbres sont éclairées sans bande dure et les troncs se lisent comme des troncs ;
## chaque objet est ce qu'il est (banc, carré de légumes) ou n'est plus là ; le sol est un peu lavé
## (ses pavés restent lisibles depuis #211).

const SCENE: PackedScene = preload("res://scenes/world/test_village.tscn")
## Saturation minimale d'un mur « chaud » : en dessous, c'est le beige-gris d'un carton (papier : 0,09).
const MIN_WARM_SATURATION: float = 0.18
## Pas d'échantillonnage des peintures, en pixels.
const SAMPLE_STEP: int = 16

var root: Control
var world: Node3D
var postman: Postman
var camera: GuidedCamera
var scenery: SquareScenery
var dressing: SquareDressing
## Les images des peintures, lues une fois.
var _images: Dictionary = {}


func before_each() -> void:
	root = SCENE.instantiate() as Control
	add_child_autofree(root)
	world = root.get_node("WorldView/World/PostOfficeSquare") as Node3D
	postman = world.get_node("Postman") as Postman
	camera = world.get_node("Camera") as GuidedCamera
	scenery = world.get_node("Scenery") as SquareScenery
	dressing = world as SquareDressing
	await wait_physics_frames(3)


func _material(mesh: MeshInstance3D) -> ShaderMaterial:
	var mat: ShaderMaterial = mesh.get_surface_override_material(0) as ShaderMaterial
	if mat == null or mat.shader != PaintedFace.SHADER:
		return null
	return mat


func _tint(mesh: MeshInstance3D) -> Color:
	var tint: Color = _material(mesh).get_shader_parameter(&"tint")
	return tint


static func _luminance(c: Color) -> float:
	return 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b


## Moyenne et écart-type de la luminance de ce que peint un matériau `PaintedFace` (peinture x teinte,
## puis lavis), lus dans l'image source de la peinture. x = moyenne, y = écart-type.
func _albedo_stats(mat: ShaderMaterial) -> Vector2:
	var painting: Texture2D = mat.get_shader_parameter(&"painting") as Texture2D
	var path: String = painting.resource_path
	if not _images.has(path):
		_images[path] = Image.load_from_file(ProjectSettings.globalize_path(path))
	var image: Image = _images[path] as Image
	assert_not_null(image, "la peinture %s se lit" % path)
	var tint: Color = mat.get_shader_parameter(&"tint")
	var wash_value: Variant = mat.get_shader_parameter(&"wash")
	var wash: float = 0.0 if wash_value == null else float(wash_value)
	var wash_color: Color = Color.WHITE
	if mat.get_shader_parameter(&"wash_color") != null:
		wash_color = mat.get_shader_parameter(&"wash_color")
	var values: PackedFloat32Array = PackedFloat32Array()
	for y: int in range(0, image.get_height(), SAMPLE_STEP):
		for x: int in range(0, image.get_width(), SAMPLE_STEP):
			var p: Color = image.get_pixel(x, y)
			var paint: Color = Color(p.r * tint.r, p.g * tint.g, p.b * tint.b)
			values.append(_luminance(paint.lerp(wash_color, wash)))
	var mean: float = 0.0
	for v: float in values:
		mean += v
	mean /= float(values.size())
	var variance: float = 0.0
	for v: float in values:
		variance += (v - mean) * (v - mean)
	return Vector2(mean, sqrt(variance / float(values.size())))


func _stand_in(zone: CameraZone) -> void:
	postman.controlled = false
	postman.walk_direction = Vector3.ZERO
	postman.global_position = zone.global_position
	await wait_physics_frames(90)


# --- Les maisons du fond ------------------------------------------------------------------------

func test_the_scenery_palette_is_warm_like_the_front_row_never_cardboard_grey() -> void:
	for wall: Color in SquareScenery.WARM_WALLS:
		assert_gte(wall.s, MIN_WARM_SATURATION, "%s : un mur coloré, pas beige-gris" % wall)
		assert_gt(wall.r, wall.b, "%s : un ton chaud" % wall)
	for roof: Color in SquareScenery.WARM_ROOFS:
		assert_gt(roof.r, roof.g + 0.2, "%s : un toit de terre cuite" % roof)
		assert_gt(roof.r, roof.b + 0.25, "%s : un toit de terre cuite" % roof)


func test_from_every_camera_zone_every_visible_house_is_painted_in_the_warm_palette() -> void:
	for node: Node in world.get_node("CameraZones").get_children():
		var zone: CameraZone = node as CameraZone
		await _stand_in(zone)
		assert_eq(camera.zone(), zone, "%s : le plan est pris" % zone.name)
		var seen: int = 0
		for house: Node3D in scenery.backdrop_houses:
			var walls: MeshInstance3D = house.get_node("Walls") as MeshInstance3D
			var roof: MeshInstance3D = house.get_node("Roof") as MeshInstance3D
			if not (camera.is_position_in_frustum(walls.global_position) or camera.is_position_in_frustum(roof.global_position)):
				continue
			seen += 1
			var where: String = "%s, %s" % [zone.name, house.name]
			assert_not_null(_material(walls), "%s : murs peints" % where)
			assert_not_null(_material(roof), "%s : toit peint" % where)
			if _material(walls) == null or _material(roof) == null:
				continue
			assert_true(SquareScenery.WARM_WALLS.has(_tint(walls)), "%s : murs dans la palette chaude (%s)" % [where, _tint(walls)])
			assert_true(SquareScenery.WARM_ROOFS.has(_tint(roof)), "%s : toit de terre cuite (%s)" % [where, _tint(roof)])
			assert_not_null(house.get_node_or_null("Door"), "%s : une porte" % where)
			assert_not_null(house.get_node_or_null("Window0"), "%s : une fenêtre" % where)
			assert_not_null(house.get_node_or_null("Shutter0L"), "%s : des volets" % where)
			assert_not_null(house.get_node_or_null("Chimney"), "%s : une cheminée" % where)
		assert_gte(seen, 3, "%s : des maisons du fond sont dans le cadre" % zone.name)


func test_house_details_sit_on_the_facade_and_inside_the_wall() -> void:
	for house: Node3D in scenery.backdrop_houses:
		var box: BoxMesh = (house.get_node("Walls") as MeshInstance3D).mesh as BoxMesh
		for part_name: String in ["Door", "Window0", "Shutter0L", "Shutter0R"]:
			var part: MeshInstance3D = house.get_node(part_name) as MeshInstance3D
			var size: Vector3 = (part.mesh as BoxMesh).size
			assert_almost_eq(part.position.z, 0.0, 0.05, "%s/%s est sur la façade" % [house.name, part_name])
			assert_lte(absf(part.position.x) + size.x * 0.5, box.size.x * 0.5, "%s/%s ne dépasse pas du mur" % [house.name, part_name])
			assert_lte(part.position.y + size.y * 0.5, box.size.y, "%s/%s reste sous le toit" % [house.name, part_name])


# --- Les objets de la place ----------------------------------------------------------------------

func test_no_flat_strip_lies_on_the_square_any_more() -> void:
	# Une tache plate ne peut être que la rivière ou le pont : un objet a son volume.
	for node: Node in world.find_children("*", "GroundPatch", true, false):
		assert_true(String(node.name) in ["River", "Bridge"],"%s : une tache plate qui ne se lit pas comme un objet" % node.get_path())
	assert_null(world.get_node_or_null("PathDecor/ToHouseA/Lane"), "la barre jaune n'est plus devant la poste")


func test_the_vegetable_bed_is_a_raised_bed_with_vegetables_in_it() -> void:
	var beds: Array[Node] = world.find_children("*", "VegetableBed", true, false)
	assert_gte(beds.size(), 1, "un carré de légumes sur la place")
	for node: Node in beds:
		var bed: VegetableBed = node as VegetableBed
		for border: String in ["BorderFront", "BorderBack", "BorderLeft", "BorderRight"]:
			assert_not_null(bed.get_node_or_null(border), "%s : un bord de bois" % border)
		assert_gte(bed.vegetables.size(), 6, "des légumes dans le bac")
		for vegetable: MeshInstance3D in bed.vegetables:
			var top: float = vegetable.position.y + vegetable.mesh.get_aabb().end.y
			assert_gt(top, bed.soil_top() + 0.15, "%s dépasse de la terre" % vegetable.name)
			assert_not_null(_material(vegetable), "%s est peint" % vegetable.name)
		assert_not_null(_material(bed), "la terre est peinte")
		assert_almost_eq(bed.global_position.y, VegetableBed.HEIGHT * 0.5, 0.01, "le bac est posé sur le sol")
		assert_eq(bed.find_children("*", "StaticBody3D", true, false).size(), 1, "le facteur ne marche pas dans les légumes")


func test_the_postman_walks_around_the_vegetable_bed() -> void:
	var bed: VegetableBed = world.find_children("*", "VegetableBed", true, false)[0] as VegetableBed
	postman.controlled = false
	postman.global_position = bed.global_position + Vector3(0.0, -bed.global_position.y, bed.size.y * 0.5 + 0.8)
	postman.walk_direction = Vector3(0.0, 0.0, -1.0)
	await wait_physics_frames(90)
	assert_gt(postman.global_position.z, bed.global_position.z, "le bac arrête le facteur")


func _kit_meshes(nodes: Array[Node3D]) -> int:
	var count: int = 0
	for node: Node3D in nodes:
		count += KitModel.meshes(node).size()
	return count


func test_the_square_is_furnished_with_kit_models() -> void:
	assert_gte(scenery.benches.size(), 2, "des bancs")
	assert_gte(scenery.lanterns.size(), 4, "des lanternes")
	assert_gte(scenery.flower_boxes.size(), 4, "des bacs à fleurs")
	assert_gte(scenery.hedges.size(), 2, "des haies")
	assert_not_null(scenery.stall, "un étal")
	assert_not_null(scenery.cart, "une charrette")
	assert_not_null(scenery.get_node_or_null("Props/Benches/Bench"), "le banc d'origine est toujours là")
	for group: Array[Node3D] in [scenery.benches, scenery.lanterns, scenery.hedges, scenery.flower_boxes]:
		assert_gte(_kit_meshes(group), group.size(), "chaque pièce est un modèle du kit")
	assert_gt(KitModel.meshes(scenery.fountain).size(), 0, "la fontaine est un modèle du kit")


func test_only_the_fountain_the_stall_and_the_cart_have_a_body() -> void:
	var bodies: Array[Node] = scenery.get_node("Props").find_children("*", "CollisionObject3D", true, false)
	assert_eq(bodies.size(), 3, "fontaine, étal, charrette : rien d'autre ne barre le facteur")
	for body: Node in bodies:
		assert_true(body == scenery.fountain or body == scenery.stall or body == scenery.cart, "%s est attendu" % body.name)


func test_the_market_stays_off_the_paths_to_the_doors() -> void:
	for body: Node3D in [scenery.stall, scenery.cart]:
		for id: String in ["HouseA", "HouseB", "HouseC"]:
			var door: Vector3 = (world.get_node("Houses/%s" % id) as Building).door().global_position
			assert_gt(Vector2(body.global_position.x, body.global_position.z).distance_to(Vector2(door.x, door.z)), 3.0, "%s ne barre pas la porte de %s" % [body.name, id])


# --- Le sol ---------------------------------------------------------------------------------------
# Le sol « plus calme que les maisons » (lavis à 0,85) effaçait les pavés : #211 les rend à la place, voir
# `test_the_square_shows_its_painted_cobbles` (test_square_in_round.gd).

func test_the_wash_lightens_the_ground_painting_a_little() -> void:
	var raw: Vector2 = _albedo_stats(PaintedFace.material(PaintedFace.GROUND))
	var washed: Vector2 = _albedo_stats(PaintedFace.washed_ground())
	assert_gt(washed.x, raw.x, "le lavis éclaircit le sol (%.2f → %.2f)" % [raw.x, washed.x])
