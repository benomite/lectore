extends GutTest
## #227 : toute la place bâtie avec le kit est peinte à l'aquarelle, vue dans la vraie tournée
## (`round.tscn`) : murs, toits, mobilier, arbres, bannière, décorations gagnées ; jamais la palette plate
## du kit ni un aplat fait en code. Les mots restent sur leurs étiquettes blanches, hors du monde 3D.

const ROUND: PackedScene = preload("res://scenes/main/round.tscn")
const REWARDS: String = "res://data/rewards.json"

var round_scene: RoundScene
var world: Node3D


func before_each() -> void:
	round_scene = ROUND.instantiate() as RoundScene
	round_scene.autostart = false
	round_scene.speaker = func(_t: String) -> void: pass
	round_scene.wait_for_speech = false
	add_child_autofree(round_scene)
	await wait_physics_frames(3)
	world = round_scene.find_child("PostOfficeSquare", true, false) as Node3D


func _kit_meshes() -> Array[MeshInstance3D]:
	var found: Array[MeshInstance3D] = []
	for node: Node in world.find_children("*", "MeshInstance3D", true, false):
		if KitModel.is_part_of_kit_model(node):
			found.append(node as MeshInstance3D)
	return found


func test_every_kit_model_of_the_round_is_painted_in_watercolor() -> void:
	var meshes: Array[MeshInstance3D] = _kit_meshes()
	assert_gt(meshes.size(), 300, "la place bâtie avec le kit : maisons, rues, mobilier, arbres")
	var flat: Array[String] = []
	for mesh: MeshInstance3D in meshes:
		if not KitModel.is_watercolor(mesh):
			flat.append(String(mesh.get_path()))
	assert_eq(flat.size(), 0, "des modèles du kit encore à la palette plate : %s" % str(flat.slice(0, 5)))


func test_the_four_main_buildings_wear_painted_walls_and_roofs() -> void:
	for path: String in ["PostOffice", "Houses/HouseA", "Houses/HouseB", "Houses/HouseC"]:
		var house: KitHouse = world.get_node(path) as KitHouse
		var families: Dictionary = {}
		for mesh: MeshInstance3D in KitModel.meshes(house.get_node("Model")):
			assert_true(KitModel.is_watercolor(mesh), "%s/%s est peint" % [path, mesh.name])
			var material: ShaderMaterial = mesh.get_surface_override_material(0) as ShaderMaterial
			families[(material.get_shader_parameter(&"painting") as Texture2D).resource_path] = true
		assert_gte(families.size(), 2, "%s : une peinture pour les murs, une autre pour le toit" % path)


func test_the_red_banner_of_the_post_office_is_painted_and_stays_red() -> void:
	var banner: Node3D = world.get_node("PostOffice/Banner") as Node3D
	var meshes: Array[MeshInstance3D] = KitModel.meshes(banner)
	assert_gt(meshes.size(), 0)
	for mesh: MeshInstance3D in meshes:
		assert_true(KitModel.is_watercolor(mesh), "la bannière est peinte")
		var material: ShaderMaterial = mesh.get_surface_override_material(0) as ShaderMaterial
		assert_gte(float(material.get_shader_parameter(&"palette_mix")), 0.8, "la couleur de la bannière vient de la palette du kit")


func test_the_square_furniture_is_watercolor_with_a_painting_each() -> void:
	var scenery: SquareScenery = world.get_node("Scenery") as SquareScenery
	var groups: Array[Node3D] = [scenery.fountain, scenery.stall, scenery.cart]
	groups.append_array(scenery.benches)
	groups.append_array(scenery.lanterns)
	groups.append_array(scenery.flower_boxes)
	groups.append_array(scenery.hedges)
	for group: Node3D in groups:
		var meshes: Array[MeshInstance3D] = KitModel.meshes(group)
		assert_gt(meshes.size(), 0, "%s a un volume" % group.name)
		for mesh: MeshInstance3D in meshes:
			var material: ShaderMaterial = mesh.get_surface_override_material(0) as ShaderMaterial
			assert_not_null(material, "%s est peint" % group.name)
			assert_not_null(material.get_shader_parameter(&"painting"), "%s a une vraie peinture" % group.name)


func test_the_wind_blows_on_a_watercolor_tree_without_sliding_its_painting() -> void:
	var code: String = (load("res://shaders/kit_watercolor.gdshader") as Shader).code
	var vertex: String = code.substr(code.find("void vertex()"), code.find("vec3 triplanar") - code.find("void vertex()"))
	assert_true(vertex.contains("world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz"), "la peinture est posée avant le vent")
	assert_lt(vertex.find("world_pos ="), vertex.find("VERTEX +="), "le vent bouge les sommets après la pose de la peinture")


func test_won_decorations_are_kit_models_in_watercolor() -> void:
	var rewards: Array = (JSON.parse_string(FileAccess.get_file_as_string(REWARDS)) as Dictionary).get("rewards", [])
	var decor: PostOfficeDecor = round_scene.decor()
	decor.show_owned(PostOfficeDecor.SPOTS.keys(), rewards)
	assert_eq(decor.shown.size(), PostOfficeDecor.SPOTS.size(), "chaque décoration est posée")
	for piece: Node in decor.get_children():
		var meshes: Array[MeshInstance3D] = KitModel.meshes(piece)
		assert_gt(meshes.size(), 0, "%s a un volume" % piece.name)
		for mesh: MeshInstance3D in meshes:
			assert_true(KitModel.is_watercolor(mesh), "%s est peint à l'aquarelle" % piece.name)
			assert_false(mesh.mesh is CylinderMesh or mesh.mesh is SphereMesh or mesh.mesh is BoxMesh, "%s : un modèle du kit, pas une forme faite en code" % piece.name)


func test_no_text_is_drawn_in_the_3d_square() -> void:
	assert_eq(world.find_children("*", "Label3D", true, false).size(), 0, "les mots restent sur leurs étiquettes, hors du monde 3D")
