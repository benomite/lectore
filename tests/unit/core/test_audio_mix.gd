extends GutTest

const RIVERSIDE: Vector3 = Vector3(28.4, 0.0, 0.0)
## #64 : le mixage du village (volumes du parent, baisse pendant la lecture, rivière).


func test_volume_setting_is_a_number_between_zero_and_one() -> void:
	assert_eq(AudioMix.sanitize(0.4, 0.9), 0.4)
	assert_eq(AudioMix.sanitize(3, 0.9), 1.0, "trop fort : plafonné")
	assert_eq(AudioMix.sanitize(-1.0, 0.9), 0.0, "trop bas : plancher")
	assert_eq(AudioMix.sanitize(null, 0.9), 0.9, "absent : le défaut")
	assert_eq(AudioMix.sanitize("fort", 0.9), 0.9, "pas un nombre : le défaut")
	assert_eq(AudioMix.sanitize(NAN, 0.9), 0.9, "NaN : le défaut")


func test_zero_volume_is_silent_and_full_volume_is_zero_db() -> void:
	assert_eq(AudioMix.bus_db(0.0), AudioMix.MUTE_DB)
	assert_almost_eq(AudioMix.bus_db(1.0), 0.0, 0.001)
	assert_lt(AudioMix.bus_db(0.3), AudioMix.bus_db(0.6), "plus le curseur monte, plus c'est fort")
	assert_lt(AudioMix.bus_db(0.6, AudioMix.DUCK_LEVEL), AudioMix.bus_db(0.6), "baissé, c'est moins fort")


func test_reading_ducks_the_music_gently_then_brings_it_back() -> void:
	var level: float = 1.0
	level = AudioMix.duck_step(level, true, 0.1)
	assert_lt(level, 1.0, "la musique commence à baisser")
	assert_gt(level, AudioMix.DUCK_LEVEL, "mais pas d'un coup")
	for i: int in 20:
		level = AudioMix.duck_step(level, true, 0.1)
	assert_almost_eq(level, AudioMix.DUCK_LEVEL, 0.001, "elle reste basse tant qu'on lit")
	assert_gt(level, 0.0, "jamais coupée net")
	for i: int in 20:
		level = AudioMix.duck_step(level, false, 0.1)
	assert_almost_eq(level, 1.0, 0.001, "la lecture finie, la musique revient")


func test_river_is_heard_near_the_water_only() -> void:
	assert_almost_eq(AudioMix.river_gain(RIVERSIDE), 1.0, 0.001, "au bord de l'eau")
	var halfway: float = AudioMix.river_gain(RIVERSIDE + Vector3.RIGHT * AudioMix.RIVER_REACH / 2.0)
	assert_gt(halfway, 0.0)
	assert_lt(halfway, 1.0, "elle s'éloigne doucement")
	assert_eq(AudioMix.river_gain(Vector3(0, 0, 3)), 0.0, "au milieu du village, on ne l'entend plus")
