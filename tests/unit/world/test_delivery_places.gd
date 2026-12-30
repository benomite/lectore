extends GutTest
## Dans une vraie tournée, chaque livraison se joue devant la vraie maison du village, et l'exercice tient dans
## son cadre, à côté de l'habitant et du facteur debout devant la porte (#260).

const SCENE: PackedScene = preload("res://scenes/main/round.tscn")
const DIRECTOR := preload("res://scripts/core/session_director.gd")
const WORD_BANK := preload("res://scripts/core/word_bank.gd")
const PROGRESS := preload("res://scripts/core/progress.gd")
const GAME_STATE := preload("res://scripts/core/game_state.gd")
const WEEK_PATH: String = "res://tests/fixtures/week_ce2.json"
const MAX_ACTIONS: int = 60
## Images de physique pour que la caméra glisse jusqu'au plan du décor et que l'exercice se mette en page.
const SETTLE_FRAMES: int = 120

var round_scene: RoundScene
var director: Node
var save_dir: String = ""


func before_each() -> void:
	save_dir = ProjectSettings.globalize_path("res://.godot/test_saves/places_%d" % Time.get_ticks_usec())
	var bank: Node = autofree(WORD_BANK.new())
	bank.load_file(WEEK_PATH)
	var progress: Node = autofree(PROGRESS.new())
	var state: Node = autofree(GAME_STATE.new())
	state.save_dir = save_dir
	state.progress = progress
	director = autofree(DIRECTOR.new())
	director.word_bank = bank
	director.progress = progress
	director.game_state = state
	round_scene = SCENE.instantiate() as RoundScene
	round_scene.autostart = false
	round_scene.fade_seconds = 0.0
	round_scene.director = director
	round_scene.speaker = _mute
	round_scene.wait_for_speech = false
	round_scene.exercise_opened.connect(func(exercise: Exercise) -> void: exercise.set(&"speaker", _mute))
	add_child_autofree(round_scene)
	await wait_physics_frames(2)


func after_each() -> void:
	if not DirAccess.dir_exists_absolute(save_dir):
		return
	for f: String in DirAccess.get_files_at(save_dir):
		DirAccess.remove_absolute(save_dir.path_join(f))
	DirAccess.remove_absolute(save_dir)


func _mute(_text: String) -> void:
	pass


func _camera() -> GuidedCamera:
	return round_scene.postman().get_parent().get_node("Camera") as GuidedCamera


## Joue la tournée en ratant tout ; à chaque livraison dans un décor, `check` reçoit le décor une fois la
## caméra posée sur son plan. Rend le nombre de décors vus.
func _play_round(seed: int, check: Callable) -> int:
	round_scene.start(seed)
	var seen: int = 0
	for action in MAX_ACTIONS:
		match round_scene.phase:
			RoundScene.Phase.WALK:
				round_scene.postman().global_position = round_scene.door_of(round_scene.target) + Vector3(0, 0, 0.6)
				await wait_physics_frames(3)
			RoundScene.Phase.EXERCISE:
				var exercise: Exercise = round_scene.exercise
				if round_scene.doorstep() != null:
					await wait_physics_frames(SETTLE_FRAMES)
					await check.call(round_scene.doorstep())
					seen += 1
				for id: String in exercise.request.item_ids():
					for attempt in RetryFlow.DEFAULT_MAX_ATTEMPTS:
						await exercise.answer(id, false)
					await exercise.confirm_answer(id)
				await wait_process_frames(3)
			_:
				break
	return seen


func _check_the_house_is_in_view(doorstep: Doorstep) -> void:
	var camera: GuidedCamera = _camera()
	assert_lt(camera.global_position.distance_to(doorstep.shot().origin), 0.3, "la caméra est posée devant la porte")
	var house: Building = _world().find_child(str(director.current_step()["place"]), true, false) as Building
	assert_true(camera.is_position_in_frustum(house.door().global_position + Vector3.UP), "la vraie porte de %s est à l'écran" % house.name)
	assert_gt(camera.global_position.z, house.door().global_position.z, "vue de la rue")
	if doorstep.resident != null:
		var ground: Vector3 = VillageRelief.on_ground(doorstep.resident.global_position * Vector3(1.0, 0.0, 1.0))
		assert_almost_eq(doorstep.resident.global_position, ground, Vector3.ONE * 0.01, "%s : l'habitant a les pieds par terre" % house.name)


func _world() -> Node3D:
	return round_scene.postman().get_parent() as Node3D


func _check_the_exercise_sits_beside_the_inhabitant(doorstep: Doorstep) -> void:
	var screen: Vector2 = round_scene.get_viewport().get_visible_rect().size
	var frame: Rect2 = ExerciseFrame.frame_of(str(director.current_step()["kind"]), round_scene.exercise)
	var frame_px: Rect2 = Rect2(frame.position * screen, frame.size * screen).grow(1.0)
	var exercise: Exercise = round_scene.exercise
	var spilled: Array[String] = []
	for node: Node in exercise.find_children("*", "Control", true, false):
		var control: Control = node as Control
		var rect: Rect2 = control.get_global_rect()
		if control.is_visible_in_tree() and rect.has_area() and not frame_px.encloses(rect):
			spilled.append("%s %s" % [exercise.get_path_to(control), rect])
	assert_eq(spilled, [] as Array[String], "%s : l'exercice (%s) et son fond tiennent dans le cadre" % [doorstep.name, exercise.request.template_id])
	if str(director.current_step()["kind"]) == RoundBuilder.KIND_DELIVERY and not doorstep.is_a_stage:
		for actor: Node3D in [doorstep.resident, round_scene.postman()]:
			var head: Vector2 = _camera().unproject_position(actor.global_position + Vector3.UP * RoundScene.INHABITANT_HEIGHT)
			assert_between(head.x, 0.0, frame_px.position.x, "%s : %s se voit à gauche du cadre" % [doorstep.name, actor.name])
	var card: InhabitantCard = round_scene.inhabitant()
	if not card.visible:
		return
	var portrait: Rect2 = (card.get_node("Frame") as Control).get_global_rect()
	assert_true(Rect2(Vector2.ZERO, screen).encloses(portrait), "%s : l'habitant est à l'écran (%s)" % [doorstep.name, portrait])
	assert_lt(portrait.end.x, frame_px.position.x, "%s : l'habitant se voit à gauche du cadre" % doorstep.name)
	assert_gte(portrait.size.y, screen.y * 0.35, "%s : assez grand pour lire son visage" % doorstep.name)


func test_each_delivery_is_played_in_front_of_the_real_house() -> void:
	assert_eq(await _play_round(5, _check_the_house_is_in_view), 3, "les trois livraisons ont leur lieu")


## Une tournée où `template` est le seul gabarit de mot : il se joue dans les trois lieux (les livraisons
## de règle gardent leurs gabarits). Tous les gabarits de mot passent ainsi par un décor.
func _only_word_template(template: String) -> ExerciseRegistry:
	var registry := ExerciseRegistry.new()
	for id: String in ExerciseRegistry.TEMPLATES:
		var stages: PackedStringArray = PackedStringArray(ExerciseRegistry.TEMPLATES[id]["stages"])
		if id == template:
			stages = PackedStringArray(["hear", "recognize", "rebuild", "write"])
		elif not stages.has("rule"):
			continue
		registry.register(id, ExerciseRegistry.TEMPLATES[id]["path"], stages)
	return registry


func test_each_exercise_stays_in_its_frame_beside_the_inhabitant(template: String = use_parameters(
	["find_address", "fix_label", "odd_one_out", "tricky_part", "letter_stamps", "syllable_typewriter", "typewriter"]
)) -> void:
	director.registry = _only_word_template(template)
	var played: Array[String] = []
	var check: Callable = func(doorstep: Doorstep) -> void:
		played.append(round_scene.exercise.request.template_id)
		await _check_the_exercise_sits_beside_the_inhabitant(doorstep)
	assert_eq(await _play_round(5, check), 3, "trois livraisons, trois lieux")
	assert_has(played, template, "%s s'est joué dans un lieu" % template)


func test_the_dictated_letter_also_has_its_place() -> void:
	for seed: int in [1, 2]:
		director.start_round(seed)
		while director.current_step()["kind"] != RoundBuilder.KIND_RETURN:
			director.complete_step([])
		director.finish_round()
	var kinds: Array[String] = []
	var record: Callable = func(doorstep: Doorstep) -> void:
		kinds.append(str(director.current_step()["kind"]))
		await _check_the_house_is_in_view(doorstep)
		await _check_the_exercise_sits_beside_the_inhabitant(doorstep)
	assert_eq(await _play_round(3, record), 2, "la livraison de la règle puis la lettre dictée se jouent chacune dans un lieu")
	assert_eq(kinds, [RoundBuilder.KIND_DELIVERY, RoundBuilder.KIND_BIG] as Array[String], "la règle d'abord (#245), puis la grande livraison")
