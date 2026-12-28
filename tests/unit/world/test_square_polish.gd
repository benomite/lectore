extends GutTest
## #199 : ce qui faisait encore carton sur la place. Vues de quatre points du village, les maisons du fond et
## des rues sont peintes dans la palette chaude de la rangée de façades (porte, fenêtres, cheminée) ;
## les couronnes d'arbres sont éclairées sans bande dure et les troncs se lisent comme des troncs ;
## chaque objet est ce qu'il est (banc, carré de légumes) ou n'est plus là ; le sol est un peu lavé
## (ses pavés restent lisibles depuis #211).

const SCENE: PackedScene = preload("res://scenes/world/test_village.tscn")
## Saturation minimale d'un mur « chaud » : en dessous, c'est le beige-gris d'un carton (papier : 0,09).
const MIN_WARM_SATURATION: float = 0.18
## Pas d'échantillonnage des peintures, en pixels.
const SAMPLE_STEP: int = 16
const SETTLE_FRAMES: int = 300
const VIEW_SPOTS: Array[Vector2] = [Vector2(0.0, -3.0), Vector2(-17.0, 1.0), Vector2(0.0, 12.0), Vector2(36.0, 0.0),
		Vector2(8.6, -6.0), Vector2(-8.6, -6.0), Vector2(6.5, 14.0), Vector2(-6.5, 14.0), Vector2(21.0, 14.0), Vector2(-21.0, 14.0)]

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


func _stand_at(spot: Vector2) -> void:
	postman.controlled = false
	postman.walk_direction = Vector3.ZERO
	postman.global_position = Vector3(spot.x, 0.0, spot.y)
	await wait_physics_frames(SETTLE_FRAMES)


# --- Les maisons du fond ------------------------------------------------------------------------

func test_the_scenery_palette_is_warm_like_the_front_row_never_cardboard_grey() -> void:
	for wall: Color in SquareScenery.WARM_WALLS:
		assert_gte(wall.s, MIN_WARM_SATURATION, "%s : un mur coloré, pas beige-gris" % wall)
		assert_gt(wall.r, wall.b, "%s : un ton chaud" % wall)
	for roof: Color in SquareScenery.WARM_ROOFS:
		assert_gt(roof.r, roof.g + 0.2, "%s : un toit de terre cuite" % roof)
		assert_gt(roof.r, roof.b + 0.25, "%s : un toit de terre cuite" % roof)


func test_from_every_spot_of_the_village_every_visible_house_is_painted_in_the_warm_palette() -> void:
	var seen_everywhere: int = 0
	for spot: Vector2 in VIEW_SPOTS:
		await _stand_at(spot)
		var seen: int = 0
		for house: Node3D in scenery.backdrop_houses:
			if not camera.is_position_in_frustum(house.global_position + Vector3.UP * 2.0):
				continue
			seen += 1
			var where: String = "%s, %s" % [spot, house.name]
			var roofs: int = 0
			var doors: int = 0
			var shutters: int = 0
			for piece: Node in house.get_node("Model").get_children():
				var kind: String = String(piece.get_meta(&"kit", ""))
				doors += 1 if kind.ends_with("door") else 0
				shutters += 1 if kind.ends_with("window-shutters") else 0
				for mesh_node: Node in _mesh_nodes(piece):
					var mat: ShaderMaterial = (mesh_node as MeshInstance3D).get_surface_override_material(0) as ShaderMaterial
					assert_not_null(mat, "%s/%s : peint à l'aquarelle" % [where, piece.name])
					if mat == null:
						continue
					var tint: Color = mat.get_shader_parameter(&"tint")
					if kind.begins_with("roof"):
						roofs += 1
						assert_true(SquareScenery.WARM_ROOFS.has(tint), "%s : toit de terre cuite (%s)" % [where, tint])
					elif kind.begins_with("wall"):
						assert_true(SquareScenery.WARM_WALLS.has(tint), "%s : murs dans la palette chaude (%s)" % [where, tint])
			assert_gt(roofs, 0, "%s : un toit en modules du kit" % where)
			assert_eq(doors, 1, "%s : une porte" % where)
			assert_gt(shutters, 0, "%s : des fenêtres à volets" % where)
		seen_everywhere += seen
	assert_gte(seen_everywhere, 4, "des maisons du fond sont dans le cadre au fil de la promenade")


func _mesh_nodes(root: Node) -> Array[Node]:
	var found: Array[Node] = root.find_children("*", "MeshInstance3D", true, false)
	if root is MeshInstance3D:
		found.append(root)
	return found


func test_house_doors_sit_on_the_facade() -> void:
	for house: Node3D in scenery.backdrop_houses:
		for piece: Node in house.get_node("Model").get_children():
			if not String(piece.get_meta(&"kit", "")).ends_with("door"):
				continue
			assert_almost_eq((piece as Node3D).position.z, -0.5, 0.01, "%s : la porte est dans le mur de façade" % house.name)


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
	var basis: Basis = bed.global_basis
	var half_depth_on_z: float = absf(basis.x.z) * bed.size.x * 0.5 + absf(basis.z.z) * bed.size.y * 0.5
	postman.global_position = bed.global_position + Vector3(0.0, -bed.global_position.y, half_depth_on_z + 0.8)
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
	assert_gte(scenery.flower_boxes.size(), 3, "des bacs à fleurs")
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
		for id: String in ["HouseA", "HouseB", "HouseC", "HouseD", "HouseE", "HouseF"]:
			var door: Vector3 = (world.get_node("Houses/%s" % id) as Building).door().global_position
			assert_gt(Vector2(body.global_position.x, body.global_position.z).distance_to(Vector2(door.x, door.z)), 3.0, "%s ne barre pas la porte de %s" % [body.name, id])


# --- Le sol ---------------------------------------------------------------------------------------
# Le sol « plus calme que les maisons » (lavis à 0,85) effaçait les pavés : #211 les rend à la place, voir
# `test_the_square_shows_its_painted_cobbles` (test_square_in_round.gd).

func test_the_wash_lightens_the_ground_painting_a_little() -> void:
	var raw: Vector2 = _albedo_stats(PaintedFace.material(PaintedFace.GROUND))
	var washed: Vector2 = _albedo_stats(PaintedFace.washed_ground())
	assert_gt(washed.x, raw.x, "le lavis éclaircit le sol (%.2f → %.2f)" % [raw.x, washed.x])
