extends GutTest

const RULE_ID: String = "etre_avoir_present"
const PAINTING_PATH: String = "res://assets/art/devinettes/%s_v1.png"

var rule: Dictionary
var items: Array[Dictionary]


func before_each() -> void:
	rule = RuleCatalog.load_rule(RULE_ID)
	items = Riddle.items_from_rule(rule)


func _delivery(seed: int, played: Array = []) -> Array[Dictionary]:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	return Riddle.delivery(rule, rng, played)


func _ids(of_items: Array[Dictionary]) -> Array:
	return of_items.map(func(item: Dictionary) -> String: return item["id"])


func test_the_creature_says_what_it_has_then_how_it_is_then_the_child_guesses() -> void:
	assert_eq(items[0]["infinitive"], "avoir")
	assert_eq(items[1]["infinitive"], "être")
	assert_true(Riddle.is_guess(items[2]))
	assert_eq(items[1]["clue"], "J'ai des moustaches.")
	assert_eq(items[2]["clue"], "J'ai des moustaches.\nJe suis très doux.")
	assert_eq(Riddle.build(items[2], 1)["sentence_full"], "Qui est-ce ?\nC'est le chat.")


func test_the_eight_riddles_say_both_verbs_with_every_pronoun_of_the_rule() -> void:
	var said: Dictionary = {}
	for item: Dictionary in items:
		if not Riddle.is_guess(item):
			said[MissingWord.filled(item["text"], item["answer"]).replace("'", "' ").get_slice(" ", 0).to_lower() + item["form"]] = true
	for line: Dictionary in ConjugationChoice.items_from_rule(rule):
		assert_true(said.has(line["pronoun"] + line["form"]), line["id"])


func test_a_wrong_animal_is_painted_and_never_betrayed_by_the_singular_or_the_plural() -> void:
	for item: Dictionary in items.filter(Riddle.is_guess):
		assert_eq((item["painting_of"] as Dictionary).size(), 3, item["id"])
		for creature: String in item["painting_of"]:
			assert_true(ResourceLoader.exists(PAINTING_PATH % item["painting_of"][creature]), creature)
			assert_eq(creature.begins_with("les "), str(item["answer"]).begins_with("les "), "%s parmi %s" % [creature, item["answer"]])


func test_a_delivery_tells_two_whole_riddles_in_order_with_four_different_forms() -> void:
	for seed: int in 20:
		var told: Array[Dictionary] = _delivery(seed)
		assert_eq(told.map(func(item: Dictionary) -> int: return item["step"]), [0, 1, 2, 0, 1, 2])
		assert_ne(told[0]["creature"], told[3]["creature"])
		var forms: Dictionary = {}
		for item: Dictionary in told:
			if item.has("form"):
				forms[item["form"]] = true
		assert_eq(forms.size(), 4, "graine %d" % seed)


func test_no_riddle_comes_back_before_the_eight_are_told() -> void:
	for seed: int in 10:
		var played: Array = []
		for nth: int in 4:
			var told: Array = _ids(_delivery(seed * 10 + nth, played))
			for id: String in told:
				assert_false(played.has(id), id)
			played.append_array(told)
		assert_eq(played.size(), items.size())


func test_everything_the_riddles_show_can_be_read_aloud() -> void:
	var spoken: PackedStringArray = RoundTexts.round_texts({"words": []})
	for item: Dictionary in items:
		var shown: Array = [item["clue"], item["hint"], MissingWord.spoken_blank(item["text"])]
		for word: String in Riddle.build(item, 1)["choices"]:
			shown.append(MissingWord.filled(item["text"], word))
		for text: String in shown:
			for clip: String in Speech.split_clips(text):
				assert_true(spoken.has(clip), clip)
