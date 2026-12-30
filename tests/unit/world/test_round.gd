extends GutTest
## P1-11 : une tournée jouée de bout en bout dans le village, avec les vrais gabarits. Même en
## ratant toutes les réponses, l'enfant n'est jamais bloqué : chaque trajet a son colis adressé et
## son oiseau, chaque exercice finit, et le retour montre un tampon et une récompense.

const SCENE: PackedScene = preload("res://scenes/main/round.tscn")
const DIRECTOR := preload("res://scripts/core/session_director.gd")
const WORD_BANK := preload("res://scripts/core/word_bank.gd")
const PROGRESS := preload("res://scripts/core/progress.gd")
const GAME_STATE := preload("res://scripts/core/game_state.gd")
const WEEK_PATH: String = "res://tests/fixtures/week_ce2.json"
## Un gabarit cassé : son script n'étend pas Exercise.
const BROKEN: String = "res://tests/fixtures/exercises/not_an_exercise.gd"
## Garde-fou : une tournée finie bien avant ; au-delà, l'enfant serait bloqué.
const MAX_ACTIONS: int = 60
const STREET_OFFSET: float = 2.5

var round_scene: RoundScene
var director: Node
var state: Node
var kinds: Array[String] = []
var save_dir: String = ""
var camera_watch: CameraWatch


class CameraWatch:
	var camera: GuidedCamera
	var postman: Node3D
	var curtain: ColorRect
	var seen_in_set: Array[bool] = []
	var curtain_at_cut: Array[float] = []
	const FARTHEST_FROM_THE_POSTMAN: float = 20.0
	var crossing: Array[Vector3] = []

	func _init(watched_camera: GuidedCamera, watched_postman: Node3D, watched_curtain: ColorRect) -> void:
		camera = watched_camera
		postman = watched_postman
		curtain = watched_curtain

	func sample() -> void:
		if not is_instance_valid(camera):
			return
		if camera.global_position.distance_to(postman.global_position) > FARTHEST_FROM_THE_POSTMAN:
			crossing.append(camera.global_position)
		if not seen_in_set.is_empty() and seen_in_set.back() != camera.in_set():
			curtain_at_cut.append(curtain.modulate.a)
		seen_in_set.append(camera.in_set())


func after_each() -> void:
	if not DirAccess.dir_exists_absolute(save_dir):
		return
	for f: String in DirAccess.get_files_at(save_dir):
		DirAccess.remove_absolute(save_dir.path_join(f))
	DirAccess.remove_absolute(save_dir)


func before_each() -> void:
	# Sous .godot/ (ignoré par git) : inscriptible même dans le bac à sable d'un agent.
	save_dir = ProjectSettings.globalize_path("res://.godot/test_saves/round_%d" % Time.get_ticks_usec())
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
	kinds.clear()
	director.step_started.connect(func(step: Dictionary) -> void:
		if not step.is_empty():
			kinds.append(step["kind"]))
	round_scene = SCENE.instantiate() as RoundScene
	round_scene.autostart = false
	round_scene.fade_seconds = 0.0
	round_scene.director = director
	round_scene.speaker = _mute
	round_scene.wait_for_speech = false
	round_scene.exercise_opened.connect(func(exercise: Exercise) -> void: exercise.set(&"speaker", _mute))
	add_child_autofree(round_scene)
	await wait_physics_frames(2)


func _mute(_text: String) -> void:
	pass


## Pose le facteur devant la porte de `place` et laisse la scène le voir arriver.
func _go_to(place: String) -> void:
	round_scene.postman().global_position = round_scene.door_of(place) + Vector3(0, 0, 0.6)
	await wait_physics_frames(3)


## Joue l'exercice ouvert en ratant tout : 3 essais faux, puis la réponse montrée est validée.
func _fail_everything(exercise: Exercise) -> void:
	for id: String in exercise.request.item_ids():
		for attempt in RetryFlow.DEFAULT_MAX_ATTEMPTS:
			await exercise.answer(id, false)
		await exercise.confirm_answer(id)
	assert_true(exercise.is_finished(), "%s finit même tout raté" % exercise.request.template_id)
	await wait_process_frames(3)


func _address_of(place: String) -> PackedStringArray:
	var lines: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/round.json"))["lines"]
	var who: Dictionary = round_scene.characters[ContextPicker.character_of(place, round_scene.characters)]
	return PackedStringArray([who["name"], lines["places"][place]])


func test_all_wrong_round_reaches_the_return_with_stamp_and_reward() -> void:
	round_scene.start(5)
	for action in MAX_ACTIONS:
		match round_scene.phase:
			RoundScene.Phase.WALK:
				if director.current_step()["kind"] != RoundBuilder.KIND_RETURN:
					assert_eq(round_scene.postman().parcels().top().address, _address_of(round_scene.target), "l'adresse est écrite sur le colis qu'il porte")
				_assert_the_bird_shows_the_way_to_the_door()
				await _go_to(round_scene.target)
			RoundScene.Phase.EXERCISE:
				await _fail_everything(round_scene.exercise)
			RoundScene.Phase.RETURN:
				break
	assert_eq(round_scene.phase, RoundScene.Phase.RETURN, "la tournée arrive au retour")
	assert_eq(kinds, ["delivery", "delivery", "delivery", "return"] as Array[String])
	var screen: RoundReturn = round_scene.return_screen()
	assert_true(screen.visible)
	assert_eq(screen.filled_slots(), 1, "un tampon sur la carte")
	assert_ne(screen.stamp_text(), "")
	assert_string_contains(screen.reward_line_text(), str(director.summary["reward"]["text"]))
	assert_ne(str(director.summary["reward"].get("text", "")), "", "une récompense, malgré les erreurs")
	assert_eq(state.history().size(), 1, "la tournée est dans l'historique")
	screen.min_show_s = 0.0
	while screen.visible:
		screen.close()
	assert_eq(round_scene.phase, RoundScene.Phase.FREE, "puis le temps libre")
	assert_true(round_scene.postman().controlled, "le facteur marche de nouveau")
	await wait_physics_frames(2)
	assert_true(round_scene.postman().parcels().is_empty(), "tout est livré")


func test_the_round_starts_with_the_walk_to_the_first_house() -> void:
	round_scene.start(5)
	assert_eq(round_scene.phase, RoundScene.Phase.WALK, "plus de tri du courrier : le facteur part")
	assert_true(SessionDirector.HOUSES.has(round_scene.target), "vers la première maison")
	assert_eq(kinds, ["delivery"] as Array[String])


func _way_to_target() -> Vector3:
	var postman: Postman = round_scene.postman()
	var ground: VillageGround = (round_scene.get_node("Village/WorldView/World/PostOfficeSquare") as SquareDressing).ground
	return WalkingWays.new(postman.get_world_3d(), postman, ground.is_water).heading(postman.global_position, round_scene.door_of(round_scene.target))


func _assert_the_bird_shows_the_way_to_the_door() -> void:
	var bird: GuideBird = round_scene.guide()
	assert_true(bird.visible, "l'oiseau bleu accompagne la marche vers %s" % round_scene.target)
	for i: int in 60:
		bird.advance(0.1)
	var flown: Vector3 = bird.global_position - round_scene.postman().global_position
	flown.y = 0.0
	if not bird.perched:
		assert_gt(flown.normalized().dot(_way_to_target()), 0.99, "il vole vers la porte de %s" % round_scene.target)


func test_the_blue_bird_leads_every_walk_and_turns_as_the_postman_walks() -> void:
	round_scene.start(5)
	for action in MAX_ACTIONS:
		if round_scene.phase == RoundScene.Phase.RETURN:
			break
		if round_scene.phase == RoundScene.Phase.EXERCISE:
			assert_true(round_scene.guide().perched, "l'oiseau qui sait lire est posé près de lui pendant un exercice")
			await _fail_everything(round_scene.exercise)
		elif round_scene.phase == RoundScene.Phase.WALK:
			_assert_the_bird_shows_the_way_to_the_door()
			round_scene.postman().global_position = Vector3(1.0, 0.0, 2.0)
			await wait_physics_frames(2)
			_assert_the_bird_shows_the_way_to_the_door()
			await _go_to(round_scene.target)
	assert_true(round_scene.guide().perched, "et au retour")


func test_the_blue_bird_waits_on_the_sign_of_the_right_house_near_its_door() -> void:
	round_scene.start(5)
	round_scene.postman().global_position = round_scene.door_of(round_scene.target) + Vector3(0, 0, RoundScene.PERCH_DISTANCE - 1.0)
	await wait_physics_frames(2)
	for i: int in 60:
		round_scene.guide().advance(0.1)
	assert_true(round_scene.guide().is_settled())
	assert_almost_eq(round_scene.guide().global_position, round_scene.signs().perch_over(round_scene.target), Vector3.ONE * GuideBird.SETTLED)


func _a_postman_moved_by_hand() -> Postman:
	var postman: Postman = round_scene.postman()
	postman.set_physics_process(false)
	return postman


func _walk_along(route: Array[Vector3]) -> void:
	var postman: Postman = _a_postman_moved_by_hand()
	var steps_left: int = 4000
	for waypoint: Vector3 in route:
		while postman.global_position.distance_to(waypoint) > 0.01:
			postman.global_position += (waypoint - postman.global_position).limit_length(0.05)
			await wait_physics_frames(1)
			steps_left -= 1
			if steps_left < 0:
				fail_test("le facteur est bloqué avant %s" % waypoint)
				return


func _door_front(place: String) -> Vector3:
	return round_scene.door_of(place) + Vector3(0, 0, 0.6)


func _street_point(place: String) -> Vector3:
	var door: Vector3 = round_scene.door_of(place)
	return Vector3(door.x, door.y, door.z + STREET_OFFSET)


func _street_route_to(place: String) -> Array[Vector3]:
	var start: Vector3 = round_scene.postman().global_position
	var street_point: Vector3 = _street_point(place)
	return [Vector3(start.x, street_point.y, street_point.z), street_point, _door_front(place)]


func _another_house(avoided: String) -> String:
	return "HouseA" if avoided != "HouseA" else "HouseB"


func test_at_a_wrong_door_the_bird_comes_to_fetch_the_postman_without_a_word() -> void:
	var spoken: Array[String] = []
	round_scene.speaker = func(text: String) -> void: spoken.append(text)
	round_scene.start(5)
	assert_eq(round_scene.phase, RoundScene.Phase.WALK)
	await wait_physics_frames(30)
	assert_eq(round_scene.bubble_text(), "", "quitter le bureau n'est pas une erreur, même immobile devant sa porte")
	var wrong: String = _another_house(round_scene.target)
	await _walk_along(_street_route_to(wrong))
	await wait_physics_frames(30)
	assert_eq(round_scene.phase, RoundScene.Phase.WALK, "une mauvaise porte n'ouvre rien")
	assert_true(round_scene.guide().is_calling(), "l'oiseau tourne autour de lui")
	assert_eq(round_scene.bubble_text(), "", "sans reproche écrit")
	assert_eq(spoken, [] as Array[String], "ni dit")
	await _walk_along([_door_front(round_scene.target)])
	await wait_physics_frames(3)
	assert_eq(round_scene.phase, RoundScene.Phase.EXERCISE, "la bonne porte ouvre la livraison")


func test_walking_past_a_wrong_door_without_stopping_never_scolds() -> void:
	round_scene.start(5)
	var wrong: String = _another_house(round_scene.target)
	var crossed_wrong_door: bool = false
	var route: Array[Vector3] = _street_route_to(wrong)
	route.append_array([_street_point(wrong), _door_front(round_scene.target)])
	var postman: Postman = _a_postman_moved_by_hand()
	for waypoint: Vector3 in route:
		while round_scene.phase == RoundScene.Phase.WALK and postman.global_position.distance_to(waypoint) > 0.01:
			postman.global_position += (waypoint - postman.global_position).limit_length(0.05)
			await wait_physics_frames(1)
			crossed_wrong_door = crossed_wrong_door or round_scene.doors_near_postman().has(wrong)
			assert_false(round_scene.guide().is_calling(), "traverser la zone d'une porte sans s'arrêter n'appelle pas l'oiseau")
	assert_true(crossed_wrong_door, "le trajet traverse bien la porte de %s" % wrong)
	assert_eq(round_scene.phase, RoundScene.Phase.EXERCISE, "puis il arrive à la bonne porte")


func test_a_full_round_walked_to_each_door_never_scolds() -> void:
	round_scene.start(5)
	var postman: Postman = _a_postman_moved_by_hand()
	for action in MAX_ACTIONS:
		if round_scene.phase == RoundScene.Phase.RETURN:
			break
		if round_scene.phase == RoundScene.Phase.EXERCISE:
			await _fail_everything(round_scene.exercise)
		elif round_scene.phase == RoundScene.Phase.WALK:
			var goal: Vector3 = _door_front(round_scene.target)
			while round_scene.phase == RoundScene.Phase.WALK:
				postman.global_position += (goal - postman.global_position).limit_length(0.05)
				await wait_physics_frames(1)
				assert_false(round_scene.guide().is_calling(), "aucune mauvaise porte visitée : l'oiseau montre seulement le chemin")
		else:
			await wait_physics_frames(1)
	assert_eq(round_scene.phase, RoundScene.Phase.RETURN)


func _says(spoken: Array[String], line: String) -> bool:
	return spoken.any(func(text: String) -> bool: return text.contains(line))


func test_each_house_has_an_inhabitant_who_greets_laughs_kindly_and_thanks() -> void:
	var spoken: Array[String] = []
	var record: Callable = func(text: String) -> void: spoken.append(text)
	round_scene.speaker = record
	round_scene.exercise_opened.connect(func(exercise: Exercise) -> void: exercise.set(&"speaker", record))
	round_scene.start(5)
	assert_null(round_scene.doorstep(), "personne ne salue au bureau de poste")
	var houses: int = 0
	for action in MAX_ACTIONS:
		if round_scene.phase == RoundScene.Phase.RETURN:
			break
		if round_scene.phase != RoundScene.Phase.WALK:
			await wait_physics_frames(1)
			continue
		var step: Dictionary = director.current_step()
		if step["kind"] != RoundBuilder.KIND_DELIVERY:
			await _go_to(round_scene.target)
			continue
		var context: Dictionary = step["context"]
		var lines: Dictionary = context["lines"]
		var character: Dictionary = round_scene.characters[context["character"]]
		spoken.clear()
		await _go_to(round_scene.target)
		houses += 1
		assert_eq(round_scene.phase, RoundScene.Phase.EXERCISE)
		var resident: PaintedCharacter = round_scene.doorstep().resident
		assert_eq(resident.model, InhabitantLook.model(character), "un habitant à la porte de %s" % step["place"])
		assert_eq(round_scene.voices().speaker(), resident, "c'est lui qui parle")
		assert_true(ContextPicker.word_count(lines["greeting"]) <= 10, "un salut de 10 mots au plus")
		assert_eq(spoken[0], lines["greeting"], "il salue le facteur, lu à voix haute, avant l'exercice")
		var exercise: Exercise = round_scene.exercise
		await _fail_everything(exercise)
		assert_true(Array(lines["error"]).any(func(line: String) -> bool: return _says(spoken, line)), "une réplique drôle (%s, %s)" % [step["template"], spoken])
		assert_true(Array(lines["success"]).any(func(line: String) -> bool: return _says(spoken, line)), "un merci (%s)" % step["template"])
		assert_null(round_scene.doorstep(), "il referme sa porte quand la livraison est finie")
	assert_eq(houses, 3, "un habitant à chacune des trois maisons")


## Va à la première maison de la tournée et rend sa porte.
func _arrive_at_first_house() -> String:
	round_scene.start(5)
	var house: String = round_scene.target
	await _go_to(house)
	return house


func test_delivery_is_played_on_the_doorstep_of_the_house() -> void:
	var house: String = await _arrive_at_first_house()
	assert_eq(round_scene.phase, RoundScene.Phase.EXERCISE)
	var doorstep: Doorstep = round_scene.doorstep()
	assert_eq(doorstep.global_position, round_scene.door_of(house), "devant la porte de %s" % house)
	var camera: GuidedCamera = round_scene.postman().get_parent().get_node("Camera") as GuidedCamera
	assert_true(camera.in_set(), "la caméra guidée est posée devant la maison")
	await wait_physics_frames(120)
	assert_lt(camera.global_position.distance_to(doorstep.shot().origin), 0.3, "elle s'y est posée")
	# L'exercice est dans le cadre du décor, qui reste visible autour.
	var exercise: Exercise = round_scene.exercise
	var host: Control = exercise.get_parent() as Control
	assert_eq(host.anchor_left, Doorstep.EXERCISE_FRAME.position.x)
	assert_eq(host.anchor_right, Doorstep.EXERCISE_FRAME.end.x)
	assert_lt(Doorstep.EXERCISE_FRAME.size.x, 1.0, "le cadre ne couvre pas tout l'écran")
	var backdrop: ColorRect = round_scene.find_child("ExerciseBackdrop", true, false) as ColorRect
	assert_false(backdrop.visible, "plus de fond opaque plein écran dans un décor")


## #260 : à la livraison, l'habitant de la maison se tient devant sa porte et réagit de tout son corps.
func test_the_inhabitant_at_his_door_reacts_to_each_answer() -> void:
	await _arrive_at_first_house()
	var resident: PaintedCharacter = round_scene.doorstep().resident
	var exercise: Exercise = round_scene.exercise
	var ids: Array = exercise.request.item_ids()
	assert_false(resident.is_moved())
	await exercise.answer(str(ids[0]), false)
	assert_true(resident.is_moved(), "une erreur le fait vaciller")
	await wait_seconds(PaintedCharacter.WOBBLE_SECONDS * 6.0)
	assert_false(resident.is_moved())
	await exercise.answer(str(ids[0]), true)
	assert_true(resident.is_moved(), "une bonne réponse le fait sauter de joie")


## #385 : entre la rue et le décor, la caméra ne traverse jamais le village (haies, pavés) : elle coupe sous un rideau
## opaque, dans les deux sens.
func test_the_camera_never_crosses_the_village_between_the_street_and_the_place() -> void:
	round_scene.fade_seconds = 0.2
	var camera: GuidedCamera = round_scene.postman().get_parent().get_node("Camera") as GuidedCamera
	var curtain: ColorRect = round_scene.find_child("Curtain", true, false) as ColorRect
	camera_watch = CameraWatch.new(camera, round_scene.postman(), curtain)
	round_scene.start(5)
	camera.look_away()
	while camera.rejoining():
		await wait_physics_frames(5)
	get_tree().physics_frame.connect(camera_watch.sample)
	await _go_to(round_scene.target)
	await wait_physics_frames(60)
	assert_true(camera.in_set(), "la caméra est entrée dans le décor")
	await _fail_everything(round_scene.exercise)
	await wait_seconds(AddressedParcel.FLIGHT_SECONDS + PaintedCharacter.HOP_SECONDS * 6.0 + 1.0)
	get_tree().physics_frame.disconnect(camera_watch.sample)
	assert_false(camera.in_set(), "et elle en est sortie")
	assert_eq(camera_watch.crossing, [] as Array[Vector3], "jamais loin du facteur")
	assert_eq(camera_watch.curtain_at_cut.size(), 2, "une coupe à l'entrée, une à la sortie")
	for opacity: float in camera_watch.curtain_at_cut:
		assert_gt(opacity, 0.85, "le rideau est opaque quand la caméra change de plan (l'échantillon suit la coupe d'une image)")
	assert_almost_eq(curtain.modulate.a, 0.0, 0.01, "le rideau est ouvert une fois revenu dans la rue")


func test_leaving_the_delivery_brings_the_camera_back_to_the_door() -> void:
	var house: String = await _arrive_at_first_house()
	var doorstep: Doorstep = round_scene.doorstep()
	var camera: GuidedCamera = round_scene.postman().get_parent().get_node("Camera") as GuidedCamera
	await wait_physics_frames(60)
	await _fail_everything(round_scene.exercise)
	await wait_physics_frames(120)
	assert_false(camera.in_set(), "la caméra est sortie du décor")
	assert_null(round_scene.doorstep(), "le décor est retiré")
	assert_false(is_instance_valid(doorstep) and doorstep.is_inside_tree(), "le décor est libéré")
	var door: Vector3 = round_scene.door_of(house)
	assert_lt(Vector2(camera.global_position.x - door.x, 0).length(), 6.0, "la caméra regarde de nouveau la porte")
	assert_eq(round_scene.phase, RoundScene.Phase.WALK, "la tournée continue")


## #64 : un « livré » sonne à chaque livraison ; même tout raté, jamais d'autre bruit d'échec que le « boing » drôle.
func test_parcel_sounds_on_each_delivery() -> void:
	var sound: Node = get_node("/root/Sound")
	sound.played.clear()
	round_scene.start(5)
	for action in MAX_ACTIONS:
		match round_scene.phase:
			RoundScene.Phase.WALK:
				await _go_to(round_scene.target)
			RoundScene.Phase.EXERCISE:
				await _fail_everything(round_scene.exercise)
			RoundScene.Phase.RETURN:
				break
	assert_eq(sound.played.count(&"delivered"), 3, "un « livré » par livraison")
	assert_eq(sound.played.count(&"right"), 0, "rien n'a été réussi : pas de fanfare")
	for played: StringName in sound.played:
		assert_true(played in [&"pickup", &"delivered", &"wrong", &"step"], "« %s » n'est pas un bruit d'échec" % played)


func test_village_ambience_runs_and_the_river_follows_the_postman() -> void:
	var sound: Node = get_node("/root/Sound")
	assert_true(sound._ambience_wanted, "les ambiances du village sont demandées à l'ouverture")
	var postman: Postman = round_scene.postman()
	postman.global_position = Vector3(VillagePlan.crossing("OldBridge").middle.x, 0, 0)
	await wait_physics_frames(2)
	assert_almost_eq(sound._river.volume_db, 0.0, 0.5, "au bord de l'eau, la rivière est pleine")
	postman.global_position = Vector3(6, 0, 3)
	await wait_physics_frames(2)
	assert_eq(sound._river.volume_db, AudioMix.MUTE_DB, "au milieu du village, plus de rivière")


func test_missing_template_is_skipped_not_blocking() -> void:
	director.registry = ExerciseRegistry.new()
	director.registry.register("find_address", "res://scenes/exercises/find_address/find_address.tscn", PackedStringArray(["hear", "recognize"]))
	# Tour 1 (discover, mots à « hear ») : seuls les gabarits qui couvrent « hear » sont permis,
	# donc le gabarit cassé doit en faire partie pour être tiré.
	director.registry.register("fix_label", BROKEN, PackedStringArray(["hear", "recognize", "rebuild"]))
	director.registry.register("parcel_count", BROKEN, PackedStringArray(["rule"]))
	round_scene.start(5)
	for action in MAX_ACTIONS:
		if round_scene.phase == RoundScene.Phase.RETURN:
			break
		if round_scene.phase == RoundScene.Phase.WALK:
			await _go_to(round_scene.target)
		elif round_scene.exercise != null:
			await _fail_everything(round_scene.exercise)
	assert_eq(round_scene.phase, RoundScene.Phase.RETURN)
	# Chaque étape qui tire un gabarit cassé coûte une erreur, jamais un blocage : on compte les étapes
	# du plan plutôt que de figer un nombre qui dépend du tirage du planificateur.
	var broken_steps: int = 0
	for step: Dictionary in director.steps:
		if step["template"] in ["fix_label", "parcel_count"]:
			broken_steps += 1
	assert_push_error(broken_steps)


# --- Jeu libre : la devinette et la carte postale cachée (#124) ---


## Joue la tournée jusqu'au retour, ferme le retour : on est en temps libre.
func _reach_free() -> void:
	round_scene.start(5)
	for action in MAX_ACTIONS:
		match round_scene.phase:
			RoundScene.Phase.WALK:
				await _go_to(round_scene.target)
			RoundScene.Phase.EXERCISE:
				await _fail_everything(round_scene.exercise)
			RoundScene.Phase.RETURN:
				break
	var screen: RoundReturn = round_scene.return_screen()
	screen.min_show_s = 0.0
	while screen.visible:
		screen.close()


func _hide_place(card: Dictionary) -> Vector3:
	var at: Array = card["position"]
	return Vector3(float(at[0]), 0.0, float(at[1]))


func test_free_play_riddle_then_collecting_the_postcard_moves_to_the_next() -> void:
	await _reach_free()
	assert_eq(round_scene.phase, RoundScene.Phase.FREE)
	var spoken: Array[String] = []
	round_scene.speaker = func(text: String) -> void: spoken.append(text)
	var cards: Array = state.postcards()
	var first: Dictionary = cards[0]
	assert_string_ends_with(round_scene.riddle_text(), str(first["riddle"]), "la devinette de la première carte")
	assert_eq(round_scene.hidden_postcard_id(), str(first["id"]), "la carte est posée dans le village")
	round_scene.postman().global_position = _hide_place(first)
	await wait_physics_frames(3)
	assert_true(state.postcards_found.has(str(first["id"])), "la trouvaille est notée")
	assert_true(spoken.has(str(first["text"])), "la phrase de la carte est dite")
	assert_eq(round_scene.postcard_reveal().found_id, str(first["id"]), "la carte se retourne en grand")
	assert_eq(round_scene.riddle_text(), str((cards[1] as Dictionary)["riddle"]), "la devinette suivante")
	assert_eq(round_scene.hidden_postcard_id(), str((cards[1] as Dictionary)["id"]))


func test_free_play_with_every_postcard_found_shows_no_riddle_and_places_nothing() -> void:
	for card: Variant in state.postcards():
		state.postcards_found.append(str((card as Dictionary)["id"]))
	await _reach_free()
	assert_eq(round_scene.phase, RoundScene.Phase.FREE)
	assert_false(round_scene.riddle_text().contains("Je "), "plus de devinette : %s" % round_scene.riddle_text())
	assert_eq(round_scene.hidden_postcard_id(), "")


func test_finding_the_last_postcard_removes_the_riddle() -> void:
	var cards: Array = state.postcards()
	for card: Variant in cards.slice(0, cards.size() - 1):
		state.postcards_found.append(str((card as Dictionary)["id"]))
	await _reach_free()
	var last: Dictionary = cards[cards.size() - 1]
	assert_string_ends_with(round_scene.riddle_text(), str(last["riddle"]))
	round_scene.postman().global_position = _hide_place(last)
	await wait_physics_frames(3)
	assert_eq(state.next_postcard(), {} as Dictionary)
	assert_eq(round_scene.riddle_text(), "")
	assert_eq(round_scene.hidden_postcard_id(), "")


func test_whoever_receives_the_last_parcel_says_goodbye() -> void:
	var spoken: Array[String] = []
	round_scene.speaker = func(text: String) -> void: spoken.append(text)
	var bubbles: Array[String] = []
	round_scene.start(5)
	for delivery: int in 3:
		if delivery == 2:
			round_scene.fade_seconds = 0.05
			round_scene.wait_for_speech = true
		await _go_to(round_scene.target)
		await wait_seconds(1.0)
		var id: String = ContextPicker.character_of(round_scene.target, round_scene.characters)
		await _fail_everything(round_scene.exercise)
		if delivery == 2:
			for tick: int in 60:
				await wait_seconds(0.05)
				bubbles.append(round_scene.bubble_text())
			assert_has(spoken, round_scene.characters[id]["farewell"])
			assert_has(bubbles, round_scene.characters[id]["farewell"], "écrit au-dessus de sa tête")
	assert_true(round_scene.postman().parcels().is_empty())


func test_the_bird_tells_the_riddle_to_who_comes_near_the_board() -> void:
	state.postcards_found.append(str((state.postcards()[0] as Dictionary)["id"]))
	await _reach_free()
	var spoken: Array[String] = []
	round_scene.speaker = func(text: String) -> void: spoken.append(text)
	round_scene.postman().global_position = Vector3(0.0, 0.0, 12.0)
	await wait_physics_frames(3)
	spoken.clear()
	assert_eq(round_scene.bubble_text(), "", "loin du tableau, rien ne parle")
	round_scene.postman().global_position = round_scene.board().global_position + Vector3(0.0, 0.0, 1.5)
	await wait_physics_frames(3)
	assert_eq(round_scene.bubble_text(), round_scene.riddle_text())
	assert_eq(spoken, [round_scene.riddle_text()] as Array[String], "dite une seule fois")
	assert_eq(round_scene.voices().speaker(), round_scene.guide(), "par l'oiseau bleu")
	var bubble: Control = round_scene.get_node("%Bubble") as Control
	var screen: Vector2 = round_scene.get_viewport().get_visible_rect().size
	assert_true(Rect2(Vector2.ZERO, screen).encloses(Rect2(bubble.position, bubble.get_combined_minimum_size())), "dans l'écran")
