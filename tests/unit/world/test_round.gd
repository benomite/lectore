extends GutTest
## P1-11 : une tournée jouée de bout en bout dans le village, avec les vrais gabarits. Même en
## ratant toutes les réponses, l'enfant n'est jamais bloqué : chaque trajet a sa consigne et sa
## flèche, chaque exercice finit, et le retour montre un tampon et une récompense.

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
	var crossing: Array[Vector3] = []

	func _init(watched_camera: GuidedCamera, watched_postman: Node3D, watched_curtain: ColorRect) -> void:
		camera = watched_camera
		postman = watched_postman
		curtain = watched_curtain

	func sample() -> void:
		if not is_instance_valid(camera):
			return
		var in_street: bool = camera.global_position.distance_to(postman.global_position) < GuidedCamera.FAR_SET_DISTANCE
		var in_place: bool = camera.global_position.distance_to(PlaceSets.ORIGIN) < GuidedCamera.FAR_SET_DISTANCE
		if not in_street and not in_place:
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


func test_all_wrong_round_reaches_the_return_with_stamp_and_reward() -> void:
	round_scene.start(5)
	for action in MAX_ACTIONS:
		match round_scene.phase:
			RoundScene.Phase.WALK:
				assert_ne(round_scene.instruction_text(), "", "une consigne écrite pour chaque trajet")
				_assert_the_walk_shows_the_way_to_the_door()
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
	assert_eq(round_scene.guide_direction(), Vector3.ZERO, "pas de flèche au sol en temps libre")
	assert_eq(round_scene.marker_position(), Vector3.INF, "pas de signe de porte en temps libre")


func test_the_round_starts_with_the_walk_to_the_first_house() -> void:
	round_scene.start(5)
	assert_eq(round_scene.phase, RoundScene.Phase.WALK, "plus de tri du courrier : le facteur part")
	assert_true(SessionDirector.HOUSES.has(round_scene.target), "vers la première maison")
	assert_eq(kinds, ["delivery"] as Array[String])


func _way_to_target() -> Vector3:
	var postman: Postman = round_scene.postman()
	return WalkingWays.new(postman.get_world_3d(), postman).heading(postman.global_position, round_scene.door_of(round_scene.target))


func _assert_the_walk_shows_the_way_to_the_door() -> void:
	var guide: Vector3 = round_scene.guide_direction()
	if guide == Vector3.ZERO:
		assert_ne(round_scene.marker_position(), Vector3.INF, "près de la porte, le signe de la porte remplace la flèche")
	else:
		assert_gt(guide.dot(_way_to_target()), 0.99, "la flèche au sol montre la porte de %s" % round_scene.target)


func test_every_walk_shows_the_arrow_toward_its_target_and_it_turns_as_the_postman_walks() -> void:
	round_scene.start(5)
	for action in MAX_ACTIONS:
		if round_scene.phase == RoundScene.Phase.RETURN:
			break
		if round_scene.phase == RoundScene.Phase.EXERCISE:
			assert_eq(round_scene.guide_direction(), Vector3.ZERO, "pas de flèche pendant un exercice")
			assert_eq(round_scene.marker_position(), Vector3.INF, "pas de signe de porte pendant un exercice")
			await _fail_everything(round_scene.exercise)
		elif round_scene.phase == RoundScene.Phase.WALK:
			_assert_the_walk_shows_the_way_to_the_door()
			var sideways: Vector3 = round_scene.postman().global_position + Vector3(3.0, 0.0, 9.0)
			round_scene.postman().global_position = sideways
			await wait_physics_frames(2)
			if round_scene.guide_direction() != Vector3.ZERO:
				assert_gt(round_scene.guide_direction().dot(_way_to_target()), 0.99, "elle tourne avec le facteur")
			await _go_to(round_scene.target)
	assert_eq(round_scene.guide_direction(), Vector3.ZERO, "pas de flèche au retour")


func test_the_arrow_gives_way_to_the_door_sign_near_the_door() -> void:
	round_scene.start(5)
	round_scene.postman().global_position = round_scene.door_of(round_scene.target) + Vector3(0, 0, RoundScene.GUIDE_HANDOVER_DISTANCE - 1.0)
	await wait_physics_frames(2)
	assert_eq(round_scene.guide_direction(), Vector3.ZERO, "près de la porte, plus de flèche au sol")
	assert_ne(round_scene.marker_position(), Vector3.INF, "la porte se signale")


func _walk_along(route: Array[Vector3]) -> void:
	var postman: Postman = round_scene.postman()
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


func test_wrong_door_gets_a_gentle_line_once_when_the_postman_stops_there() -> void:
	var spoken: Array[String] = []
	round_scene.speaker = func(text: String) -> void: spoken.append(text)
	round_scene.start(5)
	assert_eq(round_scene.phase, RoundScene.Phase.WALK)
	await wait_physics_frames(30)
	assert_eq(round_scene.bubble_text(), "", "quitter le bureau n'est pas une erreur, même immobile devant sa porte")
	var wrong: String = _another_house(round_scene.target)
	await _walk_along(_street_route_to(wrong))
	await wait_physics_frames(30)
	var scold: String = str(round_scene.lines["wrong_door"])
	assert_eq(round_scene.phase, RoundScene.Phase.WALK, "une mauvaise porte n'ouvre rien")
	assert_eq(round_scene.bubble_text(), scold)
	await wait_physics_frames(30)
	assert_eq(spoken.count(scold), 1, "la phrase est dite une seule fois")
	await _walk_along([_door_front(round_scene.target)])
	await wait_physics_frames(3)
	assert_eq(round_scene.phase, RoundScene.Phase.EXERCISE, "la bonne porte ouvre la livraison")


func test_walking_past_a_wrong_door_without_stopping_never_scolds() -> void:
	round_scene.start(5)
	var scold: String = str(round_scene.lines["wrong_door"])
	var wrong: String = _another_house(round_scene.target)
	var crossed_wrong_door: bool = false
	var route: Array[Vector3] = _street_route_to(wrong)
	route.append_array([_street_point(wrong), _door_front(round_scene.target)])
	var postman: Postman = round_scene.postman()
	for waypoint: Vector3 in route:
		while round_scene.phase == RoundScene.Phase.WALK and postman.global_position.distance_to(waypoint) > 0.01:
			postman.global_position += (waypoint - postman.global_position).limit_length(0.05)
			await wait_physics_frames(1)
			crossed_wrong_door = crossed_wrong_door or round_scene.doors_near_postman().has(wrong)
			assert_ne(round_scene.bubble_text(), scold, "traverser la zone d'une porte sans s'arrêter ne gronde pas")
	assert_true(crossed_wrong_door, "le trajet traverse bien la porte de %s" % wrong)
	assert_eq(round_scene.phase, RoundScene.Phase.EXERCISE, "puis il arrive à la bonne porte")


func test_a_full_round_walked_to_each_door_never_scolds() -> void:
	round_scene.start(5)
	var scold: String = str(round_scene.lines["wrong_door"])
	var postman: Postman = round_scene.postman()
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
				assert_ne(round_scene.bubble_text(), scold, "aucune mauvaise porte visitée : aucun reproche")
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
	assert_false(round_scene.inhabitant().visible, "personne ne salue au bureau de poste")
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
		var card: InhabitantCard = round_scene.inhabitant()
		assert_eq(round_scene.phase, RoundScene.Phase.EXERCISE)
		assert_true(card.visible, "un habitant à la porte de %s" % step["place"])
		assert_eq(card.name_text(), character["name"], "son nom sur une étiquette")
		assert_true(ContextPicker.word_count(lines["greeting"]) <= 10, "un salut de 10 mots au plus")
		assert_eq(spoken[0], lines["greeting"], "il salue le facteur, lu à voix haute, avant l'exercice")
		var exercise: Exercise = round_scene.exercise
		var items: int = exercise.request.item_ids().size()
		await _fail_everything(exercise)
		assert_eq(card.puzzled_count, items * (RetryFlow.DEFAULT_MAX_ATTEMPTS), "il réagit à chaque erreur")
		assert_eq(card.happy_count, items, "et se réjouit à chaque mot fini : la scène finit sur un succès")
		assert_true(Array(lines["error"]).any(func(line: String) -> bool: return _says(spoken, line)), "une réplique drôle (%s, %s)" % [step["template"], spoken])
		assert_true(Array(lines["success"]).any(func(line: String) -> bool: return _says(spoken, line)), "un merci (%s)" % step["template"])
		assert_false(card.visible, "il referme sa porte quand la livraison est finie")
	assert_eq(houses, 3, "un habitant à chacune des trois maisons")


## Va à la première maison de la tournée et rend sa porte.
func _arrive_at_first_house() -> String:
	round_scene.start(5)
	var house: String = round_scene.target
	await _go_to(house)
	return house


## #157 : la livraison se joue dans le décor de la maison, sans fond opaque sur le village.
func test_delivery_is_played_inside_the_place_set_of_the_house() -> void:
	var house: String = await _arrive_at_first_house()
	assert_eq(round_scene.phase, RoundScene.Phase.EXERCISE)
	var place: PlaceSet = round_scene.place_set()
	assert_not_null(place, "un décor pour %s" % house)
	assert_eq(place.scene_file_path, PlaceSets.BY_BUILDING[house], "choisi par l'id du bâtiment")
	assert_true(place.is_inside_tree() and round_scene.is_ancestor_of(place), "le décor est dans la scène du monde")
	# Le facteur n'a pas bougé : c'est la caméra qui est allée dans le décor.
	var camera: GuidedCamera = round_scene.postman().get_parent().get_node("Camera") as GuidedCamera
	assert_true(camera.in_set(), "la caméra guidée est dans le décor")
	await wait_physics_frames(120)
	assert_lt(camera.global_position.distance_to(place.shot().origin), 0.3, "elle s'y est posée")
	# L'exercice est dans le cadre du décor, qui reste visible autour.
	var exercise: Exercise = round_scene.exercise
	var host: Control = exercise.get_parent() as Control
	assert_eq(host.anchor_left, place.exercise_frame.position.x)
	assert_eq(host.anchor_right, place.exercise_frame.end.x)
	assert_lt(place.exercise_frame.size.x, 1.0, "le cadre ne couvre pas tout l'écran")
	var backdrop: ColorRect = round_scene.find_child("ExerciseBackdrop", true, false) as ColorRect
	assert_false(backdrop.visible, "plus de fond opaque plein écran dans un décor")
	assert_gt(place.global_position.distance_to(round_scene.postman().global_position), 10.0, "le décor est à part du village")


## #260 : à la livraison, l'habitant de la maison est peint à côté de l'exercice et réagit : ravi à une
## bonne réponse, perplexe et drôle à une erreur, avec la même peinture que sur la place.
func test_the_inhabitant_beside_the_exercise_reacts_with_painted_faces() -> void:
	var house: String = await _arrive_at_first_house()
	var character: Dictionary = round_scene.characters[ContextPicker.character_of(house, round_scene.characters)]
	var card: InhabitantCard = round_scene.inhabitant()
	assert_true(card.has_portrait_art(), "%s est peint, pas un rond de couleur" % character["name"])
	assert_eq(card.face_texture(), InhabitantLook.face(character, InhabitantLook.NEUTRAL))
	var exercise: Exercise = round_scene.exercise
	var ids: Array = exercise.request.item_ids()
	await exercise.answer(str(ids[0]), false)
	assert_eq(card.expression, InhabitantLook.PUZZLED, "une erreur : sa tête perplexe")
	assert_eq(card.face_texture(), InhabitantLook.face(character, InhabitantLook.PUZZLED))
	await exercise.answer(str(ids[0]), true)
	assert_eq(card.expression, InhabitantLook.HAPPY, "une bonne réponse : son visage ravi")
	assert_eq(card.face_texture(), InhabitantLook.face(character, InhabitantLook.HAPPY))


## #385 : entre la rue et le décor, la caméra ne traverse jamais le village (haies, pavés) : elle coupe sous un rideau
## opaque, dans les deux sens.
func test_the_camera_never_crosses_the_village_between_the_street_and_the_place() -> void:
	round_scene.fade_seconds = 0.2
	var camera: GuidedCamera = round_scene.postman().get_parent().get_node("Camera") as GuidedCamera
	var curtain: ColorRect = round_scene.find_child("Curtain", true, false) as ColorRect
	camera_watch = CameraWatch.new(camera, round_scene.postman(), curtain)
	get_tree().physics_frame.connect(camera_watch.sample)
	round_scene.start(5)
	await _go_to(round_scene.target)
	await wait_physics_frames(60)
	assert_true(camera.in_set(), "la caméra est entrée dans le décor")
	await _fail_everything(round_scene.exercise)
	await wait_physics_frames(60)
	get_tree().physics_frame.disconnect(camera_watch.sample)
	assert_false(camera.in_set(), "et elle en est sortie")
	assert_eq(camera_watch.crossing, [] as Array[Vector3], "jamais entre la rue et le décor")
	assert_eq(camera_watch.curtain_at_cut.size(), 2, "une coupe à l'entrée, une à la sortie")
	for opacity: float in camera_watch.curtain_at_cut:
		assert_gt(opacity, 0.85, "le rideau est opaque quand la caméra change de plan (l'échantillon suit la coupe d'une image)")
	assert_almost_eq(curtain.modulate.a, 0.0, 0.01, "le rideau est ouvert une fois revenu dans la rue")


func test_leaving_the_delivery_brings_the_camera_back_to_the_door() -> void:
	var house: String = await _arrive_at_first_house()
	var place: PlaceSet = round_scene.place_set()
	var camera: GuidedCamera = round_scene.postman().get_parent().get_node("Camera") as GuidedCamera
	await wait_physics_frames(60)
	await _fail_everything(round_scene.exercise)
	await wait_physics_frames(120)
	assert_false(camera.in_set(), "la caméra est sortie du décor")
	assert_null(round_scene.place_set(), "le décor est retiré")
	assert_false(is_instance_valid(place) and place.is_inside_tree(), "le décor est libéré")
	var door: Vector3 = round_scene.door_of(house)
	assert_lt(Vector2(camera.global_position.x - door.x, 0).length(), 6.0, "la caméra regarde de nouveau la porte")
	assert_eq(round_scene.phase, RoundScene.Phase.WALK, "la tournée continue")


func test_each_house_has_a_placeholder_set_with_camera_spot_and_frame() -> void:
	for house: String in SessionDirector.HOUSES:
		var scene: PackedScene = PlaceSets.scene_for(house)
		assert_not_null(scene, "un décor provisoire pour %s" % house)
		var place: PlaceSet = autofree(scene.instantiate()) as PlaceSet
		add_child(place)
		assert_not_null(place.get_node_or_null("Shot"), "un plan de caméra")
		assert_gt(place.exercise_frame.size.x * place.exercise_frame.size.y, 0.0, "un cadre pour l'exercice")
		assert_not_null(place.get_node_or_null("Floor"), "des formes simples")
	assert_null(PlaceSets.scene_for("PostOffice"), "le bureau de poste n'a pas de décor")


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
	postman.global_position = Vector3(AudioMix.RIVER_X, 0, 3)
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
	assert_eq(round_scene.riddle_text(), str(first["riddle"]), "la devinette de la première carte")
	assert_eq(round_scene.hidden_postcard_id(), str(first["id"]), "la carte est posée dans le village")
	round_scene.postman().global_position = _hide_place(first)
	await wait_physics_frames(3)
	assert_true(state.postcards_found.has(str(first["id"])), "la trouvaille est notée")
	assert_true(spoken.has(str(first["text"])), "la phrase de la carte est dite")
	assert_eq(round_scene.bubble_text(), "", "la bulle se tait quand la devinette suivante paraît")
	assert_eq(round_scene.postcard_reveal().found_id, str(first["id"]), "la carte se retourne en grand")
	assert_eq(round_scene.riddle_text(), str((cards[1] as Dictionary)["riddle"]), "la devinette suivante")
	assert_eq(round_scene.hidden_postcard_id(), str((cards[1] as Dictionary)["id"]))


func test_free_play_with_every_postcard_found_shows_no_riddle_and_places_nothing() -> void:
	for card: Variant in state.postcards():
		state.postcards_found.append(str((card as Dictionary)["id"]))
	await _reach_free()
	assert_eq(round_scene.phase, RoundScene.Phase.FREE)
	assert_eq(round_scene.riddle_text(), "")
	assert_eq(round_scene.hidden_postcard_id(), "")


func test_finding_the_last_postcard_removes_the_riddle() -> void:
	var cards: Array = state.postcards()
	for card: Variant in cards.slice(0, cards.size() - 1):
		state.postcards_found.append(str((card as Dictionary)["id"]))
	await _reach_free()
	var last: Dictionary = cards[cards.size() - 1]
	assert_eq(round_scene.riddle_text(), str(last["riddle"]))
	round_scene.postman().global_position = _hide_place(last)
	await wait_physics_frames(3)
	assert_eq(state.next_postcard(), {} as Dictionary)
	assert_eq(round_scene.riddle_text(), "")
	assert_eq(round_scene.hidden_postcard_id(), "")


func test_free_time_shows_one_bubble_at_a_time_beside_the_postman() -> void:
	await _reach_free()
	assert_ne(round_scene.riddle_text(), "", "la devinette seule au départ")
	round_scene.call(&"_say", "Ronron !")
	await wait_physics_frames(2)
	assert_eq(round_scene.bubble_text(), "Ronron !", "une bulle parle")
	assert_eq(round_scene.riddle_text(), "", "la devinette s'efface pendant ce temps")
	var bubble: Control = round_scene.get_node("%Bubble") as Control
	var screen: Vector2 = round_scene.get_viewport().get_visible_rect().size
	assert_true(bubble.top_level, "la bulle est posée librement, pas dans la pile du haut")
	assert_true(Rect2(Vector2.ZERO, screen).encloses(Rect2(bubble.position, bubble.get_combined_minimum_size())), "dans l'écran")
	bubble.visible = false
	await wait_physics_frames(2)
	assert_ne(round_scene.riddle_text(), "", "la devinette revient quand la bulle se tait")


func test_no_empty_instruction_label_before_any_instruction() -> void:
	var label: Control = round_scene.get_node("%Instruction")
	assert_false(label.visible, "pas de pastille blanche vide sans consigne")


func test_instruction_label_shows_when_text_and_hides_when_empty() -> void:
	var label: Control = round_scene.get_node("%Instruction")
	round_scene.call(&"_show_instruction", "Va au bureau de poste.")
	assert_true(label.visible)
	assert_eq(round_scene.instruction_text(), "Va au bureau de poste.")
	round_scene.call(&"_show_instruction", "")
	assert_false(label.visible)
