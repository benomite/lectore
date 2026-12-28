extends GutTest
## #71 : la lettre de la grande livraison se construit des mots de la semaine (aucune lettre écrite
## à la main), en phrases de 10 mots au plus, un blanc par mot ; la tournée du rôle `succeed`
## est une seule étape `big` (typewriter, tous les mots) puis le retour.

const WEEK_PATH: String = "res://tests/fixtures/week_ce2.json"
const LETTER_PATH: String = "res://data/letters/lettre.json"
const HOUSES: PackedStringArray = ["HouseA", "HouseB", "HouseC"]
const DAY: String = "2026-12-21"

var week: Dictionary
var letter: Dictionary


func before_each() -> void:
	week = JSON.parse_string(FileAccess.get_file_as_string(WEEK_PATH))
	letter = JSON.parse_string(FileAccess.get_file_as_string(LETTER_PATH))


func _word_ids(sentences: Array[Dictionary]) -> Array:
	return sentences.filter(func(s: Dictionary) -> bool: return s["word_id"] != "").map(func(s: Dictionary) -> String: return s["word_id"])


func test_one_blank_per_week_word_in_order() -> void:
	var sentences: Array[Dictionary] = LetterBuilder.sentences(letter, week["words"])
	var expected: Array = week["words"].map(func(w: Dictionary) -> String: return w["id"])
	assert_eq(_word_ids(sentences), expected, "tous les mots de la semaine, une fois chacun, dans l'ordre")


func test_every_sentence_has_at_most_ten_words_for_any_week_size() -> void:
	for count: int in [1, 2, 3, 10, 14]:
		var words: Array = []
		for i: int in count:
			words.append({"id": "mot%d" % i, "text": "mot%d" % i})
		for sentence: Dictionary in LetterBuilder.sentences(letter, words):
			assert_lte(LetterBuilder.word_count(sentence), LetterBuilder.MAX_WORDS_PER_SENTENCE, "%d mots : %s" % [count, sentence["template"]])


func test_a_two_word_item_still_fits_in_ten_words() -> void:
	var two_word_items: Array = []
	for i: int in LetterBuilder.MAX_SENTENCES:
		two_word_items.append({"id": "il_faut%d" % i, "text": "il faut"})
	for sentence: Dictionary in LetterBuilder.sentences(letter, two_word_items):
		assert_lte(LetterBuilder.render(sentence, "il faut").split(" ", false).size(), LetterBuilder.MAX_WORDS_PER_SENTENCE, sentence["template"])


func test_the_letter_changes_with_the_words_not_by_hand() -> void:
	var a: Array[Dictionary] = LetterBuilder.sentences(letter, [{"id": "un"}, {"id": "deux"}])
	var b: Array[Dictionary] = LetterBuilder.sentences(letter, week["words"])
	assert_eq(_word_ids(a), ["un", "deux"])
	assert_gt(b.size(), a.size())


func test_the_example_week_reads_as_a_letter_where_each_word_belongs_to_its_sentence() -> void:
	var example: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/wordlists/exemple/semaine-exemple.json"))
	var sentences: Array[Dictionary] = LetterBuilder.sentences(letter, example["words"])
	var written: PackedStringArray = []
	for i: int in sentences.size():
		var sentence: String = LetterBuilder.render(sentences[i], str(example["words"][i]["text"]))
		assert_false(sentence.contains(":"), "le mot n'est pas cité après deux-points : %s" % sentence)
		assert_true(sentence.ends_with(".") or sentence.ends_with("!"), sentence)
		written.append(sentence)
	assert_true(written[0].begins_with("Cher facteur"), "la lettre s'ouvre sur une adresse au facteur")
	assert_true(written[-1].begins_with("Merci"), "la lettre se clôt sur un remerciement")
	assert_true(written[-1].contains("l'expression il faut"), "un mot de plusieurs mots est une expression : %s" % written[-1])
	assert_true(written[0].contains("le mot chapeau"), written[0])


func test_each_kind_of_word_has_its_own_complete_set_of_sentences() -> void:
	for kind: String in [LetterBuilder.KIND_WORD, LetterBuilder.KIND_PHRASE]:
		var templates: Dictionary = letter[kind]
		assert_gte((templates["frames"] as Array).size(), 3, kind)
		for template: String in [templates["first"], templates["last"]] + templates["frames"]:
			assert_true(template.contains(LetterBuilder.PLACEHOLDER), template)


func test_render_puts_the_word_in_the_blank() -> void:
	var sentence: Dictionary = {"template": "Écris aussi {word}.", "word_id": "x"}
	assert_eq(LetterBuilder.render(sentence, "chapeau"), "Écris aussi chapeau.")


func test_big_delivery_round_is_one_typewriter_step_with_every_word_then_return() -> void:
	var registry := ExerciseRegistry.create_default()
	var plan: SessionPlan = SessionPlanner.make_plan(3, "succeed", week["words"], {}, registry, DAY, week["rule_id"])
	var steps: Array[Dictionary] = RoundBuilder.steps(plan, week["words"], {}, HOUSES, [], letter)
	assert_eq(steps.map(func(s: Dictionary) -> String: return s["kind"]), ["big", "return"])
	var request: ExerciseRequest = steps[0]["request"]
	assert_eq(steps[0]["template"], "typewriter")
	assert_eq(request.template_id, "typewriter")
	assert_eq(request.item_ids().size(), LetterBuilder.MAX_SENTENCES, "une lettre courte : quelques mots de la semaine")
	assert_eq(_word_ids(request.context["letter"]).size(), LetterBuilder.MAX_SENTENCES, "la lettre porte un mot par phrase")
	assert_between(request.context["letter"].size(), 4, 6, "4 à 6 phrases")
	assert_true(registry.has(steps[0]["template"]), "le gabarit existe")
	assert_gt(RoundBuilder.estimate_seconds(steps), 0)


func test_the_big_delivery_goes_beyond_the_square_when_the_village_has_places_there() -> void:
	var registry := ExerciseRegistry.create_default()
	var village: PackedStringArray = ["HouseA", "HouseB", "HouseC", "HouseD", "HouseE", "HouseF"]
	for seed: int in 20:
		var plan: SessionPlan = SessionPlanner.make_plan(seed, "succeed", week["words"], {}, registry, DAY, week["rule_id"])
		var steps: Array[Dictionary] = RoundBuilder.steps(plan, week["words"], {}, village, [], letter)
		var places: Array = steps.filter(func(s: Dictionary) -> bool: return s["kind"] != "return").map(func(s: Dictionary) -> String: return s["place"])
		assert_true(places.any(func(place: String) -> bool: return RoundBuilder.BEYOND_THE_SQUARE.has(place)), "graine %d : %s" % [seed, places])


func test_without_letter_data_the_big_round_falls_back_to_a_normal_round() -> void:
	var registry := ExerciseRegistry.create_default()
	var plan: SessionPlan = SessionPlanner.make_plan(3, "succeed", week["words"], {}, registry, DAY, week["rule_id"])
	plan = SessionPlanner.fill_round(plan, week["words"], {}, registry, RoundBuilder.ITEMS_PER_DELIVERY)
	var kinds: Array = RoundBuilder.steps(plan, week["words"], {}, HOUSES).map(func(s: Dictionary) -> String: return s["kind"])
	assert_false(kinds.has("big"), "jamais bloqué : la tournée normale se joue")
	assert_eq(kinds[-1], "return")


func test_big_delivery_succeeds_only_when_every_word_is_written_without_the_answer_shown() -> void:
	var good: Array = []
	for i: int in 3:
		var r := ExerciseResult.new()
		r.success = true
		r.attempts = 1
		good.append(r)
	assert_true(RoundBuilder.big_delivery_succeeded(good, 3))
	assert_false(RoundBuilder.big_delivery_succeeded(good, 4), "un mot manque")
	assert_false(RoundBuilder.big_delivery_succeeded([], 0))
	var shown := ExerciseResult.new()
	shown.success = true
	shown.help_used.append(RetryFlow.ANSWER_SHOWN)
	assert_false(RoundBuilder.big_delivery_succeeded(good.slice(0, 2) + [shown], 3), "réponse montrée")
	var failed := ExerciseResult.new()
	assert_false(RoundBuilder.big_delivery_succeeded(good.slice(0, 2) + [failed], 3), "mot non réussi seul")
