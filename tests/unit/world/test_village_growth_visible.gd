extends GutTest
## #228 : chaque étape de data/village_growth.json a un effet VISIBLE dans la scène de la tournée,
## et seulement quand elle est franchie : une lanterne allumée, un habitant posé dehors, un lieu ouvert.
## Une étape qui annonce un changement qui n'existe pas (un habitant déjà dans sa maison, un lieu sans
## `VillagePlace`) fait rougir ce test.

const ROUND: PackedScene = preload("res://scenes/main/round.tscn")
const GAME_STATE := preload("res://scripts/core/game_state.gd")
const PROGRESS := preload("res://scripts/core/progress.gd")

var save_dirs: Array[String] = []


func after_each() -> void:
	for dir: String in save_dirs:
		if DirAccess.dir_exists_absolute(dir):
			for f: String in DirAccess.get_files_at(dir):
				DirAccess.remove_absolute(dir.path_join(f))
			DirAccess.remove_absolute(dir)
	save_dirs.clear()


func _round_with(rounds: int) -> RoundScene:
	var state: Node = autofree(GAME_STATE.new())
	# Un dossier neuf par scène : sinon l'historique des scènes d'avant gonfle le compte des tournées.
	var save_dir: String = ProjectSettings.globalize_path("res://.godot/test_saves/visible_%d" % Time.get_ticks_usec())
	save_dirs.append(save_dir)
	state.save_dir = save_dir
	state.progress = autofree(PROGRESS.new())
	for i: int in rounds:
		var plan := SessionPlan.new()
		plan.date = "2026-12-%02d" % (i + 1)
		state.finish_round(plan, "2026-W52", [], 600.0, 0.0)
	var scene := ROUND.instantiate() as RoundScene
	scene.autostart = false
	scene.fade_seconds = 0.0
	scene.game_state = state
	add_child_autofree(scene)
	await wait_physics_frames(2)
	scene.refresh_villagers()  # `start()` les pose ; la scène n'est pas démarrée ici
	return scene


## Vrai si l'effet de l'étape se voit dans la scène : lanterne allumée, habitant posé, lieu ouvert.
func _visible_effect(scene: RoundScene, step: Dictionary) -> bool:
	var target: String = str(step["target"])
	match str(step["kind"]):
		"light":
			for node: Node in scene.find_children(target, "Building", true, false):
				if (node as Building).lit:
					return true
			return false
		"inhabitant":
			return scene.villager(target) != null
		"place":
			for node: Node in scene.find_children("*", "VillagePlace", true, false):
				var village_place := node as VillagePlace
				if village_place.place_id == target and village_place.is_open() and village_place.barrier() == null:
					return true
			return false
		"gift":
			return scene.villager(target) != null and scene.state().bike_due(target)
	return false


func _steps() -> Array[Dictionary]:
	var state: Node = autofree(GAME_STATE.new())
	return state.growth_steps()


func test_every_step_changes_the_round_scene_exactly_when_it_is_reached() -> void:
	for step: Dictionary in _steps():
		var rounds: int = int(step["rounds"])
		var before := await _round_with(rounds - 1)
		assert_false(_visible_effect(before, step), "%s : déjà visible avant sa tournée" % step["id"])
		var after := await _round_with(rounds)
		assert_true(_visible_effect(after, step), "%s : annoncée, mais rien ne change dans la scène" % step["id"])


func test_the_third_round_has_a_light_a_new_inhabitant_and_a_closed_place_that_opens() -> void:
	var kinds: Dictionary = {}
	var scene := await _round_with(3)
	for step: Dictionary in _steps():
		if int(step["rounds"]) <= 3 and _visible_effect(scene, step):
			kinds[str(step["kind"])] = true
	for kind: String in ["light", "inhabitant", "place"]:
		assert_true(kinds.has(kind), "rien de visible de sorte « %s » à la 3e tournée" % kind)
