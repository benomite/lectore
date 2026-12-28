extends GutTest
## P0-03 : les mots restent nets. Aucun texte ne passe dans le pipeline aquarelle (invariant n°3).

const SCENE: PackedScene = preload("res://scenes/world/watercolor_test.tscn")

var root: Control


func before_each() -> void:
	root = SCENE.instantiate() as Control
	add_child_autofree(root)
	await wait_process_frames(2)


## Le nœud et tous ses ancêtres sont-ils exempts de matériau, de shader et de viewport 3D ?
func _assert_clean_path(node: Node, what: String) -> void:
	var cursor: Node = node
	while cursor != null and cursor != root.get_parent():
		var item: CanvasItem = cursor as CanvasItem
		if item != null:
			assert_null(item.material, "%s : %s ne porte aucun matériau" % [what, cursor.name])
			assert_false(item.use_parent_material, "%s : %s n'hérite d'aucun matériau" % [what, cursor.name])
		assert_false(cursor is SubViewport, "%s n'est pas dans le SubViewport 3D" % what)
		assert_false(cursor is SubViewportContainer, "%s n'est pas dans le conteneur aquarelle" % what)
		cursor = cursor.get_parent()


func test_post_process_is_only_on_the_3d_world_container() -> void:
	var view: SubViewportContainer = root.get_node("WorldView") as SubViewportContainer
	assert_not_null(view.material, "le monde 3D passe par le shader aquarelle")
	assert_true(view.material is ShaderMaterial)
	assert_null(root.material, "la racine UI n'a pas de shader")


func test_screen_word_label_is_crisp() -> void:
	var label: WordLabel = root.get_node("TextLayer/ScreenWord") as WordLabel
	assert_eq(label.get_node("Text").text, "facteur")
	_assert_clean_path(label, "WordLabel")
	var layer: CanvasLayer = root.get_node("TextLayer") as CanvasLayer
	assert_gt(layer.layer, 0, "au-dessus du rendu 3D")


func test_world_text_shows_its_word_in_the_ui_layer() -> void:
	var sign: WorldText = root.find_child("Sign", true, false) as WorldText
	assert_eq(sign.text, "Boulangerie")
	var layer: Control = root.get_node("TextLayer/WorldTexts") as Control
	assert_eq(layer.get_child_count(), 1, "un WordLabel par WorldText, dans la couche UI")
	var label: WordLabel = layer.get_child(0) as WordLabel
	assert_eq(label.get_node("Text").text, "Boulangerie")
	_assert_clean_path(label, "WorldText")
	assert_true(label.visible, "l'enseigne est dans le champ de la caméra")


## #171 : chaque couche du filtre (grain, bords humides, flaques de pigment, palette) est un uniform réglable.
func test_stronger_layers_are_tunable_uniforms() -> void:
	var view: SubViewportContainer = root.get_node("WorldView") as SubViewportContainer
	var shader: Shader = (view.material as ShaderMaterial).shader
	var names: Array[String] = []
	for u: Dictionary in shader.get_shader_uniform_list():
		names.append(str(u["name"]))
	for wanted: String in ["grain_strength", "grain_pigment", "wet_bleed", "pool_edge", "pool_flat",
			"palette_mix", "palette_ochre", "palette_sage", "palette_terracotta", "palette_blue"]:
		assert_true(names.has(wanted), "uniform %s" % wanted)


func test_paper_grain_is_subtle_and_flat_areas_hold_no_grey_blotches() -> void:
	var view: SubViewportContainer = root.get_node("WorldView") as SubViewportContainer
	var code: String = ((view.material as ShaderMaterial).shader).code
	var default_pattern: RegEx = RegEx.new()
	default_pattern.compile("uniform float (\\w+)\\s*=\\s*([0-9.]+)")
	var defaults: Dictionary = {}
	for found: RegExMatch in default_pattern.search_all(code):
		defaults[found.get_string(1)] = found.get_string(2).to_float()
	for uniform_name: String in ["grain_strength", "pool_flat"]:
		assert_true(defaults.has(uniform_name), "%s a une valeur par défaut" % uniform_name)
		assert_gt(defaults.get(uniform_name, 0.0), 0.0, "%s reste une couche réglable" % uniform_name)
		assert_lte(defaults.get(uniform_name, 1.0), 0.06 if uniform_name == "grain_strength" else 0.04, "%s : discret" % uniform_name)


## #346 : le filtre est léger (formes lisibles, lavis discret) et la palette garde des tons francs du carnet.
func test_filter_is_light_and_palette_stays_saturated() -> void:
	var view: SubViewportContainer = root.get_node("WorldView") as SubViewportContainer
	var code: String = ((view.material as ShaderMaterial).shader).code
	var floats: RegEx = RegEx.new()
	floats.compile("uniform float (\\w+)\\s*=\\s*([0-9.]+)")
	var defaults: Dictionary = {}
	for found: RegExMatch in floats.search_all(code):
		defaults[found.get_string(1)] = found.get_string(2).to_float()
	assert_lte(defaults["wash"], 0.04, "le lavis ne délave pas la vue")
	assert_lte(defaults["wet_bleed"], 0.35, "les formes restent nettes")
	assert_lte(defaults["quantize_mix"], 0.2, "peu de paliers visibles")
	var colors: RegEx = RegEx.new()
	colors.compile("uniform vec4 palette_(\\w+) : source_color = vec4\\(([0-9.]+), ([0-9.]+), ([0-9.]+)")
	var found_colors: Array[RegExMatch] = colors.search_all(code)
	assert_eq(found_colors.size(), 4)
	var validated: Dictionary = {
		"ochre": Palette.OCHRE, "sage": Palette.LINDEN, "terracotta": Palette.TERRACOTTA, "blue": Palette.RIVER_BLUE,
	}
	for found: RegExMatch in found_colors:
		var tone: Color = Color(found.get_string(2).to_float(), found.get_string(3).to_float(), found.get_string(4).to_float())
		var reference: Color = validated[found.get_string(1)]
		var gap: float = Vector3(tone.r - reference.r, tone.g - reference.g, tone.b - reference.b).length()
		assert_lte(gap, 0.04, "palette_%s reste la couleur validée de docs/03" % found.get_string(1))


func test_veil_behind_exercises_lets_the_place_show() -> void:
	assert_lte(Palette.EXERCISE_VEIL_ALPHA, 0.4, "le lieu reste visible derrière les étiquettes")


func test_word_label_stays_outside_the_stronger_filter() -> void:
	# Le filtre plus fort ne doit toucher que le conteneur du monde : le mot reste un frère du conteneur, jamais son enfant.
	var label: WordLabel = root.get_node("TextLayer/ScreenWord") as WordLabel
	var view: SubViewportContainer = root.get_node("WorldView") as SubViewportContainer
	assert_false(view.is_ancestor_of(label))
	assert_null(label.material)


func test_world_has_no_label3d() -> void:
	# Un Label3D serait rendu par le pipeline 3D, donc flouté par le filtre : interdit pour du texte à lire.
	var world: Node = root.get_node("WorldView/World")
	assert_eq(world.find_children("*", "Label3D", true, false).size(), 0)


func test_word_label_colors_are_reserved_game_colors() -> void:
	var label: WordLabel = root.get_node("TextLayer/ScreenWord") as WordLabel
	var bg: StyleBoxFlat = label.get_theme_stylebox("panel") as StyleBoxFlat
	assert_eq(bg.bg_color, Color("#FFFFFF"), "étiquette blanche, jamais transparente")
	assert_eq(label.get_node("Text").get_theme_color("font_color"), Color("#2E2520"))
