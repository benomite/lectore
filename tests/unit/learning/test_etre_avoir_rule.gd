extends GutTest
## La règle « être et avoir au présent » du catalogue : choisie par le parent, toutes les personnes
## des deux verbes, intrus du verbe voisin, syllabes et voix.

const RULE_ID: String = "etre_avoir_present"
const FORMS: Dictionary = {
	"être": {"je": "suis", "tu": "es", "il": "est", "elle": "est", "nous": "sommes", "vous": "êtes", "ils": "sont", "elles": "sont"},
	"avoir": {"j'": "ai", "tu": "as", "il": "a", "elle": "a", "nous": "avons", "vous": "avez", "ils": "ont", "elles": "ont"},
}

var rule: Dictionary


func before_each() -> void:
	rule = RuleCatalog.load_rule(RULE_ID)


func test_the_parent_can_pick_the_rule_in_the_catalogue() -> void:
	var ids: Array = RuleCatalog.list().map(func(entry: Dictionary) -> String: return entry["id"])
	assert_true(ids.has(RULE_ID))
	assert_eq(RuleCatalog.templates_of(RULE_ID), PackedStringArray(["wet_letter"]))
	assert_eq(rule["title"], "Être et avoir au présent")


func test_every_person_of_both_verbs_is_covered_with_the_right_form() -> void:
	var found: Dictionary = {}
	for item: Dictionary in ConjugationChoice.items_from_rule(rule):
		found["%s|%s" % [item["infinitive"], item["pronoun"]]] = item["form"]
	var expected: int = 0
	for verb: String in FORMS:
		for pronoun: String in FORMS[verb]:
			expected += 1
			assert_eq(found.get("%s|%s" % [verb, pronoun]), FORMS[verb][pronoun], "%s %s" % [verb, pronoun])
	assert_eq(found.size(), expected)


func test_the_first_wrong_choice_is_the_other_verb_and_the_second_a_wrong_person_of_the_same_verb() -> void:
	for item: Dictionary in ConjugationChoice.items_from_rule(rule):
		var other: String = "avoir" if item["infinitive"] == "être" else "être"
		var own_forms: Array = FORMS[item["infinitive"]].values()
		var other_forms: Array = FORMS[other].values()
		var decoys: PackedStringArray = item["distractors"]
		assert_eq(decoys.size(), 2, item["id"])
		assert_true(other_forms.has(decoys[0]), "%s : %s vient de l'autre verbe" % [item["id"], decoys[0]])
		assert_true(own_forms.has(decoys[1]) or decoys[1] == "a", "%s : %s est une autre personne" % [item["id"], decoys[1]])
		assert_ne(decoys[1], item["form"])


func test_the_confusions_children_make_most_are_offered() -> void:
	var tu_es: Dictionary = ConjugationChoice.build(_item("tu_es"), 0, 1)
	assert_true((tu_es["decoys"] as PackedStringArray).has("as"))
	var il_a: Dictionary = ConjugationChoice.build(_item("il_a"), 0, 1)
	assert_true((il_a["decoys"] as PackedStringArray).has("est"))
	var tu_as: Dictionary = ConjugationChoice.build(_item("tu_as"), 0, 1)
	assert_true((tu_as["decoys"] as PackedStringArray).has("es"))
	var il_est: Dictionary = ConjugationChoice.build(_item("il_est"), 0, 1)
	assert_true((il_est["decoys"] as PackedStringArray).has("a"))


func test_every_form_has_its_syllable_split() -> void:
	for item: Dictionary in ConjugationChoice.items_from_rule(rule):
		assert_gt((item["syllables"] as PackedStringArray).size(), 0, item["id"])
		assert_eq("".join(item["syllables"]), item["form"], item["id"])
	assert_eq(_item("nous_sommes")["syllables"], PackedStringArray(["som", "mes"]))
	assert_eq(_item("nous_avons")["syllables"], PackedStringArray(["a", "vons"]))


func test_the_explanation_is_one_short_sentence() -> void:
	var explanation: String = rule["explanation"]
	assert_lt(explanation.length(), 90)
	assert_eq(explanation.count("."), 1)
	assert_true(explanation.ends_with("."))


func test_the_explanation_and_each_form_can_be_read_aloud() -> void:
	var spoken: PackedStringArray = RoundTexts.round_texts({"words": []})
	assert_true(spoken.has(rule["explanation"]))
	for item: Dictionary in ConjugationChoice.items_from_rule(rule):
		assert_true(spoken.has("%s %s" % [item["pronoun"], item["form"]]), item["id"])
		for decoy: String in item["distractors"]:
			assert_true(spoken.has("%s %s" % [item["pronoun"], decoy]), "%s %s" % [item["id"], decoy])


func _item(id: String) -> Dictionary:
	for item: Dictionary in ConjugationChoice.items_from_rule(rule):
		if item["id"] == id:
			return item
	return {}
