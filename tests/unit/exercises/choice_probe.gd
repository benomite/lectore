extends RefCounted

const SUBPIXEL: float = 1.0


static func places_of(row: Control) -> Array[Rect2]:
	var places: Array[Rect2] = []
	for child: Node in row.get_children():
		places.append(resting_rect_of(child as Control))
	return places


static func resting_rect_of(control: Control) -> Rect2:
	var lifted: Rect2 = control.get_global_rect()
	var resting_size: Vector2 = lifted.size / control.scale
	return Rect2(lifted.get_center() - resting_size / 2.0, resting_size)


static func pointed_labels(labels: Array[WordLabel]) -> Array[String]:
	var pointed: Array[String] = []
	for label: WordLabel in labels:
		if border_of(label) > PaperLabel.EDGE_WIDTH:
			pointed.append(label.text)
	return pointed


static func border_of(label: WordLabel) -> int:
	return (label.get_theme_stylebox(&"panel") as StyleBoxFlat).border_width_left


static func click(control: Control) -> void:
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	control.gui_input.emit(press)


static func press_on_focused(viewport: Viewport, action: StringName) -> void:
	var press := InputEventAction.new()
	press.action = action
	press.pressed = true
	viewport.gui_get_focus_owner().gui_input.emit(press)


static func assert_the_pointed_choice_is_unmistakable(test: GutTest, exercise: Exercise, row: Control) -> void:
	var labels: Array[WordLabel] = labels_in(row)
	var viewport: Viewport = exercise.get_viewport()
	var focused: WordLabel = viewport.gui_get_focus_owner() as WordLabel
	test.assert_not_null(focused, "un choix est déjà visé au clavier ou à la manette")
	test.assert_eq(pointed_labels(labels), [focused.text] as Array[String], "un seul choix cadré : celui du clavier ou de la manette")
	var other: WordLabel = labels[1] if labels[0] == focused else labels[0]
	var resting_border: int = border_of(other)
	other.mouse_entered.emit()
	test.assert_eq(pointed_labels(labels), [other.text] as Array[String], "la souris vise un seul choix : le précédent est lâché")
	test.assert_gte(border_of(other), resting_border * 3, "un gros cadre")
	var style: StyleBoxFlat = other.get_theme_stylebox(&"panel") as StyleBoxFlat
	test.assert_eq(style.border_color, Palette.TERRACOTTA)
	test.assert_gt(style.shadow_size, 0, "une ombre : il se lève")
	test.assert_eq(exercise.get_tree().root.get_node(^"ReadAloud").call(&"pick_target"), other, "le bouton de lecture lit le choix visé")


static func assert_nothing_moves(test: GutTest, row: Control, steps: Array[Callable]) -> void:
	await test.wait_process_frames(2)
	var before: Array[Rect2] = places_of(row)
	for step: Callable in steps:
		await step.call()
		await test.wait_process_frames(2)
		var after: Array[Rect2] = places_of(row)
		test.assert_eq(after.size(), before.size())
		for index: int in before.size():
			test.assert_lt(after[index].position.distance_to(before[index].position), SUBPIXEL, "le choix %d n'a pas bougé : %s puis %s" % [index, before[index], after[index]])
			test.assert_eq(after[index].size, before[index].size, "le choix %d garde sa taille" % index)


static func assert_mouse_alone_finishes(test: GutTest, exercise: Exercise, answers: int, answer_label: Callable) -> void:
	await test.wait_process_frames(2)
	for index: int in answers:
		click(answer_label.call())
		await test.wait_process_frames(2)
	test.assert_true(exercise.is_finished())
	for result: ExerciseResult in exercise.results():
		test.assert_true(result.success)


static func assert_pad_alone_finishes(test: GutTest, exercise: Exercise, row: Control, answers: int, answer_label: Callable) -> void:
	await test.wait_process_frames(2)
	var viewport: Viewport = exercise.get_viewport()
	for index: int in answers:
		var target: WordLabel = answer_label.call()
		walk_to(viewport, target, row)
		test.assert_eq(viewport.gui_get_focus_owner(), target, "le stick atteint « %s »" % target.text)
		press_on_focused(viewport, &"interact")
		await test.wait_process_frames(2)
	test.assert_true(exercise.is_finished())
	for result: ExerciseResult in exercise.results():
		test.assert_true(result.success)


static func labels_in(row: Control) -> Array[WordLabel]:
	var labels: Array[WordLabel] = []
	for child: Node in row.get_children():
		labels.append(child as WordLabel)
	return labels


static func walk_to(viewport: Viewport, target: WordLabel, row: Control) -> void:
	var order: Array[WordLabel] = labels_in(row)
	for step: int in order.size():
		var focused: Control = viewport.gui_get_focus_owner()
		if focused == target:
			return
		var side: Side = SIDE_RIGHT if order.find(target) > order.find(focused) else SIDE_LEFT
		var next: Control = focused.find_valid_focus_neighbor(side)
		if next == null:
			return
		next.grab_focus()
