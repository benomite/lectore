extends GutTest
## #193 : un lieu du village commence fermé (clôture, barrière, panneau « Fermé… pour l'instant ! »)
## et s'ouvre quand son étape de croissance (`place`, data/village_growth.json) est débloquée :
## la barrière disparaît, le panneau porte le nom du lieu, la carte le liste. Il ne barre jamais
## un trajet de livraison.

const SCENE: PackedScene = preload("res://scenes/main/round.tscn")
const VILLAGE: PackedScene = preload("res://scenes/world/test_village.tscn")
const DIRECTOR := preload("res://scripts/core/session_director.gd")
const WORD_BANK := preload("res://scripts/core/word_bank.gd")
const PROGRESS := preload("res://scripts/core/progress.gd")
const GAME_STATE := preload("res://scripts/core/game_state.gd")
const WEEK_PATH: String = "res://tests/fixtures/week_ce2.json"
const PLACE: String = "Pond"
const STEP: String = "ouverture_etang"
const HOUSES: Array[String] = ["HouseA", "HouseB", "HouseC", "HouseD", "HouseE", "HouseF"]

var round_scene: RoundScene
var director: Node
var state: Node
var save_dir: String = ""
var lines: Dictionary = {}


func before_each() -> void:
	save_dir = ProjectSettings.globalize_path("res://.godot/test_saves/place_%d" % Time.get_ticks_usec())
	var bank: Node = autofree(WORD_BANK.new())
	bank.load_file(WEEK_PATH)
	var progress: Node = autofree(PROGRESS.new())
	state = autofree(GAME_STATE.new())
	state.save_dir = save_dir
	state.progress = progress
	director = autofree(DIRECTOR.new())
	director.word_bank = bank
	director.progress = progress
	director.game_state = state
	lines = JSON.parse_string(FileAccess.get_file_as_string("res://data/round.json"))["lines"]


func after_each() -> void:
	if not DirAccess.dir_exists_absolute(save_dir):
		return
	for f: String in DirAccess.get_files_at(save_dir):
		DirAccess.remove_absolute(save_dir.path_join(f))
	DirAccess.remove_absolute(save_dir)


func _play_rounds(count: int) -> void:
	for i: int in count:
		var plan := SessionPlan.new()
		plan.date = "2026-12-%02d" % (i + 1)
		state.finish_round(plan, "2026-W52", [], 600.0, 0.0)


func _rounds_for_step() -> int:
	for step: Dictionary in state.growth_steps():
		if str(step["id"]) == STEP:
			return int(step["rounds"])
	return -1


func _start_round() -> VillagePlace:
	round_scene = SCENE.instantiate() as RoundScene
	round_scene.autostart = false
	round_scene.director = director
	round_scene.speaker = func(_text: String) -> void: pass
	round_scene.wait_for_speech = false
	add_child_autofree(round_scene)
	await wait_physics_frames(2)
	return round_scene.get_node("Village/WorldView/World/PostOfficeSquare/" + PLACE) as VillagePlace


func _map_names() -> Array:
	return round_scene.village_map().places.map(func(p: Dictionary) -> String: return str(p["name"]))


func _open_map() -> VillageMap:
	round_scene.phase = RoundScene.Phase.FREE
	assert_true(round_scene.toggle_map())
	return round_scene.village_map()


func test_the_step_exists_in_the_growth_schedule() -> void:
	assert_gt(_rounds_for_step(), 0, "une étape `place` pour le lieu fermé")
	for step: Dictionary in state.growth_steps():
		if str(step["id"]) == STEP:
			assert_eq(step["kind"], "place")
			assert_eq(step["target"], PLACE)


func test_a_fresh_save_shows_a_closed_place_with_its_barrier_and_sign() -> void:
	var place: VillagePlace = await _start_round()
	assert_not_null(place, "le lieu est dans le village")
	assert_false(place.is_open())
	assert_not_null(place.barrier(), "la barrière barre le portail")
	assert_eq(place.sign_text(), lines["closed_sign"])
	assert_eq(place.sign_text(), "Fermé… pour l'instant !")
	assert_false(_map_names().has(PLACE), "un lieu fermé n'est pas sur la carte")


func test_the_barrier_is_present_or_absent_depending_on_the_unlocked_ids() -> void:
	var place: VillagePlace = await _start_round()
	place.refresh([] as Array[String])
	assert_not_null(place.barrier())
	place.refresh(["Garden", "Bakery"] as Array[String])
	assert_not_null(place.barrier(), "l'ouverture d'un autre lieu n'ouvre pas celui-ci")
	place.refresh(state.open_places())
	assert_not_null(place.barrier())
	_play_rounds(_rounds_for_step() - 1)
	place.refresh(state.open_places())
	assert_not_null(place.barrier(), "à une tournée de l'étape, encore fermé")
	_play_rounds(1)
	assert_true(state.unlocked_growth().has(STEP))
	place.refresh(state.open_places())
	assert_null(place.barrier(), "l'étape est débloquée : plus de barrière")
	assert_false(place.has_node(^"Barrier"))
	assert_eq(place.sign_text(), lines["places"][PLACE], "le panneau porte le nom du lieu")


func test_the_place_is_open_for_good_once_the_step_is_unlocked() -> void:
	_play_rounds(_rounds_for_step())
	state.start_new_week()
	var place: VillagePlace = await _start_round()
	assert_true(place.is_open())
	assert_null(place.barrier())
	_play_rounds(5)
	place.refresh(state.open_places())
	assert_null(place.barrier())
	var relaunched: Node = autofree(GAME_STATE.new())
	relaunched.save_dir = save_dir
	relaunched.load_all()
	assert_true(relaunched.open_places().has(PLACE), "rien à sauvegarder en plus : l'historique suffit")


func test_the_place_opens_when_the_village_grows_during_the_session() -> void:
	var place: VillagePlace = await _start_round()
	assert_not_null(place.barrier())
	_play_rounds(_rounds_for_step())
	assert_null(place.barrier(), "village_grown rafraîchit le lieu")
	assert_true(_map_names().has(PLACE))


func test_the_map_lists_the_place_once_it_is_open() -> void:
	_play_rounds(_rounds_for_step() - 1)
	await _start_round()
	assert_false(_map_names().has(PLACE))
	var map: VillageMap = _open_map()
	assert_false(map.label_texts().has(lines["places"][PLACE]))
	map.close()
	_play_rounds(1)
	assert_true(_map_names().has(PLACE), "le lieu ouvert est dans les lieux de la carte")
	map = _open_map()
	assert_true(map.label_texts().has("L'étang"), "son nom est sur une étiquette de la carte")
	assert_eq(map.names[PLACE], lines["places"][PLACE])


func test_the_closed_sign_and_the_name_are_clean_labels_read_aloud() -> void:
	var root: Control = VILLAGE.instantiate() as Control
	add_child_autofree(root)
	var world: Node3D = root.get_node("WorldView/World/PostOfficeSquare") as Node3D
	var place: VillagePlace = world.get_node(PLACE) as VillagePlace
	var postman: Node3D = world.get_node("Postman") as Node3D
	place.configure(lines["closed_sign"], lines["places"][PLACE])
	await wait_process_frames(2)
	var layer: Control = root.get_node("TextLayer/WorldTexts") as Control
	var label: WordLabel = layer.get_child(0) as WordLabel
	assert_not_null(label, "un WordLabel net dans la couche UI, au-dessus du filtre")
	assert_true(label.is_in_group(WordLabel.TARGET_GROUP), "cible du bouton de lecture")
	assert_true(label.world_anchored)
	assert_eq(label.read_text(), "Fermé… pour l'instant !")
	place.update_near(postman.global_position)
	await wait_process_frames(2)
	assert_false(label.visible, "de loin, le panneau ne vole pas le bouton de lecture")
	place.refresh([PLACE] as Array[String])
	assert_eq(label.read_text(), "L'étang")
	assert_true(label.is_in_group(WordLabel.TARGET_GROUP))


func test_the_sign_texts_are_in_the_voice_pipeline() -> void:
	var fixture: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/round_texts.json"))
	var clips: Array = Array(RoundTexts.round_texts(fixture["week"])).map(func(c: String) -> String: return Speech.normalize(c))
	for text: String in [str(lines["closed_sign"]), str(lines["places"][PLACE])]:
		for clip: String in Speech.split_clips(text):
			assert_true(clips.has(Speech.normalize(clip)), "pas de voix pour « %s »" % clip)


func test_the_closed_barrier_stops_the_postman_and_the_open_gate_lets_him_in() -> void:
	var root: Control = VILLAGE.instantiate() as Control
	add_child_autofree(root)
	var world: Node3D = root.get_node("WorldView/World/PostOfficeSquare") as Node3D
	var place: VillagePlace = world.get_node(PLACE) as VillagePlace
	var postman: Postman = world.get_node("Postman") as Postman
	var inward: Vector3 = place.global_basis.z.normalized()
	var gate: Vector3 = place.global_position - inward * VillagePlace.HALF.y
	postman.controlled = false
	for open: bool in [false, true]:
		var open_ids: Array[String] = []
		if open:
			open_ids.append(PLACE)
		place.refresh(open_ids)
		await wait_physics_frames(2)
		postman.global_position = gate - inward * 1.2
		postman.walk_direction = inward
		await wait_physics_frames(150)
		postman.walk_direction = Vector3.ZERO
		var past_gate: float = (postman.global_position - gate).dot(inward)
		if open:
			assert_gt(past_gate, 0.3, "le portail ouvert laisse entrer")
		else:
			assert_lt(past_gate, 0.0, "la barrière ferme le portail")


func test_the_place_never_blocks_a_delivery_route() -> void:
	var root: Control = VILLAGE.instantiate() as Control
	add_child_autofree(root)
	var world: Node3D = root.get_node("WorldView/World/PostOfficeSquare") as Node3D
	var place: VillagePlace = world.get_node(PLACE) as VillagePlace
	var start: Vector2 = _ground((world.get_node("PostOffice") as Building).door().global_position)
	var margin: float = 0.35 + 1.0  # le rayon du facteur et un mètre de bon sens
	var bodies: Array[StaticBody3D] = [place.get_node("Fence") as StaticBody3D, place.barrier()]
	var legs: Array[Vector2] = []
	for house: String in HOUSES:
		legs.append(_ground((world.get_node("Houses/" + house) as Building).door().global_position))
	for body: StaticBody3D in bodies:
		for child: Node in body.get_children():
			var shape: CollisionShape3D = child as CollisionShape3D
			if shape == null:
				continue
			var half: Vector3 = (shape.shape as BoxShape3D).size / 2.0
			var center: Vector2 = _ground(shape.global_position)
			for goal: Vector2 in legs:
				var closest: Vector2 = Geometry2D.get_closest_point_to_segment(center, start, goal)
				var gap: float = maxf(absf(closest.x - center.x) - half.x, absf(closest.y - center.y) - half.z)
				assert_gt(gap, margin, "%s trop près d'un trajet de livraison" % shape.name)


func _ground(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)
