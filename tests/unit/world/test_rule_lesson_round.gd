extends GutTest
## #340 : la tournée d'une semaine avec règle s'ouvre sur la leçon, avant le premier exercice : complète à la
## première tournée de la semaine, rappel de 2 ou 3 lignes ensuite. L'affiche du bureau de poste la rouvre à tout
## moment, et `open_lesson()` (le bouton d'une erreur) aussi. Une semaine sans règle n'a ni leçon ni affiche.

const SCENE: PackedScene = preload("res://scenes/main/round.tscn")
const DIRECTOR := preload("res://scripts/core/session_director.gd")
const WORD_BANK := preload("res://scripts/core/word_bank.gd")
const PROGRESS := preload("res://scripts/core/progress.gd")
const GAME_STATE := preload("res://scripts/core/game_state.gd")
const WEEK_PATH: String = "res://tests/fixtures/week_ce2.json"
const RULE_ID: String = "etre_avoir_present"
const POSTER_PATH: String = "Village/WorldView/World/PostOfficeSquare/PostOffice/LessonPoster"

var round_scene: RoundScene
var director: Node
var bank: Node
var state: Node
var spoken: Array[String] = []
var save_dir: String = ""


func before_each() -> void:
	spoken.clear()
	save_dir = ProjectSettings.globalize_path("res://.godot/test_saves/lesson_%d" % Time.get_ticks_usec())
	bank = autofree(WORD_BANK.new())
	bank.load_file(WEEK_PATH)
	var progress: Node = autofree(PROGRESS.new())
	state = autofree(GAME_STATE.new())
	state.save_dir = save_dir
	state.progress = progress
	director = autofree(DIRECTOR.new())
	director.word_bank = bank
	director.progress = progress
	director.game_state = state


func after_each() -> void:
	if not DirAccess.dir_exists_absolute(save_dir):
		return
	for f: String in DirAccess.get_files_at(save_dir):
		DirAccess.remove_absolute(save_dir.path_join(f))
	DirAccess.remove_absolute(save_dir)


func _open_scene() -> void:
	round_scene = SCENE.instantiate() as RoundScene
	round_scene.autostart = false
	round_scene.fade_seconds = 0.0
	round_scene.director = director
	round_scene.speaker = func(text: String) -> void: spoken.append(text)
	round_scene.wait_for_speech = false
	add_child_autofree(round_scene)
	await wait_physics_frames(2)


func _press_interact() -> void:
	var event := InputEventAction.new()
	event.action = &"interact"
	event.pressed = true
	round_scene._unhandled_input(event)


func _finish_a_round_of_the_week() -> void:
	director.start_round(3, "2026-12-28")
	director.finish_round()


func test_the_first_round_of_the_week_opens_with_the_full_lesson_before_the_first_exercise() -> void:
	bank.rule_id = RULE_ID
	await _open_scene()
	round_scene.start(5)
	assert_eq(round_scene.phase, RoundScene.Phase.LESSON, "la leçon passe avant tout exercice")
	assert_true(round_scene.lesson().is_open())
	assert_eq(round_scene.lesson().step_count(), 12)
	assert_eq(round_scene.lesson().heading_text(), "Le verbe être")
	assert_ne(round_scene.inhabitant().name_text(), "", "un habitant donne la leçon")
	assert_eq(spoken.back(), "je suis. Dans la boulangerie, je suis content.", "la première personne est dite")
	assert_eq(round_scene.target, "", "le facteur n'est pas encore parti")
	for i: int in 11:
		round_scene.lesson().advance()
		assert_eq(round_scene.phase, RoundScene.Phase.LESSON)
	round_scene.lesson().advance()
	assert_eq(round_scene.phase, RoundScene.Phase.WALK, "la leçon finie, le facteur part vers la première livraison")
	assert_eq(round_scene.target, str(director.current_step()["place"]))
	assert_null(round_scene.exercise)
	assert_eq(round_scene.inhabitant().name_text(), "", "la carte de l'habitant qui donnait la leçon se range")


func test_a_later_round_of_the_week_opens_with_the_reminder_only() -> void:
	bank.rule_id = RULE_ID
	_finish_a_round_of_the_week()
	await _open_scene()
	round_scene.start(6)
	assert_eq(round_scene.phase, RoundScene.Phase.LESSON)
	assert_eq(round_scene.lesson().step_count(), 1, "un seul écran de rappel")
	assert_between(round_scene.lesson().line_labels().size(), 2, 3)
	round_scene.lesson().advance()
	assert_eq(round_scene.phase, RoundScene.Phase.WALK, "le rappel dit, la première livraison commence")


func test_a_week_whose_rule_has_no_lesson_data_has_no_lesson_and_no_poster() -> void:
	assert_eq(bank.rule_id, "pluriel_s_x", "la semaine de test porte une règle sans leçon")
	await _open_scene()
	round_scene.start(5)
	assert_eq(round_scene.phase, RoundScene.Phase.WALK, "pas de leçon : la marche vers la première livraison commence aussitôt")
	assert_false(round_scene.open_lesson())
	assert_false((round_scene.get_node(POSTER_PATH) as Node3D).visible)


func test_the_poster_at_the_post_office_reopens_the_full_lesson_and_gives_the_walk_back() -> void:
	bank.rule_id = RULE_ID
	await _open_scene()
	round_scene.start(5)
	var poster: Node3D = round_scene.get_node(POSTER_PATH) as Node3D
	assert_true(poster.visible, "l'affiche est au bureau de poste")
	round_scene.postman().global_position = poster.global_position + Vector3(0, 0, 0.6)
	for i: int in 12:
		round_scene.lesson().advance()
	assert_eq(round_scene.phase, RoundScene.Phase.WALK, "le facteur n'est pas devant une porte : il marche")
	await wait_physics_frames(2)
	assert_true(round_scene.near_poster())
	assert_eq(round_scene.bubble_text(), round_scene.poster_line(), "devant l'affiche, une phrase dit de la lire")
	_press_interact()
	assert_eq(round_scene.phase, RoundScene.Phase.LESSON, "`interact` devant l'affiche rouvre la leçon")
	assert_eq(round_scene.lesson().step_count(), 12, "la leçon complète, pas le rappel")
	round_scene.lesson().close()
	assert_eq(round_scene.phase, RoundScene.Phase.WALK, "la tournée reprend où elle en était")
	assert_eq(round_scene.target, str(director.current_step()["place"]))
	assert_true(round_scene.postman().controlled)


func test_the_lesson_reopens_while_walking_and_in_free_time_through_open_lesson() -> void:
	bank.rule_id = RULE_ID
	await _open_scene()
	round_scene.start(5)
	round_scene.postman().global_position = (round_scene.get_node(POSTER_PATH) as Node3D).global_position
	round_scene.lesson().close()
	assert_eq(round_scene.phase, RoundScene.Phase.WALK)
	assert_true(round_scene.open_lesson(), "pendant la marche")
	assert_eq(round_scene.lesson().step_index(), 0, "toujours depuis la première ligne")
	round_scene.lesson().close()
	round_scene.phase = RoundScene.Phase.FREE
	assert_true(round_scene.open_lesson(), "en temps libre")
	round_scene.lesson().close()
	assert_eq(round_scene.phase, RoundScene.Phase.FREE)
