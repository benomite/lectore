extends GutTest

const SCENE: PackedScene = preload("res://scenes/main/round.tscn")
const DIRECTOR := preload("res://scripts/core/session_director.gd")
const WORD_BANK := preload("res://scripts/core/word_bank.gd")
const PROGRESS := preload("res://scripts/core/progress.gd")
const GAME_STATE := preload("res://scripts/core/game_state.gd")
const FRAME: float = 1.0 / 60.0

var round_scene: RoundScene
var save_dir: String = ""
var sound: Node


func before_each() -> void:
	save_dir = ProjectSettings.globalize_path("res://.godot/test_saves/pompon_%d" % Time.get_ticks_usec())
	var bank: Node = autofree(WORD_BANK.new())
	bank.load_file("res://tests/fixtures/week_ce2.json")
	var progress: Node = autofree(PROGRESS.new())
	var state: Node = autofree(GAME_STATE.new())
	state.save_dir = save_dir
	state.progress = progress
	var director: Node = autofree(DIRECTOR.new())
	director.word_bank = bank
	director.progress = progress
	director.game_state = state
	round_scene = SCENE.instantiate() as RoundScene
	round_scene.autostart = false
	round_scene.fade_seconds = 0.0
	round_scene.director = director
	round_scene.speaker = func(_text: String) -> void: pass
	round_scene.wait_for_speech = false
	add_child_autofree(round_scene)
	await wait_physics_frames(2)
	sound = get_node("/root/Sound")
	sound.played.clear()


func after_each() -> void:
	if not DirAccess.dir_exists_absolute(save_dir):
		return
	for f: String in DirAccess.get_files_at(save_dir):
		DirAccess.remove_absolute(save_dir.path_join(f))
	DirAccess.remove_absolute(save_dir)


func _ground_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _go_to(place: String) -> void:
	round_scene.postman().global_position = round_scene.door_of(place) + Vector3(0, 0, 0.6)
	await wait_physics_frames(3)


## Le facteur est téléporté : laisser à Pompon le temps de trotter jusqu'au but, puis une seconde pour s'asseoir.
func _wait_for_pompon_to_trot_to(goal: Vector3) -> void:
	var trip_s: float = _ground_distance(round_scene.pompon().global_position, goal) / Pompon.TROT_SPEED
	await wait_physics_frames(ceili(trip_s * 60.0) + 60)


func _let_pompon_live(seconds: float) -> void:
	round_scene.set_physics_process(false)
	for step: int in ceili(seconds / FRAME):
		round_scene.pompon()._process(FRAME)
		round_scene.pompon().live_beside(round_scene.postman().global_position, FRAME)
	await wait_physics_frames(1)


func _bring_him_along() -> void:
	round_scene.pompon()._company_left = Pompon.COMPANY_SECONDS


func _press_interact() -> void:
	var event := InputEventAction.new()
	event.action = &"interact"
	event.pressed = true
	round_scene._unhandled_input(event)


func _play_first_delivery(correct: bool) -> void:
	round_scene.start(5)
	assert_eq(round_scene.phase, RoundScene.Phase.WALK, "la tournée commence par le trajet : le facteur part")
	await _go_to(round_scene.target)
	assert_eq(round_scene.phase, RoundScene.Phase.EXERCISE)
	await _wait_for_pompon_to_trot_to(round_scene.door_of(round_scene.target))
	sound.played.clear()
	for id: String in round_scene.exercise.request.item_ids():
		if not correct:
			await round_scene.exercise.answer(id, false)
		await round_scene.exercise.answer(id, true)
	await wait_process_frames(3)


func test_pompon_waits_at_the_post_office_at_the_start_of_a_round() -> void:
	var pompon: Pompon = round_scene.pompon()
	round_scene.start(5)
	assert_true(pompon.is_inside_tree() and pompon.visible)
	assert_lt(_ground_distance(pompon.global_position, round_scene.door_of("PostOffice")), 3.5, "au bureau de poste")
	assert_false(pompon.trotting, "il attend")
	assert_eq(pompon.character().pose, &"stand")


func test_he_lives_his_own_life_and_lets_the_postman_go() -> void:
	var pompon: Pompon = round_scene.pompon()
	var home: Vector3 = pompon.global_position
	round_scene.start(5)
	round_scene.postman().global_position += Vector3(12, 0, 6)
	await _let_pompon_live(40.0)
	assert_false(pompon.is_keeping_company())
	assert_lt(_ground_distance(pompon.global_position, home), Pompon.STROLL_RADIUS + 0.2, "il flâne près de chez lui")


func test_he_strolls_a_little_between_two_naps() -> void:
	var pompon: Pompon = round_scene.pompon()
	var before: Vector3 = pompon.global_position
	var furthest: float = 0.0
	for minute_part: int in 12:
		await _let_pompon_live(5.0)
		furthest = maxf(furthest, _ground_distance(pompon.global_position, before))
	assert_gt(furthest, 0.5)


func test_stroked_he_keeps_the_postman_company_for_a_while_then_goes_back_to_his_life() -> void:
	var pompon: Pompon = round_scene.pompon()
	var postman: Postman = round_scene.postman()
	round_scene._set_phase(RoundScene.Phase.FREE)
	postman.controlled = false
	postman.global_position = pompon.global_position + Vector3(1.0, 0, 0)
	pompon.purr()
	await _let_pompon_live(Pompon.CUDDLE_SECONDS + 0.5)
	assert_true(pompon.is_keeping_company())
	postman.global_position += Vector3(4, 0, 4)
	await _let_pompon_live(5.0)
	assert_between(_ground_distance(pompon.global_position, postman.global_position), Pompon.FOLLOW_DISTANCE - 0.5, Pompon.FOLLOW_DISTANCE + Pompon.STOP_SLACK + 0.1, "quelques pas derrière, jamais dessus")
	await _let_pompon_live(Pompon.COMPANY_SECONDS)
	assert_false(pompon.is_keeping_company())
	postman.global_position += Vector3(-3, 0, 8)
	await _let_pompon_live(3.0)
	assert_gt(_ground_distance(pompon.global_position, postman.global_position), Pompon.FOLLOW_DISTANCE + 1.0, "il ne le suit plus")


func test_he_never_follows_into_the_water() -> void:
	var pompon: Pompon = round_scene.pompon()
	pompon.global_position = VillageRelief.on_walkway(Vector3(33.6, 0, 7.0))
	pompon.purr()
	pompon._cuddle_left = 0.01
	for step: int in 300:
		pompon.trot_toward(Vector3(40.0, 0, 7.0), 0.5, FRAME)
	assert_gt(VillagePlan.distance_to_water(Vector2(pompon.global_position.x, pompon.global_position.z)), 0.0)


func test_a_successful_delivery_makes_him_purr_only_when_he_came_along() -> void:
	await _play_first_delivery(true)
	assert_eq(sound.played.count(&"purr"), 0, "resté chez lui, il ne ronronne pas de loin")


func test_when_he_came_along_a_successful_delivery_makes_him_purr_and_rub_against_the_postman() -> void:
	var pompon: Pompon = round_scene.pompon()
	_bring_him_along()
	await _play_first_delivery(true)
	assert_eq(sound.played.count(&"purr"), 1, "un ronron doux")
	assert_true(pompon.is_purring())
	assert_true(pompon.cuddle().cuddling, "il fait le dos rond")
	await wait_physics_frames(60)
	assert_lt(_ground_distance(pompon.global_position, round_scene.postman().global_position), Pompon.RUB_RADIUS + Pompon.STOP_SLACK + 0.1, "il vient se frotter au facteur")


func test_after_a_mistake_he_tilts_his_head_and_never_mocks() -> void:
	var pompon: Pompon = round_scene.pompon()
	_bring_him_along()
	round_scene.start(5)
	await _go_to(round_scene.target)
	round_scene.exercise.item_missed.emit("any")
	assert_true(pompon.tilted, "il penche la tête")
	assert_eq(sound.played.count(&"purr"), 0, "pas de ronron pour une erreur")
	assert_false(pompon.is_purring())


func test_the_head_tilt_wears_off_once_he_has_purred() -> void:
	var pompon: Pompon = round_scene.pompon()
	_bring_him_along()
	await _play_first_delivery(false)
	assert_true(pompon.tilted, "après des erreurs, la tête penchée en revenant au village")
	await wait_physics_frames(ceili(Pompon.CUDDLE_SECONDS * 60.0) + 10)
	assert_false(pompon.tilted, "puis il redresse la tête")


func test_in_free_time_the_action_button_near_him_makes_him_purr() -> void:
	var pompon: Pompon = round_scene.pompon()
	round_scene.start(5)
	round_scene._set_phase(RoundScene.Phase.FREE)
	round_scene.postman().controlled = true
	round_scene.postman().global_position = pompon.global_position + Vector3(1.0, 0, 0)
	_press_interact()
	assert_eq(sound.played.count(&"purr"), 1)
	assert_true(pompon.is_purring())
	assert_eq(round_scene.phase, RoundScene.Phase.FREE, "rien d'autre ne change")
	assert_true(round_scene.postman().controlled, "le facteur garde la main")


func test_far_from_him_the_action_button_does_nothing() -> void:
	var pompon: Pompon = round_scene.pompon()
	round_scene.start(5)
	round_scene._set_phase(RoundScene.Phase.FREE)
	round_scene.postman().global_position = pompon.global_position + Vector3(Pompon.NEAR_RADIUS + 3.0, 0, 0)
	_press_interact()
	assert_eq(sound.played.count(&"purr"), 0)


func test_the_purr_is_soft_slow_and_never_mocking() -> void:
	var purr: AudioStreamWAV = SoundSynth.sfx(&"purr")
	var wrong: AudioStreamWAV = SoundSynth.sfx(&"wrong")
	assert_not_null(purr)
	var peak: int = 0
	var crossings: int = 0
	var previous: int = 0
	for i: int in range(0, purr.data.size(), 2):
		var v: int = purr.data.decode_s16(i)
		peak = maxi(peak, absi(v))
		if previous < 0 and v >= 0:
			crossings += 1
		previous = v
	var seconds: float = float(purr.data.size() / 2) / purr.mix_rate
	assert_lt(peak / 32767.0, 0.5, "doux")
	assert_gt(peak / 32767.0, 0.2, "on l'entend")
	assert_lt(float(crossings) / seconds, 200.0, "grave : un ronron, pas un cri")
	assert_lt(seconds, 1.5)
	assert_ne(purr.data, wrong.data)
