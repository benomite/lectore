extends GutTest

const RULE_ID: String = "etre_avoir_present"
const PAINTING_STATES: PackedStringArray = ["seul", "avoir", "etre"]

var rule: Dictionary
var items: Array[Dictionary]


func before_each() -> void:
	rule = RuleCatalog.load_rule(RULE_ID)
	items = LivingSentence.items_from_rule(rule)


func _item(sentence: String) -> Dictionary:
	for item: Dictionary in items:
		if MissingWord.filled(item["text"], item["answer"]) == sentence:
			return item
	return {}


func test_the_two_verbs_only_differ_by_the_words_the_child_chooses() -> void:
	var cake_in_hand: Dictionary = _item("Elle a un gâteau.")
	var cake_costume: Dictionary = _item("Elle est un gâteau.")
	assert_eq(cake_in_hand["text"], cake_costume["text"])
	assert_eq(cake_in_hand["decoys"], PackedStringArray([cake_costume["answer"]]))
	assert_eq(cake_costume["decoys"], PackedStringArray([cake_in_hand["answer"]]))


func test_every_form_of_both_verbs_has_its_scene() -> void:
	var told: Array = items.map(func(item: Dictionary) -> String: return "%s %s" % [item["infinitive"], item["form"]])
	for form: Dictionary in ConjugationChoice.items_from_rule(rule):
		assert_has(told, "%s %s" % [form["infinitive"], form["form"]])


func test_the_clue_tells_the_scene_without_giving_the_verb_away() -> void:
	var forms: Array = ConjugationChoice.items_from_rule(rule).map(func(form: Dictionary) -> String: return form["form"])
	for item: Dictionary in items:
		for word: String in str(item["clue"]).replace(".", "").split(" "):
			assert_does_not_have(forms, word, item["clue"])


func test_the_wrong_words_show_the_scene_of_the_other_verb() -> void:
	var item: Dictionary = _item("Elle a un gâteau.")
	assert_eq(LivingSentence.verb_of(item, "Elle a"), "avoir")
	assert_eq(LivingSentence.verb_of(item, "Elle est"), "être")


func test_every_figure_is_painted_alone_holding_and_disguised() -> void:
	for item: Dictionary in items:
		for state: String in PAINTING_STATES:
			assert_true(ResourceLoader.exists(LivingFigure.PAINTING_PATH % [item["figure"], state]), "%s %s" % [item["figure"], state])


func test_everything_the_exercise_shows_has_a_voice() -> void:
	var spoken: PackedStringArray = LivingSentence.spoken_texts(rule)
	for item: Dictionary in items:
		assert_has(spoken, item["clue"])
		assert_has(spoken, item["hint"])
		assert_has(spoken, MissingWord.filled(item["text"], item["answer"]))
		assert_has(spoken, MissingWord.filled(item["text"], item["decoys"][0]))
