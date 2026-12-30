extends GutTest
## P1-03 : tout WordLabel et tout WorldText se lit avec le bouton de lecture ; sans cible, la
## dernière consigne est relue ; les mots restent nets ; les syllabes colorées s'activent.

const SCENE: PackedScene = preload("res://scenes/world/watercolor_test.tscn")
const WORD_LABEL: PackedScene = preload("res://scenes/ui/word_label.tscn")

var reader: Node
var spoken: Array[String] = []


func before_each() -> void:
	spoken.clear()
	reader = load("res://scripts/core/read_aloud.gd").new()
	reader.speaker = func(text: String) -> void: spoken.append(text)
	add_child_autofree(reader)


func _press_read_aloud() -> void:
	var event: InputEventAction = InputEventAction.new()
	event.action = &"read_aloud"
	event.pressed = true
	reader._unhandled_input(event)


func _scene() -> Control:
	var root: Control = SCENE.instantiate() as Control
	add_child_autofree(root)
	await wait_process_frames(3)
	return root


func test_read_aloud_on_a_world_text_reads_it() -> void:
	await _scene()
	_press_read_aloud()
	assert_eq(spoken, ["Boulangerie"] as Array[String], "l'enseigne visible, visée, est lue")


func test_read_aloud_on_a_focused_word_label_reads_it() -> void:
	var root: Control = await _scene()
	var word: WordLabel = root.get_node("TextLayer/ScreenWord") as WordLabel
	word.focus_mode = Control.FOCUS_ALL
	word.grab_focus()
	_press_read_aloud()
	assert_eq(spoken, ["facteur"] as Array[String], "le mot focalisé passe avant l'enseigne")


func test_every_word_label_in_the_scene_is_a_read_aloud_target() -> void:
	var root: Control = await _scene()
	var targets: Array[Node] = get_tree().get_nodes_in_group(WordLabel.TARGET_GROUP)
	var texts: Array[String] = []
	for node: Node in targets:
		if root.is_ancestor_of(node):
			texts.append(str(node.get(&"text")))
	texts.sort()
	assert_eq(texts, ["Boulangerie", "facteur"] as Array[String])


func _hang_a_second_sign(root: Control) -> WorldText:
	var first: WorldText = root.find_child("Sign", true, false) as WorldText
	var second := WorldText.new()
	second.text = "École"
	first.get_parent().add_child(second)
	second.position = first.position + Vector3.RIGHT * 6.0
	await wait_physics_frames(2)
	return second


func test_world_text_nearest_to_the_aim_is_read() -> void:
	var root: Control = await _scene()
	var far: WorldText = await _hang_a_second_sign(root)
	var view: Viewport = far.get_viewport()
	reader.aim_from_center = view.get_camera_3d().unproject_position(far.global_position) - view.get_visible_rect().size * 0.5
	_press_read_aloud()
	assert_eq(spoken, ["École"] as Array[String])


func test_without_target_read_aloud_repeats_the_last_instruction() -> void:
	reader.set_instruction("Trouve la maison du boulanger.")
	reader.set_instruction("Porte la lettre à la boulangerie.")
	_press_read_aloud()
	_press_read_aloud()
	assert_eq(spoken, ["Porte la lettre à la boulangerie.", "Porte la lettre à la boulangerie."] as Array[String])


func test_without_target_nor_instruction_nothing_is_read() -> void:
	_press_read_aloud()
	assert_eq(spoken.size(), 0)


func test_hidden_world_text_is_not_a_target() -> void:
	var root: Control = await _scene()
	(root.find_child("Sign", true, false) as WorldText).visible = false
	reader.set_instruction("Porte la lettre.")
	_press_read_aloud()
	assert_eq(spoken, ["Porte la lettre."] as Array[String])


func test_other_actions_do_not_read() -> void:
	reader.set_instruction("Porte la lettre.")
	var event: InputEventAction = InputEventAction.new()
	event.action = &"interact"
	event.pressed = true
	reader._unhandled_input(event)
	assert_eq(spoken.size(), 0)


func test_colored_syllables_can_be_switched_on() -> void:
	var word: WordLabel = WORD_LABEL.instantiate() as WordLabel
	word.text = "chapeau"
	add_child_autofree(word)
	var row: HBoxContainer = word.get_node("Syllables") as HBoxContainer
	assert_false(row.visible, "désactivées par défaut")
	assert_true((word.get_node("Text") as Label).visible)
	word.colored_syllables = true
	assert_true(row.visible)
	assert_false((word.get_node("Text") as Label).visible)
	var pieces: Array[String] = []
	var colors: Array[Color] = []
	for child: Node in row.get_children():
		if child.is_queued_for_deletion():
			continue
		pieces.append((child as Label).text)
		colors.append((child as Label).get_theme_color("font_color"))
	assert_eq(pieces, ["cha", "peau"] as Array[String])
	assert_eq(colors, [Color("#2E6B3A"), Color("#A4492F")] as Array[Color], "alternance vert / rouille")
	word.colored_syllables = false
	assert_false(row.visible)
	assert_true((word.get_node("Text") as Label).visible)


func test_colored_syllables_use_the_word_data_split() -> void:
	var word: WordLabel = WORD_LABEL.instantiate() as WordLabel
	word.text = "oiseau"
	word.syllables = PackedStringArray(["oi", "seau"])
	word.colored_syllables = true
	add_child_autofree(word)
	assert_eq(word.syllables_by_word(), [PackedStringArray(["oi", "seau"])] as Array[PackedStringArray])


func test_colored_syllables_keep_the_word_crisp() -> void:
	var root: Control = await _scene()
	var word: WordLabel = root.get_node("TextLayer/ScreenWord") as WordLabel
	assert_true(word.colored_syllables, "la scène de test montre l'aide")
	var row: HBoxContainer = word.get_node("Syllables") as HBoxContainer
	assert_gt(row.get_child_count(), 1)
	for child: Node in row.get_children():
		var cursor: Node = child
		while cursor != null and cursor != root.get_parent():
			var item: CanvasItem = cursor as CanvasItem
			if item != null:
				assert_null(item.material, "%s ne porte aucun matériau" % cursor.name)
			assert_false(cursor is SubViewport, "aucune syllabe dans le monde 3D")
			assert_false(cursor is SubViewportContainer, "aucune syllabe sous le filtre aquarelle")
			cursor = cursor.get_parent()
