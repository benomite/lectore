extends GutTest
## #340 : la leçon d'une règle se lit dans les données de la règle. Pour être et avoir, les six personnes de
## chaque verbe arrivent une à une, chacune avec sa phrase d'exemple ; la leçon est courte ; les tournées
## suivantes n'ont qu'un rappel de 2 ou 3 lignes ; toute règle du catalogue a sa leçon, sans code.

const RULE_ID: String = "etre_avoir_present"
const PERSONS_BE: Array[String] = ["je suis", "tu es", "il est", "nous sommes", "vous êtes", "ils sont"]
const PERSONS_HAVE: Array[String] = ["j'ai", "tu as", "il a", "nous avons", "vous avez", "ils ont"]

var rule: Dictionary


func before_each() -> void:
	rule = RuleCatalog.load_rule(RULE_ID)


func _shown_texts(step: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for line: Dictionary in step["lines"]:
		out.append(str(line["text"]))
	return out


func test_the_full_lesson_shows_the_six_persons_of_each_verb_one_by_one() -> void:
	var steps: Array[Dictionary] = RuleLesson.steps(rule, RuleLesson.FULL)
	assert_eq(steps.size(), 12, "une étape par personne, deux verbes")
	for i: int in 6:
		assert_eq(steps[i]["heading"], "Le verbe être")
		assert_eq(_shown_texts(steps[i]), PERSONS_BE.slice(0, i + 1), "la personne %d arrive, les précédentes restent" % (i + 1))
		assert_eq(steps[6 + i]["heading"], "Le verbe avoir")
		assert_eq(_shown_texts(steps[6 + i]), PERSONS_HAVE.slice(0, i + 1))


func test_each_person_is_said_with_a_short_example_sentence_of_the_village() -> void:
	var steps: Array[Dictionary] = RuleLesson.steps(rule, RuleLesson.FULL)
	for step: Dictionary in steps:
		var line: Dictionary = (step["lines"] as Array).back()
		assert_ne(line["example"], "", "« %s » a une phrase d'exemple" % line["text"])
		assert_eq(step["say"], "%s. %s" % [line["text"], line["example"]], "la voix dit la personne, puis son exemple")
		assert_lt(str(line["example"]).split(" ").size(), 9, "l'exemple reste court")
	assert_eq(steps[0]["say"], "je suis. Dans la boulangerie, je suis content.")


func test_the_full_lesson_is_said_in_under_a_minute() -> void:
	var seconds: float = RuleLesson.seconds_to_say(RuleLesson.steps(rule, RuleLesson.FULL))
	assert_lt(seconds, RuleLesson.MAX_SECONDS, "la leçon complète dure %.0f s" % seconds)
	assert_gt(seconds, 10.0, "et elle dit bien quelque chose")


func test_a_later_round_opens_with_a_two_or_three_line_reminder() -> void:
	var steps: Array[Dictionary] = RuleLesson.steps(rule, RuleLesson.REMINDER)
	assert_eq(steps.size(), 1, "le rappel tient sur un écran")
	var lines: Array = steps[0]["lines"]
	assert_between(lines.size(), 2, 3)
	assert_eq(steps[0]["say"], " ".join(_shown_texts(steps[0])), "la voix dit toutes les lignes")
	assert_true(str(lines[0]["text"]).contains("je suis") and str(lines[1]["text"]).contains("j'ai"))


func test_the_first_round_of_the_week_has_the_full_lesson_and_the_others_the_reminder() -> void:
	assert_eq(RuleLesson.mode_for(0), RuleLesson.FULL)
	assert_eq(RuleLesson.mode_for(1), RuleLesson.REMINDER)
	assert_eq(RuleLesson.mode_for(2), RuleLesson.REMINDER)


func test_a_lesson_written_in_a_rule_of_the_parent_is_shown_from_its_data() -> void:
	var plural: Dictionary = {
		"title": "Le pluriel", "explanation": "Un seul, c'est un ; plusieurs, c'est des.",
		"lesson": {
			"pages": [{"title": "Le s du pluriel", "lines": [
				{"text": "un chat", "example": "Zoé a un chat."},
				{"text": "des chats", "example": "Léon a des chats."},
			]}],
			"reminder": ["Plusieurs chats, on met un s."],
		},
	}
	var steps: Array[Dictionary] = RuleLesson.steps(plural, RuleLesson.FULL)
	assert_eq(steps.size(), 2)
	assert_eq(steps[1]["heading"], "Le s du pluriel")
	assert_eq(_shown_texts(steps[1]), ["un chat", "des chats"] as Array[String])
	assert_eq(steps[1]["say"], "des chats. Léon a des chats.")
	assert_eq(RuleLesson.steps(plural, RuleLesson.REMINDER)[0]["say"], "Plusieurs chats, on met un s.")


func test_every_rule_of_the_catalogue_that_carries_lesson_data_gives_a_valid_lesson() -> void:
	var catalogue: Array[Dictionary] = RuleCatalog.list()
	assert_gt(catalogue.size(), 2)
	var with_lesson: int = 0
	for entry: Dictionary in catalogue:
		var any_rule: Dictionary = RuleCatalog.load_rule(str(entry["id"]))
		if not RuleLesson.has_lesson(any_rule):
			continue
		with_lesson += 1
		assert_eq(RuleLesson.errors(any_rule["lesson"]), PackedStringArray(), "%s : leçon valide" % entry["id"])
		for mode: String in [RuleLesson.FULL, RuleLesson.REMINDER]:
			var steps: Array[Dictionary] = RuleLesson.steps(any_rule, mode)
			assert_gt(steps.size(), 0, "%s : une leçon en mode %s" % [entry["id"], mode])
			for step: Dictionary in steps:
				assert_ne(step["say"], "", "%s : chaque étape se dit" % entry["id"])
				assert_ne(step["heading"], "")
	assert_gt(with_lesson, 0)


func test_a_rule_without_lesson_data_has_no_lesson_and_no_invented_content() -> void:
	var without: Dictionary = {"title": "Le pluriel", "explanation": "Plusieurs, c'est des."}
	assert_false(RuleLesson.has_lesson(without))
	assert_eq(RuleLesson.steps(without, RuleLesson.FULL).size(), 0)
	assert_eq(RuleLesson.steps(without, RuleLesson.REMINDER).size(), 0)
	assert_eq(RuleLesson.texts(without), PackedStringArray())


func test_every_text_of_the_lesson_has_its_voice_clip() -> void:
	var texts: PackedStringArray = RuleLesson.texts(rule)
	for step: Dictionary in RuleLesson.steps(rule, RuleLesson.FULL) + RuleLesson.steps(rule, RuleLesson.REMINDER):
		assert_true(texts.has(str(step["say"])), "« %s » est dans les textes à dire" % step["say"])
	var clips: PackedStringArray = RoundTexts.round_texts({"words": []})
	for text: String in texts:
		for clip: String in Speech.split_clips(text):
			assert_true(clips.has(clip), "le clip « %s » est généré avec la semaine" % clip)


func test_a_malformed_lesson_is_reported_in_french_to_the_parent() -> void:
	assert_eq(RuleLesson.errors(rule["lesson"]), PackedStringArray(), "la leçon d'être et avoir est valide")
	assert_false(RuleLesson.errors("une leçon").is_empty())
	assert_false(RuleLesson.errors({"pages": [], "reminder": ["a"]}).is_empty(), "sans page")
	assert_false(RuleLesson.errors({"pages": [{"title": "T", "lines": [{"text": ""}]}], "reminder": ["a"]}).is_empty(), "une ligne vide")
	assert_false(RuleLesson.errors({"pages": [{"title": "T", "lines": [{"text": "a"}]}], "reminder": []}).is_empty(), "sans rappel")
	assert_false(RuleLesson.errors({"pages": [{"title": "T", "lines": [{"text": "a"}]}], "reminder": ["1", "2", "3", "4"]}).is_empty(), "un rappel trop long")
	var bad_rule: Dictionary = rule.duplicate(true)
	bad_rule["lesson"] = {"pages": [], "reminder": []}
	assert_true(RuleValidator.validate(bad_rule).has("La leçon doit avoir au moins une page (« pages »)."), "le validateur de règle relève la leçon cassée")
