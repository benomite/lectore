extends GutTest
## #227 : l'outil qui mesure la fluidité de la tournée sur le Mac du chef calcule juste la moyenne et le
## 1er centile (la seconde la plus lente sur cent).

const TOOL: GDScript = preload("res://tools/fps_summary.gd")


func test_a_steady_round_has_the_same_average_and_first_percentile() -> void:
	var times: Array[float] = []
	for i: int in 200:
		times.append(1.0 / 60.0)
	var result: Dictionary = TOOL.summarize(times)
	assert_almost_eq(float(result["average_fps"]), 60.0, 0.01)
	assert_almost_eq(float(result["first_percentile_fps"]), 60.0, 0.01)
	assert_eq(int(result["frames"]), 200)


func test_the_first_percentile_catches_the_slowest_one_in_a_hundred() -> void:
	var times: Array[float] = []
	for i: int in 98:
		times.append(1.0 / 60.0)
	times.append(1.0 / 20.0)
	times.append(1.0 / 10.0)
	var result: Dictionary = TOOL.summarize(times)
	# 100 images dont les 2 plus lentes (1/20 s et 1/10 s) : le 99e centile du temps d'image est 1/20 s.
	assert_almost_eq(float(result["first_percentile_fps"]), 20.0, 0.01, "le 1er centile est celui du 99e temps d'image")
	assert_gt(float(result["average_fps"]), float(result["first_percentile_fps"]), "la moyenne cache les à-coups")


func test_nothing_measured_gives_zero_not_a_crash() -> void:
	var result: Dictionary = TOOL.summarize([] as Array[float])
	assert_eq(float(result["average_fps"]), 0.0)
	assert_eq(float(result["first_percentile_fps"]), 0.0)
