extends GutTest
## P1-09 : la bonne forme du nom pour le nombre de colis, et ses intrus (règle `pluriel_s_x`).

const RULE_PATH: String = "res://data/rules/pluriel_s_x.json"


func _rule() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(RULE_PATH))


func _item(id: String) -> Dictionary:
	for item: Dictionary in PluralChoice.items_from_rule(_rule()):
		if item["id"] == id:
			return item
	return {}


func test_rule_items_use_the_word_ids_of_the_weekly_list() -> void:
	var gateau: Dictionary = _item("gateau")
	assert_false(gateau.is_empty(), "« un gâteau » a l'id du mot de la liste hebdo : gateau")
	assert_eq(gateau["plural"], "des gâteaux")
	assert_eq(gateau["rule_id"], "pluriel_s_x")
	assert_string_contains(gateau["explanation"], "-eau")


func test_several_parcels_ask_for_the_plural_with_the_right_ending() -> void:
	var q: Dictionary = PluralChoice.build(_item("bateau"), 3, 0, 1)
	assert_eq(q["answer"], "bateaux")
	assert_eq(q["sentence_blank"], "Le facteur livre 3 ___.")
	assert_eq(q["sentence_full"], "Le facteur livre 3 bateaux.")
	assert_eq(q["phrase"], "3 bateaux")
	var choices: Array = Array(q["choices"])
	choices.sort()
	assert_eq(choices, ["bateau", "bateaus", "bateaux"], "le singulier et la mauvaise terminaison sont les intrus")


func test_plural_in_s_has_the_x_ending_as_decoy() -> void:
	var q: Dictionary = PluralChoice.build(_item("chat"), 2, 0, 1)
	assert_eq(q["answer"], "chats")
	assert_true(Array(q["choices"]).has("chatx"))


func test_one_parcel_asks_for_the_singular_with_its_determiner() -> void:
	var q: Dictionary = PluralChoice.build(_item("maison"), 1, 0, 1)
	assert_eq(q["answer"], "maison")
	assert_eq(q["sentence_full"], "Le facteur livre une maison.")
	assert_eq(q["decoys"][0], "maisons", "l'intrus le plus proche d'un seul colis est le pluriel")


func test_high_help_keeps_a_single_decoy_the_closest() -> void:
	var q: Dictionary = PluralChoice.build(_item("bateau"), 4, 2, 1)
	assert_eq(q["decoys"], PackedStringArray(["bateaus"]))
	assert_eq(q["choices"].size(), 2)


func test_same_seed_same_question() -> void:
	var a: Dictionary = PluralChoice.build(_item("oiseau"), 3, 0, 77)
	var b: Dictionary = PluralChoice.build(_item("oiseau"), 3, 0, 77)
	assert_eq(a["choices"], b["choices"])
	assert_eq(PluralChoice.pick_count(77), PluralChoice.pick_count(77))


func test_count_stays_between_one_and_max() -> void:
	var seen: Dictionary = {}
	for seed: int in 200:
		var n: int = PluralChoice.pick_count(seed)
		assert_between(n, 1, PluralChoice.MAX_COUNT)
		seen[n] = true
	assert_true(seen.has(1) and seen.size() > 2, "un colis et plusieurs colis sont tous deux tirés")
