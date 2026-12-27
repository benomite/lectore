extends GutTest
## #191 : les maisons dont une étape `light` est débloquée s'allument ; une lanterne ne s'éteint jamais.

const BUILDING: PackedScene = preload("res://scenes/world/building.tscn")
const ROUND: PackedScene = preload("res://scenes/main/round.tscn")
const GAME_STATE := preload("res://scripts/core/game_state.gd")
const PROGRESS := preload("res://scripts/core/progress.gd")

const STEPS: Array = [
	{"id": "lanterne_a", "kind": "light", "target": "HouseA"},
	{"id": "arrivee_x", "kind": "inhabitant", "target": "HouseA"},
	{"id": "lanterne_b", "kind": "light", "target": "HouseB"},
]

var save_dir: String = ""


func before_each() -> void:
	save_dir = ProjectSettings.globalize_path("res://.godot/test_saves/lights_%d" % Time.get_ticks_usec())


func after_each() -> void:
	if DirAccess.dir_exists_absolute(save_dir):
		for f: String in DirAccess.get_files_at(save_dir):
			DirAccess.remove_absolute(save_dir.path_join(f))
		DirAccess.remove_absolute(save_dir)


func _house(house_name: String) -> Building:
	var house := BUILDING.instantiate() as Building
	house.name = house_name
	add_child_autofree(house)
	return house


func test_a_building_gets_its_light_from_the_unlocked_ids_it_is_given() -> void:
	var house := _house("HouseA")
	house.show_growth([], STEPS)
	assert_false(house.lit, "rien de débloqué : pas de lumière")
	assert_null(house.get_node_or_null("Lantern"))
	house.show_growth(["lanterne_b"], STEPS)
	assert_false(house.lit, "l'étape d'une autre maison ne l'allume pas")
	house.show_growth(["arrivee_x"], STEPS)
	assert_false(house.lit, "une étape qui n'est pas `light` n'allume rien")
	house.show_growth(["lanterne_a"], STEPS)
	assert_true(house.lit)
	assert_not_null(house.get_node_or_null("Lantern"))


func test_a_light_never_goes_out_and_is_not_doubled() -> void:
	var house := _house("HouseA")
	house.show_growth(["lanterne_a"], STEPS)
	house.show_growth([], STEPS)
	assert_true(house.lit)
	house.show_growth(["lanterne_a"], STEPS)
	assert_eq(house.find_children("Lantern*", "", true, false).size(), 1)


func test_the_lantern_paints_no_text() -> void:
	var house := _house("HouseA")
	house.show_growth(["lanterne_a"], STEPS)
	assert_eq(house.find_children("*", "Label3D", true, false).size(), 0)
	assert_eq(house.find_children("*", "Label", true, false).size(), 0)


func _round_with(rounds: int) -> RoundScene:
	var state: Node = autofree(GAME_STATE.new())
	state.save_dir = save_dir
	state.progress = autofree(PROGRESS.new())
	for i: int in rounds:
		var plan := SessionPlan.new()
		plan.date = "2026-12-%02d" % (i + 1)
		state.finish_round(plan, "2026-W52", [], 600.0, 0.0)
	var scene := ROUND.instantiate() as RoundScene
	scene.autostart = false
	scene.game_state = state
	add_child_autofree(scene)
	await wait_physics_frames(2)
	return scene


func _lit_names(scene: RoundScene) -> Array[String]:
	var out: Array[String] = []
	for node: Node in scene.find_children("*", "Building", true, false):
		if (node as Building).lit:
			out.append(String(node.name))
	return out


func test_a_fresh_save_shows_no_extra_light() -> void:
	var scene := await _round_with(0)
	assert_eq(_lit_names(scene), [] as Array[String])


func test_the_round_scene_lights_the_houses_whose_steps_are_unlocked() -> void:
	var scene := await _round_with(1)
	assert_eq(_lit_names(scene), ["HouseA"] as Array[String], "la lanterne de la première tournée")
	var later := await _round_with(30)
	var lit: Array[String] = _lit_names(later)
	for expected: String in ["HouseA", "HouseB", "HouseC", "PostOffice"]:
		assert_true(lit.has(expected), expected)
