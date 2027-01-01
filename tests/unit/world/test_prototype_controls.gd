extends GutTest
## P1-05 : le stick, le bouton d'action et le bouton de lecture suffisent pour tout le prototype
## (invariant n°8), à la manette comme au clavier.

## Les seules actions que le prototype a le droit de lire.
const PROTOTYPE_ACTIONS: Array[StringName] = [&"move_left", &"move_right", &"move_forward", &"move_back", &"interact", &"read_aloud"]
## `cancel` (effacer) n'est lu que par la machine à écrire de la grande livraison (#70) : elle l'introduit
## en jeu, avec le bouton « Effacer » à l'écran. Aucun autre fichier ne doit le lire.
const CANCEL_READERS: Array[String] = [
	"res://scenes/brook/brook_scene.gd",
	"res://scenes/exercises/typewriter/typewriter.gd",
]
## `bell` (la sonnette) est introduit en jeu par Léon avec le vélo (#306) : seuls le facteur (il sonne), la
## tournée et les textes de voix (ils nomment le bouton dans la phrase du cadeau) et le son « bell » le citent.
const BELL_READERS: Array[String] = [
	"res://scenes/player/postman.gd",
	"res://scenes/main/round.gd",
	"res://scripts/core/round_texts.gd",
	"res://scripts/core/sound_synth.gd",
]
## `pause` (Start / +) et `cancel` ferment la carte de pause (#303) : seuls la scène principale et la carte les lisent.
const PAUSE_READERS: Array[String] = [
	"res://scenes/main/main.gd",
	"res://scenes/ui/pause_card.gd",
]
const TOOL_CHANGERS: Array[String] = ["res://scenes/brook/brook_scene.gd"]
const MILL: String = "res://scenes/mill/"
const CODE_DIRS: Array[String] = ["res://scenes", "res://scripts"]


func after_each() -> void:
	for action: StringName in InputMap.get_actions():
		Input.action_release(action)


func _joy_motion(axis: JoyAxis, value: float) -> InputEventJoypadMotion:
	var event: InputEventJoypadMotion = InputEventJoypadMotion.new()
	event.device = 0
	event.axis = axis
	event.axis_value = value
	return event


func _joy_button(index: JoyButton) -> InputEventJoypadButton:
	var event: InputEventJoypadButton = InputEventJoypadButton.new()
	event.device = 0
	event.button_index = index
	event.pressed = true
	return event


func _scripts(dir: String) -> Array[String]:
	var found: Array[String] = []
	for file: String in DirAccess.get_files_at(dir):
		if file.ends_with(".gd"):
			found.append(dir.path_join(file))
	for sub: String in DirAccess.get_directories_at(dir):
		found.append_array(_scripts(dir.path_join(sub)))
	return found


func test_the_village_reads_no_other_button_while_the_mill_has_its_own() -> void:
	var extra: Array[String] = []
	for action: StringName in InputMap.get_actions():
		if action in PROTOTYPE_ACTIONS or String(action).begins_with("ui_"):
			continue
		for dir: String in CODE_DIRS:
			for path: String in _scripts(dir):
				if path.begins_with(MILL):
					continue
				if path.ends_with("input_hints.gd"):
					continue  # il nomme tous les boutons, sans en lire aucun
				var code: String = FileAccess.get_file_as_string(path)
				if action == &"cancel" and (path in CANCEL_READERS or path in PAUSE_READERS):
					continue
				if action == &"change_tool" and path in TOOL_CHANGERS:
					continue
				if action == &"pause" and path in PAUSE_READERS:
					continue
				if action == &"bell" and path in BELL_READERS:
					continue
				if code.contains("\"%s\"" % action):
					extra.append("%s lit « %s »" % [path, action])
	assert_eq(extra, [] as Array[String], "Le prototype ne se joue qu'avec le stick, interact et read_aloud (invariant n°8). Un nouveau bouton doit être introduit en jeu par un habitant ; sinon, retirez son usage.")


func test_each_prototype_action_has_a_pad_and_a_keyboard_binding() -> void:
	for action: StringName in PROTOTYPE_ACTIONS:
		var pad: bool = false
		var key: bool = false
		for event: InputEvent in InputMap.action_get_events(action):
			pad = pad or event is InputEventJoypadButton or event is InputEventJoypadMotion
			key = key or event is InputEventKey
		assert_true(pad, "%s se fait à la manette" % action)
		assert_true(key, "%s se fait au clavier" % action)


func test_the_left_stick_walks() -> void:
	Input.parse_input_event(_joy_motion(JOY_AXIS_LEFT_Y, -1.0))
	Input.flush_buffered_events()
	assert_lt(Postman.input_vector().y, -0.9, "stick gauche vers le haut : marcher vers le fond")
	Input.parse_input_event(_joy_motion(JOY_AXIS_LEFT_Y, 0.0))
	Input.parse_input_event(_joy_motion(JOY_AXIS_LEFT_X, 1.0))
	Input.flush_buffered_events()
	assert_gt(Postman.input_vector().x, 0.9, "stick gauche à droite : marcher à droite")
	Input.parse_input_event(_joy_motion(JOY_AXIS_LEFT_X, 0.0))
	Input.flush_buffered_events()
	assert_eq(Postman.input_vector(), Vector2.ZERO, "stick lâché : le facteur s'arrête")


func test_the_bottom_button_is_the_action_and_the_top_button_reads_aloud() -> void:
	assert_true(InputMap.event_is_action(_joy_button(JOY_BUTTON_A), &"interact"), "bouton du bas : A / B (Switch) / Croix")
	assert_true(InputMap.event_is_action(_joy_button(JOY_BUTTON_Y), &"read_aloud"), "bouton du haut : Y / X (Switch) / Triangle")


func test_the_pad_read_aloud_button_reads_the_last_instruction() -> void:
	var spoken: Array[String] = []
	var reader: Node = load("res://scripts/core/read_aloud.gd").new()
	reader.speaker = func(text: String) -> void: spoken.append(text)
	add_child_autofree(reader)
	reader.set_instruction("Va à la poste.")
	reader._unhandled_input(_joy_button(JOY_BUTTON_Y))
	assert_eq(spoken, ["Va à la poste."] as Array[String])
