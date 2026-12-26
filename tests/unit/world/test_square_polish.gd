extends GutTest
## #199 : ce qui faisait encore carton sur la place. Vues des 4 zones de caméra, les maisons du fond et
## des rues sont peintes dans la palette chaude de la rangée de façades (porte, fenêtres, cheminée) ;
## les couronnes d'arbres sont éclairées sans bande dure et les troncs se lisent comme des troncs ;
## chaque objet est ce qu'il est (banc, carré de légumes) ou n'est plus là ; le sol est plus clair et
## plus calme que les maisons.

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


# --- Les arbres ----------------------------------------------------------------------------------

## La lumière en paliers du shader `painted_face` (fonction `light()`), pour une face éclairée à `lit`.
static func _band(lit: float, steps: int, softness: float) -> float:
	var scaled: float = lit * float(steps)
	var band: float = (floorf(scaled) + smoothstep(0.5 - softness, 0.5 + softness, scaled - floorf(scaled))) / float(steps)
	return clampf(band, 0.0, 1.0)


func test_tree_crowns_are_lit_softly_with_no_hard_band_across_them() -> void:
	assert_gt(dressing.trees.size(), 2)
	for tree: Node3D in dressing.trees:
		var blobs: int = 0
		for child: Node in tree.get_children():
			if not String(child.name).begins_with("Foliage"):
				continue
			blobs += 1
			var mat: ShaderMaterial = _material(child as MeshInstance3D)
			assert_not_null(mat, "%s/%s : feuillage peint" % [tree.name, child.name])
			var steps: int = int(mat.get_shader_parameter(&"light_steps")) if mat.get_shader_parameter(&"light_steps") != null else 2
			var softness: float = float(mat.get_shader_parameter(&"step_softness"))
			# Pas de marche : de part et d'autre de chaque palier, la lumière ne saute pas.
			var worst: float = 0.0
			for i: int in range(1, 100):
				var lit: float = float(i) / 100.0
				worst = maxf(worst, absf(_band(lit + 0.01, steps, softness) - _band(lit, steps, softness)))
			assert_lt(worst, 0.06, "%s/%s : aucune bande dure à travers la couronne (saut %.2f)" % [tree.name, child.name, worst])
			assert_gt(float(mat.get_shader_parameter(&"light_wrap")), 0.0, "%s/%s : la lumière tourne autour de la boule" % [tree.name, child.name])
			assert_lt(float(mat.get_shader_parameter(&"shadow_weight")), 0.5, "%s/%s : l'ombre portée voile sans rayer" % [tree.name, child.name])
			var tint: Color = mat.get_shader_parameter(&"tint")
			assert_gt(tint.g, tint.r, "%s/%s : un feuillage vert" % [tree.name, child.name])
			assert_gt(tint.g, tint.b + 0.2, "%s/%s : un feuillage vert" % [tree.name, child.name])
		assert_gte(blobs, 4, "%s : une couronne ronde de plusieurs masses" % tree.name)


func test_the_old_hard_step_would_draw_a_band() -> void:
	# Garde-fou du test précédent : l'ancien réglage (palier net, 0,04) dessine bien une marche.
	var worst: float = 0.0
	for i: int in range(1, 100):
		var lit: float = float(i) / 100.0
		worst = maxf(worst, absf(_band(lit + 0.01, 2, 0.04) - _band(lit, 2, 0.04)))
	assert_gt(worst, 0.12, "un palier net fait une bande")


func test_trunks_read_as_trunks() -> void:
	var darkest_wall: float = 1.0
	for wall: Color in SquareScenery.WARM_WALLS:
		darkest_wall = minf(darkest_wall, _luminance(wall))
	for tree: Node3D in dressing.trees:
		var trunk: MeshInstance3D = tree.get_node("Trunk") as MeshInstance3D
		var cylinder: CylinderMesh = trunk.mesh as CylinderMesh
		assert_gte(cylinder.bottom_radius, 0.25, "%s : un tronc épais, pas une baguette" % tree.name)
		assert_gt(cylinder.bottom_radius, cylinder.top_radius, "%s : le tronc s'affine vers le haut" % tree.name)
		var bark: Color = _tint(trunk)
		assert_true(bark.r > bark.g and bark.g > bark.b, "%s : un tronc brun (%s)" % [tree.name, bark])
		assert_lt(_luminance(bark), darkest_wall - 0.25, "%s : l'écorce est plus sombre que les murs" % tree.name)
		var lowest_crown: float = INF
		for child: Node in tree.get_children():
			if String(child.name).begins_with("Foliage"):
				lowest_crown = minf(lowest_crown, (child as Node3D).position.y)
		assert_gt(trunk.position.y + cylinder.height * 0.5, lowest_crown, "%s : le tronc entre dans la couronne" % tree.name)
		assert_not_null(tree.get_node_or_null("Root"), "%s : un pied évasé" % tree.name)
		assert_not_null(tree.get_node_or_null("Branch0"), "%s : des branches" % tree.name)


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


func test_the_bench_reads_as_a_bench() -> void:
	var bench: Node3D = scenery.get_node("Props/Bench") as Node3D
	var parts: Array[Node] = bench.find_children("*", "MeshInstance3D", true, false)
	assert_gte(parts.size(), 4, "une assise, un dossier et des pieds")
	for part: Node in parts:
		assert_not_null(_material(part as MeshInstance3D), "le banc est peint")


# --- Le sol ---------------------------------------------------------------------------------------

func test_the_ground_is_lighter_and_calmer_than_every_house() -> void:
	var ground: ShaderMaterial = _material(world.get_node("Ground") as MeshInstance3D)
	assert_not_null(ground, "le sol est en face peinte")
	var floor_stats: Vector2 = _albedo_stats(ground)
	var walls: Array[ShaderMaterial] = []
	for house: Node3D in scenery.backdrop_houses:
		walls.append(_material(house.get_node("Walls") as MeshInstance3D))
	for building: Node in world.find_children("*", "Building", true, false):
		walls.append(_material(building.get_node("Walls") as MeshInstance3D))
	for mat: ShaderMaterial in walls:
		var house_stats: Vector2 = _albedo_stats(mat)
		assert_gt(floor_stats.x, house_stats.x + 0.04,"le sol (%.2f) est plus clair que les murs (%.2f)" % [floor_stats.x, house_stats.x])
		assert_lt(floor_stats.y, house_stats.y * 0.6, "le sol (%.2f) est plus calme que les murs (%.2f)" % [floor_stats.y, house_stats.y])


func test_the_wash_lightens_and_calms_the_ground_painting() -> void:
	var raw: Vector2 = _albedo_stats(PaintedFace.material(PaintedFace.GROUND))
	var washed: Vector2 = _albedo_stats(PaintedFace.washed_ground())
	assert_gt(washed.x, raw.x + 0.1, "le lavis éclaircit le sol (%.2f → %.2f)" % [raw.x, washed.x])
	assert_lt(washed.y, raw.y * 0.5, "le lavis calme le sol (%.2f → %.2f)" % [raw.y, washed.y])
