extends GutTest
## #190 : le village grandit au fil des tournées (data/village_growth.json).

const GAME_STATE := preload("res://scripts/core/game_state.gd")
const PROGRESS := preload("res://scripts/core/progress.gd")

var state: Node
var save_dir: String = ""
var announced: Array = []


func before_each() -> void:
	save_dir = ProjectSettings.globalize_path("res://.godot/test_saves/growth_%d" % Time.get_ticks_usec())
	state = _new_state()
	announced = []


func _new_state() -> Node:
	var s: Node = autofree(GAME_STATE.new())
	s.save_dir = save_dir
	s.progress = autofree(PROGRESS.new())
	return s


func after_each() -> void:
	if DirAccess.dir_exists_absolute(save_dir):
		for f: String in DirAccess.get_files_at(save_dir):
			DirAccess.remove_absolute(save_dir.path_join(f))
	DirAccess.remove_absolute(save_dir)


func _play_rounds(count: int, target: Node = null) -> void:
	var s: Node = target if target != null else state
	for i: int in count:
		var plan := SessionPlan.new()
		plan.date = "2026-12-%02d" % (i + 1)
		s.finish_round(plan, "2026-W52", [], 600.0, 0.0)


func _ids(steps: Array) -> Array:
	return steps.map(func(step: Dictionary) -> String: return str(step["id"]))


func test_nothing_is_unlocked_before_the_first_round() -> void:
	assert_eq(state.unlocked_growth(), [] as Array[String])
	assert_eq(state.new_growth_since(0), [] as Array[Dictionary])


func test_each_kind_is_unlocked_by_the_third_round() -> void:
	_play_rounds(3)
	var kinds: Dictionary = {}
	for step: Dictionary in state.growth_steps():
		if state.unlocked_growth().has(step["id"]):
			kinds[step["kind"]] = true
	for kind: String in ["light", "inhabitant", "place"]:
		assert_true(kinds.has(kind), "rien de « %s » à la 3e tournée" % kind)


func test_the_village_keeps_growing_over_the_following_weeks() -> void:
	var by_third: int = 0
	var last_round: int = 0
	for step: Dictionary in state.growth_steps():
		last_round = maxi(last_round, int(step["rounds"]))
		if int(step["rounds"]) <= 3:
			by_third += 1
	assert_gt(last_round, 3 * 3, "le village grandit encore après la première semaine")
	_play_rounds(3)
	assert_eq(state.unlocked_growth().size(), by_third)
	_play_rounds(9)
	assert_gt(state.unlocked_growth().size(), by_third)


func test_new_growth_since_gives_exactly_the_steps_the_last_round_crossed() -> void:
	for count: int in range(1, 30):
		var expected: Array = []
		for step: Dictionary in state.growth_steps():
			if int(step["rounds"]) == count:
				expected.append(step["id"])
		_play_rounds(1)
		assert_eq(_ids(state.new_growth_since(count - 1)), expected, "tournée %d" % count)
	assert_eq(state.new_growth_since(29), [] as Array[Dictionary])


func test_new_growth_since_covers_several_rounds_at_once() -> void:
	_play_rounds(5)
	var expected: Array = []
	for step: Dictionary in state.growth_steps():
		if int(step["rounds"]) > 1 and int(step["rounds"]) <= 5:
			expected.append(step["id"])
	assert_eq(_ids(state.new_growth_since(1)), expected)


func test_finishing_a_round_that_unlocks_something_emits_village_grown() -> void:
	state.village_grown.connect(func(steps: Array) -> void: announced.append_array(_ids(steps)))
	_play_rounds(1)
	assert_eq(announced, ["lanterne_farine"])
	_play_rounds(1)
	assert_eq(announced, ["lanterne_farine", "arrivee_leon"])


func test_unlocking_only_adds_across_new_week_and_reload() -> void:
	_play_rounds(7)
	var before: Array[String] = state.unlocked_growth()
	assert_gt(before.size(), 3)
	state.start_new_week()
	assert_eq(state.unlocked_growth(), before)
	state.week_offset = 99
	assert_eq(state.unlocked_growth(), before)
	var relaunched: Node = _new_state()
	relaunched.load_all()
	assert_eq(relaunched.unlocked_growth(), before)
	_play_rounds(1, relaunched)
	for id: String in before:
		assert_true(relaunched.unlocked_growth().has(id))


func test_open_places_are_the_targets_of_the_unlocked_place_steps() -> void:
	assert_eq(state.open_places(), [] as Array[String], "une sauvegarde neuve : tout est fermé")
	_play_rounds(30)
	var expected: Array[String] = []
	for step: Dictionary in state.growth_steps():
		if step["kind"] == "place":
			expected.append(str(step["target"]))
	assert_eq(state.open_places(), expected)
	assert_true(state.open_places().has("Pond"))


func test_data_is_well_formed() -> void:
	var seen: Dictionary = {}
	var steps: Array[Dictionary] = state.growth_steps()
	assert_gt(steps.size(), 5)
	for step: Dictionary in steps:
		assert_false(seen.has(step["id"]), "id en double : %s" % step["id"])
		seen[step["id"]] = true
		assert_true(["light", "inhabitant", "place", "gift"].has(step["kind"]))
		assert_ne(str(step["target"]), "")
		assert_ne(str(step["text"]), "")
		assert_gte(int(step["rounds"]), 1)


func test_every_announcement_is_a_round_text_so_it_can_be_read_aloud() -> void:
	var fixture: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/round_texts.json"))
	var clips: Array = Array(RoundTexts.round_texts(fixture["week"]))
	var normalized: Array = clips.map(func(c: String) -> String: return Speech.normalize(c))
	for step: Dictionary in state.growth_steps():
		assert_ne(str(step.get("go", "")), "", "%s : la consigne du temps libre manque" % step["id"])
		for clip: String in Speech.split_clips(str(step["text"]) + " " + str(step.get("go", ""))):
			assert_true(normalized.has(Speech.normalize(clip)), "pas de voix pour « %s »" % clip)
