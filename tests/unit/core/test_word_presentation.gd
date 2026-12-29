extends GutTest
## #344 : la première fois qu'un mot de la semaine paraît, il est présenté (image peinte quand la fiche en a une,
## mot en syllabes, phrase du village, astuce d'orthographe), dit à voix haute. Tout vient de la fiche du mot
## dans la liste hebdo ; un mot sans image a sa phrase et son astuce ; un mot déjà présenté ne l'est plus.

const SCENE: PackedScene = preload("res://scenes/main/round.tscn")
const DIRECTOR := preload("res://scripts/core/session_director.gd")
const WORD_BANK := preload("res://scripts/core/word_bank.gd")
const PROGRESS := preload("res://scripts/core/progress.gd")
const GAME_STATE := preload("res://scripts/core/game_state.gd")
const WEEK_PATH: String = "res://tests/fixtures/week_ce2.json"
const PICTURE: String = "res://assets/art/objets/fete_lanterne_v1.png"
const MEANING: String = "Papi Gaston met son chapeau pour aller au jardin."
const TIP: String = "Un chapeau sur le a, et eau à la fin."

var director: Node
var round_scene: RoundScene
var save_dir: String = ""


func before_each() -> void:
	save_dir = ProjectSettings.globalize_path("res://.godot/test_saves/presentation_%d" % Time.get_ticks_usec())
	var bank: Node = autofree(WORD_BANK.new())
	assert_true(bank.load_file(WEEK_PATH))
	for word: Dictionary in bank.words:
		word["meaning"] = MEANING
		word["tip"] = TIP
	var progress: Node = autofree(PROGRESS.new())
	var state: Node = autofree(GAME_STATE.new())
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


func _mute(_text: String) -> void:
	pass


func _open_round() -> void:
	round_scene = SCENE.instantiate() as RoundScene
	round_scene.autostart = false
	round_scene.fade_seconds = 0.0
	round_scene.director = director
	round_scene.speaker = _mute
	round_scene.wait_for_speech = false
	round_scene.exercise_opened.connect(func(exercise: Exercise) -> void: exercise.set(&"speaker", _mute))
	add_child_autofree(round_scene)
	await wait_physics_frames(2)


func _word(id: String, extra: Dictionary) -> Dictionary:
	var word: Dictionary = {"id": id, "text": id, "syllables": [id]}
	word.merge(extra)
	return word


func test_a_card_has_the_word_its_sentence_and_its_tip() -> void:
	var presentation: Dictionary = WordPresentation.of({"id": "gateau", "text": "gâteau", "display": "le gâteau", "syllables": ["gâ", "teau"], "meaning": MEANING, "tip": TIP, "picture": "gateau.png"})
	assert_eq(presentation["word"], "le gâteau")
	assert_eq(presentation["syllables"], PackedStringArray(["gâ", "teau"]))
	assert_eq(presentation["meaning"], MEANING)
	assert_eq(presentation["tip"], TIP)
	assert_eq(WordPresentation.spoken(presentation), "le gâteau. %s %s" % [MEANING, TIP])


func test_a_word_without_picture_still_has_its_sentence_and_tip_and_one_without_both_has_no_card() -> void:
	var no_picture: Dictionary = WordPresentation.of(_word("cheval", {"meaning": MEANING, "tip": TIP}))
	assert_false(no_picture.is_empty())
	assert_null(WordPresentation.picture_of(no_picture))
	assert_true(WordPresentation.of(_word("lapin", {"tip": TIP})).has("tip"))
	assert_true(WordPresentation.of(_word("jardin", {})).is_empty())
	assert_null(WordPresentation.picture_of({"picture": "n_existe_pas.png"}))


func test_only_week_words_not_shown_yet_are_due_once_each() -> void:
	var week: Array = [_word("chapeau", {"meaning": MEANING}), _word("gateau", {"tip": TIP}), _word("cheval", {})]
	var due: Array[Dictionary] = WordPresentation.due(["chapeau", "gateau", "gateau", "cheval", "a_est"], week, [])
	assert_eq(due.map(func(p: Dictionary) -> String: return p["id"]), ["chapeau", "gateau"])
	assert_eq(WordPresentation.due(["chapeau", "gateau"], week, ["chapeau"]).size(), 1)
	assert_true(WordPresentation.due(["chapeau", "gateau"], week, ["chapeau", "gateau"]).is_empty())


func test_the_director_presents_each_word_once_in_the_week() -> void:
	director.start_round(7)
	var step: Dictionary = director.current_step()
	var asked: PackedStringArray = (step["request"] as ExerciseRequest).item_ids()
	var first: Array[Dictionary] = director.presentations_due(step)
	assert_eq(first.map(func(p: Dictionary) -> String: return p["id"]), Array(asked))
	assert_true(director.presentations_due(step).is_empty())
	director.start_round(7)
	assert_eq(director.presentations_due(director.current_step()).size(), asked.size())


func test_a_word_played_earlier_in_the_week_is_not_presented_again() -> void:
	director.start_round(7)
	var step: Dictionary = director.current_step()
	var results: Array[ExerciseResult] = []
	for id: String in (step["request"] as ExerciseRequest).item_ids():
		var result := ExerciseResult.new()
		result.item_id = id
		result.success = true
		results.append(result)
	director.complete_step(results)
	assert_true(director.presentations_due(step).is_empty())


func test_the_round_shows_the_card_before_the_exercise_and_the_child_closes_it() -> void:
	for word: Dictionary in director.word_bank.words:
		word["picture"] = PICTURE
	await _open_round()
	round_scene.start(7)
	var card: WordPresentationCard = round_scene.word_presentation()
	card.min_show_s = 0.0
	round_scene.postman().global_position = round_scene.door_of(round_scene.target) + Vector3(0, 0, 0.6)
	await wait_physics_frames(3)
	assert_true(card.visible, "le mot est présenté avant l'exercice")
	assert_null(round_scene.exercise.get_parent(), "l'exercice attend la fin de la présentation")
	assert_eq(card.meaning_text(), MEANING)
	assert_eq(card.tip_text(), TIP)
	assert_gt(card.syllables_shown().size(), 0)
	assert_true(card.picture_visible())
	var presented: int = 0
	while card.visible:
		presented += 1
		card.close()
		await wait_physics_frames(3)
	assert_eq(presented, (round_scene.exercise.request.item_ids() as PackedStringArray).size(), "un mot, une carte")
	assert_not_null(round_scene.exercise.get_parent(), "l'exercice s'ouvre une fois les cartes fermées")


func test_a_card_without_picture_shows_the_sentence_and_the_tip() -> void:
	var card := WordPresentationCard.new()
	add_child_autofree(card)
	card.show_word(WordPresentation.of(_word("cheval", {"meaning": MEANING, "tip": TIP})), "Continuer")
	assert_false(card.picture_visible())
	assert_eq(card.meaning_text(), MEANING)
	assert_eq(card.tip_text(), TIP)


func test_every_painted_word_of_the_example_weeks_has_its_picture_and_the_card_shows_it() -> void:
	var painted: int = 0
	for path: String in ["res://data/week_sample.json", "res://data/wordlists/exemple/semaine-exemple.json"]:
		var week: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
		for word: Dictionary in week["words"]:
			if not word.has("picture"):
				continue
			painted += 1
			var presentation: Dictionary = WordPresentation.of(word)
			assert_not_null(WordPresentation.picture_of(presentation), "%s : l'image de %s existe" % [path, word["id"]])
			var card := WordPresentationCard.new()
			add_child_autofree(card)
			card.show_word(presentation, "Continuer")
			assert_true(card.picture_visible(), "%s : la carte montre l'image de %s" % [path, word["id"]])
	assert_eq(painted, 12)


func test_the_card_always_sits_in_the_same_place_clear_of_the_inhabitant() -> void:
	await _open_round()
	var card: WordPresentationCard = round_scene.word_presentation()
	card.show_word(WordPresentation.of({"id": "gateau", "text": "gâteau", "syllables": ["gâ", "teau"], "meaning": MEANING, "tip": TIP}), "Continuer")
	await wait_process_frames(2)
	var first: Rect2 = card.card_rect()
	card.show_word(WordPresentation.of({"id": "il_faut", "text": "il faut", "syllables": ["il", "faut"], "tip": TIP}), "Continuer")
	await wait_process_frames(2)
	assert_eq(card.card_rect(), first, "la carte ne bouge pas d'un mot à l'autre")
	assert_almost_eq(first.end, card.get_viewport_rect().size, Vector2.ONE, "la carte remplit la page au lieu de se tasser dans le coin")
	var portrait: Rect2 = Rect2(Vector2.ZERO, Vector2(InhabitantCard.PORTRAIT_ZONE_WIDTH, card.get_viewport_rect().size.y))
	assert_false(first.intersects(portrait), "la carte ne recouvre jamais le portrait")
	assert_false((card.get_node("Backdrop") as Control).get_global_rect().intersects(portrait), "ni son fond")
