extends GutTest
## #64 : le parent atteint le réglage du son depuis le jeu (F10), sans bouton visible pour l'enfant.

const SCENE: PackedScene = preload("res://scenes/main/main.tscn")

var main: Main


func before_each() -> void:
	main = SCENE.instantiate() as Main
	main.autostart_round = false
	add_child_autofree(main)


func _press(keycode: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = keycode
	event.pressed = true
	main._unhandled_key_input(event)


func _sliders() -> Array:
	return main.parent_panel.find_children("*", "HSlider", true, false) if main.is_parent_open() else []


func test_f10_opens_the_volume_settings_and_closes_them() -> void:
	assert_false(main.is_parent_open(), "fermé au départ : l'enfant ne voit rien")
	_press(KEY_F10)
	assert_true(main.is_parent_open())
	assert_eq(_sliders().size(), 2, "musique et effets")
	_press(KEY_F10)
	assert_false(main.is_parent_open())


func test_escape_closes_the_settings_only_when_open() -> void:
	_press(KEY_ESCAPE)
	assert_false(main.is_parent_open(), "Échap ne fait rien tout seul")
	_press(KEY_F10)
	_press(KEY_ESCAPE)
	assert_false(main.is_parent_open())


func test_parent_space_opens_suivi_behind_the_lock_and_back() -> void:
	main.open_parent_space()
	var space: ParentSpace = main.parent_space
	space.lock_number = 47
	assert_true(space.answer_lock("47"))
	var buttons: Array = space.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == "Suivi")
	assert_eq(buttons.size(), 1, "un bouton Suivi sur l'écran des mots")
	(buttons[0] as Button).pressed.emit()
	assert_not_null(main.suivi_screen)
	assert_true(main.suivi_screen.visible)
	assert_false(space.visible)
	main.suivi_screen.back_requested.emit()
	assert_false(main.suivi_screen.visible)
	assert_true(space.visible, "Retour ramène à l'espace parent")


func test_parent_space_offers_the_volume_sliders_behind_the_lock() -> void:
	main.open_parent_space()
	var space: ParentSpace = main.parent_space
	space.lock_number = 47
	assert_true(space.answer_lock("47"))
	var buttons: Array = space.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == "Son")
	assert_eq(buttons.size(), 1, "un bouton Son sur l'écran des mots")
	(buttons[0] as Button).pressed.emit()
	assert_eq(space.page, ParentSpace.Page.SOUND)
	assert_eq(space.find_children("*", "HSlider", true, false).size(), 2, "musique et effets")
