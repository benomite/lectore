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


func test_world_has_no_label3d() -> void:
	# Un Label3D serait rendu par le pipeline 3D, donc flouté par le filtre : interdit pour du texte à lire.
	var world: Node = root.get_node("WorldView/World")
	assert_eq(world.find_children("*", "Label3D", true, false).size(), 0)


func test_word_label_colors_are_reserved_game_colors() -> void:
	var label: WordLabel = root.get_node("TextLayer/ScreenWord") as WordLabel
	var bg: StyleBoxFlat = label.get_theme_stylebox("panel") as StyleBoxFlat
	assert_eq(bg.bg_color, Color("#FFFFFF"), "étiquette blanche, jamais transparente")
	assert_eq(label.get_node("Text").get_theme_color("font_color"), Color("#2E2520"))
