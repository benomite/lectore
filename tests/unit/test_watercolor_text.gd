extends GutTest
## P0-03 : les mots restent nets. Le filtre aquarelle ne touche aucune lettre (invariant n°3).

const SCENE: PackedScene = preload("res://scenes/world/watercolor_test.tscn")

const SHEETS_ON_A_TABLE: Array[PaperLabel.Shape] = [PaperLabel.Shape.TAG, PaperLabel.Shape.LETTER]
const SPOKEN_PAPERS: Array[PaperLabel.Shape] = [PaperLabel.Shape.SIGN, PaperLabel.Shape.BUBBLE, PaperLabel.Shape.NOTE]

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


func _sign() -> WorldText:
	return root.find_child("Sign", true, false) as WorldText


func test_a_sign_is_written_in_the_village_on_opaque_paper() -> void:
	var letters: Label3D = _sign().get_node("Letters") as Label3D
	assert_eq(letters.text, "Boulangerie")
	assert_eq(letters.modulate, Palette.TEXT)
	assert_null(letters.material_override, "aucun shader sur les lettres")
	var paper: ShaderMaterial = (_sign().get_node("Paper") as MeshInstance3D).material_override as ShaderMaterial
	assert_eq(paper.get_shader_parameter(&"paper_color"), Palette.SIGN_PAINT)
	assert_false(paper.shader.code.contains("ALPHA"), "le papier est opaque")


func test_the_paint_of_the_signs_keeps_the_words_easy_to_read() -> void:
	assert_gte(PaperLabel.contrast_ratio(Palette.TEXT, Palette.SIGN_PAINT), 12.0)


func test_the_words_stay_easy_to_read_in_the_evening_light() -> void:
	var evening: Color = MillDaylight.EVENING["words"]
	assert_gte(PaperLabel.contrast_ratio(Palette.TEXT * evening, Palette.SIGN_PAINT * evening), 12.0)


func test_the_filter_is_told_where_every_sheet_is_so_that_it_leaves_the_words_alone() -> void:
	var view: CrispWords = root.get_node("WorldView") as CrispWords
	var sheets: Array[PackedVector2Array] = view.sheets_on_screen()
	assert_eq(sheets.size(), 1)
	var camera: Camera3D = _sign().get_viewport().get_camera_3d()
	assert_true(Geometry2D.is_point_in_polygon(camera.unproject_position(_sign().global_position), sheets[0]))
	assert_eq((view.material as ShaderMaterial).get_shader_parameter(&"sheet_count"), 1)


func test_the_filter_knows_the_colours_of_the_paper_and_the_ink() -> void:
	var code: String = ((root.get_node("WorldView") as CrispWords).material as ShaderMaterial).shader.code
	for named: Array in [["sheet_paper", Palette.SIGN_PAINT], ["sheet_ink", Palette.TEXT]]:
		var found: RegExMatch = RegEx.create_from_string("uniform vec4 %s : source_color = vec4\\(([0-9.]+), ([0-9.]+), ([0-9.]+)" % named[0]).search(code)
		var told := Color(found.get_string(1).to_float(), found.get_string(2).to_float(), found.get_string(3).to_float())
		assert_true(told.is_equal_approx(named[1]) or Vector3(told.r - named[1].r, told.g - named[1].g, told.b - named[1].b).length() < 0.005, named[0])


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


## #360 : plus de mosaïque de cellules : joints de textures ignorés par les bords, palette douce, hash sans motif, larges nappes.
func test_filter_paints_broad_washes_not_a_cell_mosaic() -> void:
	var view: SubViewportContainer = root.get_node("WorldView") as SubViewportContainer
	var code: String = ((view.material as ShaderMaterial).shader).code
	var floats: RegEx = RegEx.new()
	floats.compile("uniform float (\\w+)\\s*=\\s*([0-9.]+)")
	var defaults: Dictionary = {}
	for found: RegExMatch in floats.search_all(code):
		defaults[found.get_string(1)] = found.get_string(2).to_float()
	assert_gte(defaults["edge_threshold"], 0.4, "les joints des textures ne tracent pas de bords")
	assert_gte(defaults["detail_soften"], 0.5, "le détail fin s'efface dans les aplats")
	assert_gt(defaults["wash_variation"], 0.0, "les aplats varient en larges nappes")
	assert_lt(defaults["wash_scale"], defaults["bleed_scale"], "les nappes sont plus larges que les bavures")
	assert_gte(defaults["quantize_levels"], 10.0, "pas de paliers visibles")
	assert_false(code.contains("nearest_palette"), "la palette attire en douceur : aucune frontière dure entre cellules")
	assert_false(code.contains("123.34"), "le hash n'a pas de motif régulier")
	assert_gt(defaults["grain_strength"], 0.0, "le grain du papier reste visible")


func test_veil_behind_exercises_lets_the_place_show() -> void:
	assert_lte(Palette.EXERCISE_VEIL_ALPHA, 0.4, "le lieu reste visible derrière les étiquettes")


func test_word_label_stays_outside_the_stronger_filter() -> void:
	# Le filtre plus fort ne doit toucher que le conteneur du monde : le mot reste un frère du conteneur, jamais son enfant.
	var label: WordLabel = root.get_node("TextLayer/ScreenWord") as WordLabel
	var view: SubViewportContainer = root.get_node("WorldView") as SubViewportContainer
	assert_false(view.is_ancestor_of(label))
	assert_null(label.material)


func test_word_label_colors_are_reserved_game_colors() -> void:
	var label: WordLabel = root.get_node("TextLayer/ScreenWord") as WordLabel
	var plank: PaintedPlank = label.get_theme_stylebox("panel") as PaintedPlank
	assert_eq(plank.paper, Color("#FFFBF0"), "papier chaud, jamais transparent")
	assert_eq(plank.paper.a, 1.0)
	assert_eq(label.get_node("Text").get_theme_color("font_color"), Color("#241C17"))


func test_paper_label_ink_is_at_least_as_contrasted_as_black_on_white_was() -> void:
	var before: float = PaperLabel.contrast_ratio(Color("#2E2520"), Color("#FFFFFF"))
	assert_gte(PaperLabel.contrast_ratio(Palette.TEXT, Palette.LABEL_BG), before)


func test_paper_labels_have_a_soft_edge_a_shadow_and_a_shape_per_use() -> void:
	var corners: Dictionary = {}
	for shape: PaperLabel.Shape in SHEETS_ON_A_TABLE:
		var box: StyleBoxFlat = PaperLabel.style(shape)
		assert_gt(box.border_width_left, 0, "bord lavé")
		assert_lt(box.border_color.a, 1.0, "le bord est un lavis, pas un trait")
		assert_gt(box.shadow_size, 0, "petite ombre")
		assert_eq(box.bg_color, Palette.LABEL_BG)
		corners[[box.corner_radius_top_left, box.corner_radius_top_right, box.corner_radius_bottom_left, box.corner_radius_bottom_right]] = shape
	assert_eq(corners.size(), SHEETS_ON_A_TABLE.size(), "une forme de papier par usage")


func test_the_words_on_screen_are_nailed_on_the_same_wood_as_the_signs_of_the_village() -> void:
	var plank: PaintedPlank = PaperLabel.sheet(PaperLabel.Shape.LABEL) as PaintedPlank
	var sign_size: Rect2 = Rect2(0.0, 0.0, 400.0, 110.0)
	assert_gt(plank.wood_around(sign_size), 0.0, "le bois dépasse du papier")
	assert_gt(plank.when_pointed().wood_around(sign_size), plank.wood_around(sign_size), "la planche visée s'épaissit")
	assert_eq(plank.when_pointed().get_minimum_size(), plank.get_minimum_size(), "sans pousser ses voisines")


func test_what_the_village_says_is_written_on_torn_opaque_paper() -> void:
	for shape: PaperLabel.Shape in SPOKEN_PAPERS:
		var paper: DeckledPaper = PaperLabel.sheet(shape, Color.RED) as DeckledPaper
		assert_not_null(paper)
		assert_eq(paper.paper, Palette.LABEL_BG, "papier opaque, quel que soit le lavis")
		assert_eq(paper.wash, Color.RED, "le lavis prend la couleur de celui qui parle")
		assert_gt(paper.content_margin_left, paper.content_margin_top)


func test_an_inhabitant_name_wears_the_bubble_paper() -> void:
	var card: InhabitantCard = (load("res://scenes/ui/inhabitant_card.tscn") as PackedScene).instantiate() as InhabitantCard
	add_child_autofree(card)
	assert_eq((card.get_node("Name") as WordLabel).shape, PaperLabel.Shape.BUBBLE)


func test_the_parcel_tag_and_the_typewriter_letter_wear_their_paper_after_ready() -> void:
	var fix_label: Node = (load("res://scenes/exercises/fix_label/fix_label.tscn") as PackedScene).instantiate()
	add_child_autofree(fix_label)
	var typewriter: Node = (load("res://scenes/exercises/syllable_typewriter/syllable_typewriter.tscn") as PackedScene).instantiate()
	add_child_autofree(typewriter)
	await wait_process_frames(2)
	_assert_paper(fix_label.get_node("%Parcel") as Control, PaperLabel.Shape.TAG)
	_assert_paper(typewriter.get_node("%Letter") as Control, PaperLabel.Shape.LETTER)


func test_word_labels_are_written_in_andika_with_the_same_sizes() -> void:
	var label: WordLabel = root.get_node("TextLayer/ScreenWord") as WordLabel
	var font: FontVariation = label.get_node("Text").get_theme_font(&"font") as FontVariation
	assert_eq(font.base_font.resource_path, "res://assets/fonts/Andika-Regular.ttf")
	label.set_font_size(48)
	assert_eq(label.font_size(), 48, "les tailles posées par les scènes restent")
	assert_eq(label.get_node("Text").get_theme_font(&"font"), font)


func _assert_paper(panel: Control, shape: PaperLabel.Shape) -> void:
	var box: StyleBoxFlat = panel.get_theme_stylebox(&"panel") as StyleBoxFlat
	var expected: StyleBoxFlat = PaperLabel.style(shape)
	assert_eq(box.bg_color, Palette.LABEL_BG, "papier chaud")
	assert_eq(box.corner_radius_top_left, expected.corner_radius_top_left)
	assert_eq(box.corner_radius_top_right, expected.corner_radius_top_right)
	assert_eq(box.corner_radius_bottom_left, expected.corner_radius_bottom_left)
	assert_eq(box.corner_radius_bottom_right, expected.corner_radius_bottom_right)
	assert_eq(box.shadow_size, expected.shadow_size)
