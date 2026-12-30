extends GutTest
## #176 : une tournée entière sur la place habillée, jouée à la manette seule. Les trajets se font au stick
## gauche (de vrais événements de manette, lus par les actions `move_*`), jamais en posant le facteur ; à chaque
## pas le facteur reste dans le cadre sûr de la caméra guidée. Les exercices se jouent par leur interface :
## leur propre test les pilote déjà au stick et au bouton A (test_fix_label, test_syllable_typewriter…).
## Que chaque texte soit lu à voix haute est gardé par test_read_aloud.gd.

const SCENE: PackedScene = preload("res://scenes/main/round.tscn")
const DIRECTOR := preload("res://scripts/core/session_director.gd")
const WORD_BANK := preload("res://scripts/core/word_bank.gd")
const PROGRESS := preload("res://scripts/core/progress.gd")
const GAME_STATE := preload("res://scripts/core/game_state.gd")
const WEEK_PATH: String = "res://tests/fixtures/week_ce2.json"
const TIME_SCALE: float = 4.0
const MAX_ACTIONS: int = 60
const MAX_TRIP_FRAMES: int = 1200
## Comme un enfant devant un mur : s'il n'avance plus, il fait un pas de côté, puis repart vers la porte.
const STUCK_CHECK_FRAMES: int = 20
const STUCK_DISTANCE: float = 0.3
const DETOUR_FRAMES: int = 45
const PAD: int = 0

var round_scene: RoundScene
var director: Node
var state: Node
var camera: GuidedCamera
var save_dir: String = ""
var outside: Array[String] = []
var sticked_frames: int = 0
var ways: WalkingWays


func before_each() -> void:
	Engine.time_scale = TIME_SCALE
	save_dir = ProjectSettings.globalize_path("res://.godot/test_saves/pad_round_%d" % Time.get_ticks_usec())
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
	round_scene = SCENE.instantiate() as RoundScene
	round_scene.autostart = false
	round_scene.fade_seconds = 0.0
	round_scene.director = director
	round_scene.speaker = _mute
	round_scene.wait_for_speech = false
	round_scene.exercise_opened.connect(func(exercise: Exercise) -> void: exercise.set(&"speaker", _mute))
	add_child_autofree(round_scene)
	camera = round_scene.postman().get_parent().get_node("Camera") as GuidedCamera
	outside.clear()
	sticked_frames = 0
	await wait_physics_frames(3)
	var square: SquareDressing = round_scene.postman().get_parent() as SquareDressing
	ways = WalkingWays.new(square.get_world_3d(), round_scene.postman(), square.ground.is_water)


func after_each() -> void:
	Engine.time_scale = 1.0
	_stick(Vector2.ZERO)
	for action: StringName in InputMap.get_actions():
		Input.action_release(action)
	if not DirAccess.dir_exists_absolute(save_dir):
		return
	for f: String in DirAccess.get_files_at(save_dir):
		DirAccess.remove_absolute(save_dir.path_join(f))
	DirAccess.remove_absolute(save_dir)


func _mute(_text: String) -> void:
	pass


## Pousse le stick gauche de la manette 0 vers `value` (x : droite, y : bas).
func _stick(value: Vector2) -> void:
	for axis: JoyAxis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
		var event: InputEventJoypadMotion = InputEventJoypadMotion.new()
		event.device = PAD
		event.axis = axis
		event.axis_value = value.x if axis == JOY_AXIS_LEFT_X else value.y
		Input.parse_input_event(event)
	Input.flush_buffered_events()


## Le stick qui mène le facteur vers `goal` par les rues, comme un enfant qui les suit : l'inverse de `Postman.screen_to_ground` pour la caméra du moment.
func _stick_toward(goal: Vector3) -> Vector2:
	var to_goal: Vector3 = ways.heading(round_scene.postman().global_position, goal)
	var view: Basis = camera.global_basis
	var right: Vector3 = Vector3(view.x.x, 0.0, view.x.z).normalized()
	var back: Vector3 = Vector3(view.z.x, 0.0, view.z.z).normalized()
	return Vector2(to_goal.dot(right), to_goal.dot(back)).limit_length(1.0)


func _in_safe_frame(point: Vector3) -> bool:
	if camera.is_position_behind(point):
		return false
	var size: Vector2 = camera.get_viewport().get_visible_rect().size
	var screen: Vector2 = camera.unproject_position(point)
	var m: float = camera.safe_margin
	var eps: float = 1.0
	return screen.x >= size.x * m - eps and screen.x <= size.x * (1.0 - m) + eps \
		and screen.y >= size.y * m - eps and screen.y <= size.y * (1.0 - m) + eps


func _postman_in_frame() -> bool:
	var postman: Postman = round_scene.postman()
	return _in_safe_frame(postman.global_position + Vector3.UP * camera.feet_height) \
		and _in_safe_frame(postman.global_position + Vector3.UP * camera.head_height)


## Marche au stick jusqu'à la porte de `place` (la scène voit l'arrivée toute seule) ; rend faux s'il n'arrive pas.
func _walk_with_stick(place: String) -> bool:
	var goal: Vector3 = round_scene.door_of(place) + Vector3(0.0, 0.0, 0.6)
	var detour_frames: int = 0
	var detour: Vector2 = Vector2.ZERO
	var checkpoint: Vector3 = round_scene.postman().global_position
	for frame: int in MAX_TRIP_FRAMES:
		if round_scene.phase != RoundScene.Phase.WALK:
			_stick(Vector2.ZERO)
			return true
		var toward: Vector2 = _stick_toward(goal)
		if frame % STUCK_CHECK_FRAMES == 0:
			var here: Vector3 = round_scene.postman().global_position
			if detour_frames == 0 and here.distance_to(checkpoint) < STUCK_DISTANCE:
				detour = toward.orthogonal() if (frame / STUCK_CHECK_FRAMES) % 2 == 0 else -toward.orthogonal()
				detour_frames = DETOUR_FRAMES
			checkpoint = here
		if detour_frames > 0:
			detour_frames -= 1
			_stick(detour.normalized())
		else:
			_stick(toward)
		sticked_frames += 1
		await wait_physics_frames(1)
		# Arrivé : la caméra quitte le village pour le décor de la livraison (#157), le cadre sûr ne vaut plus.
		if round_scene.phase != RoundScene.Phase.WALK:
			continue
		# En sortant du décor la caméra rejoint le village à vitesse bornée : le cadre sûr revient une fois arrivée.
		if camera.rejoining():
			continue
		if not _postman_in_frame():
			outside.append("%s @ %s" % [place, round_scene.postman().global_position])
	_stick(Vector2.ZERO)
	return false


func _fail_everything(exercise: Exercise) -> void:
	for id: String in exercise.request.item_ids():
		for attempt in RetryFlow.DEFAULT_MAX_ATTEMPTS:
			await exercise.answer(id, false)
		await exercise.confirm_answer(id)
	await wait_process_frames(3)


func test_a_whole_round_on_the_square_is_walked_with_the_stick_and_keeps_the_postman_in_frame() -> void:
	round_scene.start(5)
	var walked: Array[String] = []
	for action in MAX_ACTIONS:
		match round_scene.phase:
			RoundScene.Phase.WALK:
				var place: String = round_scene.target
				var arrived: bool = await _walk_with_stick(place)
				assert_true(arrived, "le facteur arrive à %s au stick (bloqué en %s)" % [place, round_scene.postman().global_position])
				if not arrived:
					break
				walked.append(place)
			RoundScene.Phase.EXERCISE:
				await _fail_everything(round_scene.exercise)
			RoundScene.Phase.RETURN:
				break
	assert_eq(round_scene.phase, RoundScene.Phase.RETURN, "la tournée arrive au retour, sans autre commande que le stick")
	assert_gt(sticked_frames, 60, "le facteur a vraiment marché au stick")
	assert_gte(walked.size(), 3, "au moins les trois maisons à rejoindre")
	assert_eq(outside, [] as Array[String], "le facteur reste dans le cadre sûr à chaque pas de la tournée")
	var screen: RoundReturn = round_scene.return_screen()
	screen.min_show_s = 0.0
	while screen.visible:
		screen.close()
	assert_eq(round_scene.phase, RoundScene.Phase.FREE, "puis le temps libre")


func test_the_pad_buttons_do_what_the_round_needs() -> void:
	var press: InputEventJoypadButton = InputEventJoypadButton.new()
	press.device = PAD
	press.button_index = JOY_BUTTON_A
	press.pressed = true
	assert_true(InputMap.event_is_action(press, &"interact"), "le bouton A ouvre, valide et ferme le retour")
	press.button_index = JOY_BUTTON_Y
	assert_true(InputMap.event_is_action(press, &"read_aloud"), "le bouton Y relit")
