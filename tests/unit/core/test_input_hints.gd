extends GutTest
## P1-05 : le jeu reconnaît une manette Xbox, Switch Pro ou DualSense, et le clavier sert de secours.

var hints: Node
var changes: Array[StringName] = []


func before_each() -> void:
	changes.clear()
	hints = load("res://scripts/core/input_hints.gd").new()
	add_child_autofree(hints)
	hints._switch_to(hints.KEYBOARD, -1)
	hints.device_changed.connect(func(p: StringName) -> void: changes.append(p))


func _button(device: int, index: JoyButton) -> InputEventJoypadButton:
	var event: InputEventJoypadButton = InputEventJoypadButton.new()
	event.device = device
	event.button_index = index
	event.pressed = true
	return event


func _key(code: Key) -> InputEventKey:
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	return event


func test_xbox_switch_pro_and_dualsense_are_recognized_by_name() -> void:
	var cases: Dictionary = {
		"Xbox Series Controller": &"xbox",
		"Xbox One Controller": &"xbox",
		"XInput Controller": &"xbox",
		"Nintendo Switch Pro Controller": &"switch_pro",
		"Pro Controller": &"switch_pro",
		"PS5 Controller": &"dualsense",
		"DualSense Wireless Controller": &"dualsense",
		"Sony Interactive Entertainment Wireless Controller": &"dualsense",
		"8BitDo Generic Pad": &"generic",
	}
	for joy_name: String in cases:
		assert_eq(hints.profile_for(joy_name), cases[joy_name], joy_name)


func test_the_usb_vendor_recognizes_a_pad_with_a_vague_name() -> void:
	assert_eq(hints.profile_for("Wireless Controller", 0x054C), &"dualsense")
	assert_eq(hints.profile_for("Controller", 0x057E), &"switch_pro")
	assert_eq(hints.profile_for("Controller", 0x045E), &"xbox")


func test_each_pad_names_its_own_buttons() -> void:
	assert_eq(hints.glyph_for(&"xbox", &"interact"), "A")
	assert_eq(hints.glyph_for(&"xbox", &"read_aloud"), "Y")
	assert_eq(hints.glyph_for(&"switch_pro", &"interact"), "B", "Switch : le bouton du bas s'appelle B")
	assert_eq(hints.glyph_for(&"switch_pro", &"read_aloud"), "X", "Switch : le bouton du haut s'appelle X")
	assert_eq(hints.glyph_for(&"dualsense", &"interact"), "Croix")
	assert_eq(hints.glyph_for(&"dualsense", &"read_aloud"), "Triangle")
	assert_eq(hints.glyph_for(&"generic", &"interact"), "A", "manette inconnue : noms Xbox")
	assert_eq(hints.glyph_for(&"keyboard", &"interact"), "Espace")
	assert_eq(hints.glyph_for(&"keyboard", &"read_aloud"), "R")
	for profile: StringName in [&"xbox", &"switch_pro", &"dualsense", &"keyboard"]:
		assert_ne(hints.glyph_for(profile, &"move_forward"), "", "%s : marcher a un nom" % profile)


func test_keyboard_is_the_fallback_with_no_pad() -> void:
	assert_eq(hints.profile, &"keyboard")
	assert_eq(hints.device, -1)
	assert_false(hints.is_gamepad())
	assert_eq(hints.glyph(&"read_aloud"), "R")


func test_a_pad_button_takes_over_and_a_key_gives_back_to_the_keyboard() -> void:
	hints._input(_button(0, JOY_BUTTON_A))
	assert_true(hints.is_gamepad(), "une manette qui sert devient l'appareil actif")
	assert_eq(hints.device, 0)
	hints._input(_key(KEY_SPACE))
	assert_eq(hints.profile, &"keyboard", "le clavier reprend la main dès qu'on s'en sert")
	assert_eq(changes.size(), 2)


func test_a_drifting_stick_does_not_steal_the_keyboard() -> void:
	var drift: InputEventJoypadMotion = InputEventJoypadMotion.new()
	drift.device = 0
	drift.axis = JOY_AXIS_LEFT_X
	drift.axis_value = 0.15
	hints._input(drift)
	assert_eq(hints.profile, &"keyboard")
	drift.axis_value = -0.9
	hints._input(drift)
	assert_true(hints.is_gamepad(), "un vrai coup de stick, si")


func test_unplugging_the_last_pad_falls_back_to_the_keyboard() -> void:
	hints._on_joy_connection_changed(3, true)
	assert_eq(hints.device, 3, "une manette branchée devient l'appareil actif")
	hints._on_joy_connection_changed(3, false)
	assert_eq(hints.profile, &"keyboard")
	assert_eq(hints.device, -1)
