extends GutTest
## Le peintre du kit Kenney (#222) : chaque modèle reçoit la famille de surface qui lui va, le matériau est
## l'aquarelle (shader `kit_watercolor`, peinture de Gemini, ombres bleu-violet, lumière en paliers), et
## l'aperçu montre des modèles bruts et peints.

const SHADER_PATH: String = "res://shaders/kit_watercolor.gdshader"
const PREVIEW: PackedScene = preload("res://scenes/world/kit_painter_preview.tscn")
const KIT_DIR: String = "res://assets/models/kenney_fantasy_town/"


func test_models_map_to_their_surface_family() -> void:
	var expected: Dictionary = {
		"wall": KitPainter.STONE_WALL,
		"wall-window-shutters": KitPainter.STONE_WALL,
		"wall-doorway-round": KitPainter.STONE_WALL,
		"pillar-stone": KitPainter.STONE_WALL,
		"fountain-round": KitPainter.STONE_WALL,
		"wall-wood": KitPainter.WOOD_WALL,
		"wall-wood-window-shutters": KitPainter.WOOD_WALL,
		"roof": KitPainter.ROOF,
		"roof-high-gable": KitPainter.ROOF,
		"road-corner": KitPainter.GROUND,
		"cart": KitPainter.WOOD_PROPS,
		"stall-red": KitPainter.WOOD_PROPS,
		"fence-gate": KitPainter.WOOD_PROPS,
		"stairs-wood": KitPainter.WOOD_PROPS,
		"tree": KitPainter.FOLIAGE,
		"hedge-large": KitPainter.FOLIAGE,
		"lantern": KitPainter.LAMP_POST,
		"stall-bench": KitPainter.BENCH,
		"blade": KitPainter.METAL,
		"banner-red": KitPainter.CLOTH,
		"banner-green": KitPainter.CLOTH,
		"mystery-thing": KitPainter.STONE_WALL,
	}
	for model: String in expected:
		assert_eq(KitPainter.family_for(model), expected[model], model)


func test_family_comes_from_a_path_too() -> void:
	assert_eq(KitPainter.family_for(KIT_DIR + "roof-point.glb"), KitPainter.ROOF)
	assert_eq(KitPainter.family_for(KIT_DIR + "wall-wood-door.glb"), KitPainter.WOOD_WALL)


func test_every_kit_model_has_a_known_family() -> void:
	var dir: DirAccess = DirAccess.open(KIT_DIR)
	var count: int = 0
	for file: String in dir.get_files():
		if file.ends_with(".glb"):
			count += 1
			assert_true(KitPainter.FAMILIES.has(KitPainter.family_for(file)), file)
	assert_gt(count, 100, "le kit est là")


func test_every_family_is_a_watercolor_with_a_painted_texture() -> void:
	for family: StringName in KitPainter.FAMILIES:
		var mat: ShaderMaterial = KitPainter.material(family)
		assert_eq(mat.shader.resource_path, SHADER_PATH, "%s : le shader aquarelle du kit" % family)
		var painting: Texture2D = mat.get_shader_parameter(&"painting") as Texture2D
		assert_not_null(painting, "%s : une peinture" % family)
		assert_true(painting.resource_path.begins_with("res://assets/art/faces/"), "%s : peinture de Gemini" % family)


func test_shader_is_stepped_blue_violet_and_world_projected() -> void:
	var code: String = (load(SHADER_PATH) as Shader).code
	assert_true(code.contains("MODEL_MATRIX") and code.contains("p.zy") and code.contains("p.xz"), "peinture projetée dans le monde")
	assert_true(code.contains("void light()") and code.contains("floor("), "lumière en paliers")
	assert_true(code.contains("shadow_color : source_color = vec4(0.74, 0.71, 0.86"), "ombre bleu-violet")
	assert_true(code.contains("ambient_light_disabled"), "pas de lumière d'ambiance PBR")


func test_painting_a_model_replaces_every_surface_material() -> void:
	var model: Node3D = (load(KIT_DIR + "roof.glb") as PackedScene).instantiate() as Node3D
	add_child_autofree(model)
	var painted: int = KitPainter.paint(model)
	assert_gt(painted, 0, "au moins une surface peinte")
	for node: Node in model.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = node as MeshInstance3D
		for i: int in mi.mesh.get_surface_count():
			var mat: ShaderMaterial = mi.get_surface_override_material(i) as ShaderMaterial
			assert_not_null(mat, "surface %d peinte" % i)
			assert_eq(mat.shader.resource_path, SHADER_PATH)
	KitPainter.unpaint(model)
	for node: Node in model.find_children("*", "MeshInstance3D", true, false):
		assert_null((node as MeshInstance3D).get_surface_override_material(0), "le modèle retrouve ses couleurs")


func test_the_fountain_water_gets_its_own_family() -> void:
	var model: Node3D = (load(KIT_DIR + "fountain-round.glb") as PackedScene).instantiate() as Node3D
	add_child_autofree(model)
	KitPainter.paint(model)
	var tints: Dictionary = {}
	for node: Node in model.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = node as MeshInstance3D
		for i: int in mi.mesh.get_surface_count():
			var tint: Color = (mi.get_surface_override_material(i) as ShaderMaterial).get_shader_parameter(&"tint")
			tints[tint] = true
	assert_gte(tints.size(), 2, "la pierre et l'eau n'ont pas la même teinte")


func test_the_preview_shows_painted_and_raw_models() -> void:
	var preview: Node3D = PREVIEW.instantiate() as Node3D
	add_child_autofree(preview)
	var painted: int = 0
	var raw: int = 0
	for child: Node in preview.get_children():
		if child.name.begins_with("Painted_"):
			painted += 1
		elif child.name.begins_with("Raw_"):
			raw += 1
	assert_eq(painted, 5, "cinq modèles peints")
	assert_eq(raw, 5, "les mêmes, bruts")


func test_kit_houses_are_lit_as_softly_as_the_hero_buildings() -> void:
	var hero_light: Dictionary = KitPainter.PAINTED_IN_UV["light"]
	var families: Array[StringName] = [KitPainter.STONE_WALL, KitPainter.WOOD_WALL, KitPainter.ROOF, KitPainter.WOOD_PROPS, KitPainter.METAL, KitPainter.CLOTH]
	for family: StringName in families:
		var mat: ShaderMaterial = KitPainter.material(family)
		for param: StringName in [&"step_softness", &"light_wrap", &"shadow_weight"]:
			assert_eq(float(mat.get_shader_parameter(param)), float(hero_light[param]), "%s : %s comme les héros" % [family, param])
		assert_gt(float(mat.get_shader_parameter(&"wash")), 0.0, "%s : un léger lavis" % family)


func test_the_flat_kit_palette_barely_shades_the_house_walls_and_roofs() -> void:
	for family: StringName in [KitPainter.STONE_WALL, KitPainter.WOOD_WALL, KitPainter.ROOF]:
		var mix: float = float(KitPainter.material(family).get_shader_parameter(&"palette_mix"))
		assert_lte(mix, 0.2, "%s : la palette plate ne durcit pas la peinture" % family)


func test_the_hero_buildings_keep_their_painting_unchanged() -> void:
	var mat: ShaderMaterial = KitPainter.painted_in_uv(load("res://assets/art/faces/wall_stone_v1.png") as Texture2D)
	assert_eq(float(mat.get_shader_parameter(&"step_softness")), 0.35)
	assert_eq(float(mat.get_shader_parameter(&"light_wrap")), 0.3)
	assert_eq(float(mat.get_shader_parameter(&"shadow_weight")), 0.6)
	assert_eq(float(mat.get_shader_parameter(&"palette_mix")), 0.0)
	assert_null(mat.get_shader_parameter(&"wash"), "aucun lavis sur les héros")


func test_no_text_goes_through_the_kit_watercolor() -> void:
	var code: String = (load(SHADER_PATH) as Shader).code
	assert_false(code.contains("Label") or code.contains("font"), "le shader ne touche à aucun texte")
	var script: String = (load("res://scenes/world/kit_painter.gd") as GDScript).source_code
	assert_false(script.contains("Label3D"), "KitPainter ne peint aucune étiquette")
