extends GutTest
## #303 : un appui long sur Échap ouvre la pause ; un appui court ne fait rien.


func test_a_short_press_never_fires() -> void:
	var press := LongPress.new()
	assert_false(press.step(true, LongPress.HOLD_SECONDS / 2.0))
	assert_false(press.step(false, 0.1))
	assert_false(press.step(true, LongPress.HOLD_SECONDS / 2.0), "relâcher remet le compte à zéro")


func test_holding_fires_once_then_again_after_a_release() -> void:
	var press := LongPress.new()
	assert_false(press.step(true, LongPress.HOLD_SECONDS - 0.1))
	assert_true(press.step(true, 0.2))
	assert_false(press.step(true, LongPress.HOLD_SECONDS), "une seule fois par appui")
	press.step(false, 0.1)
	assert_true(press.step(true, LongPress.HOLD_SECONDS))
