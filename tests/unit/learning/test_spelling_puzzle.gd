extends GutTest
## #62 : la logique des trois gabarits d'orthographe : le bon mot parmi les intrus, le piège seul,
## les tampons à lettres. Les mauvaises graphies sonnent comme le bon mot.

const CHAPEAU: Dictionary = {
	"id": "chapeau", "text": "chapeau", "display": "le chapeau",
	"syllables": ["cha", "peau"], "distractors": ["chapo", "chapaux"],
}
const GATEAU: Dictionary = {"id": "gateau", "text": "gâteau", "syllables": ["gâ", "teau"]}
const IL_FAUT: Dictionary = {"id": "il_faut", "text": "il faut", "syllables": ["il", "faut"]}
const MUR: Dictionary = {"id": "mur", "text": "mur", "syllables": ["mur"]}


func _sorted(items: PackedStringArray) -> Array:
	var out: Array = Array(items)
	out.sort()
	return out


func test_odd_one_out_is_the_word_among_the_parents_misspellings() -> void:
	var q: Dictionary = SpellingPuzzle.build_odd_one_out(CHAPEAU, 0, 1)
	assert_eq(q["answer"], "chapeau")
	assert_eq(_sorted(q["choices"]), ["chapaux", "chapeau", "chapo"], "trois colis : chapeau, chapo, chapaux")
	assert_eq(q["spoken"], "le chapeau", "le mot est dit avec son déterminant")


func test_odd_one_out_makes_up_plausible_misspellings_without_the_parents_help() -> void:
	var word: Dictionary = {"id": "chapeau", "text": "chapeau", "syllables": ["cha", "peau"]}
	var wrong: PackedStringArray = SpellingPuzzle.misspellings(word)
	assert_true(wrong.has("chapo"))
	assert_true(wrong.has("chapau"))
	assert_false(wrong.has("chapeau"), "jamais le bon mot parmi les intrus")
	for source: Dictionary in [GATEAU, IL_FAUT, MUR]:
		var q: Dictionary = SpellingPuzzle.build_odd_one_out(source, 0, 3)
		var distinct := {}
		for choice: String in q["choices"]:
			distinct[choice] = true
		assert_eq(q["choices"].size(), 3, "toujours trois colis pour %s" % source["text"])
		assert_eq(distinct.size(), 3, "aucun doublon pour %s" % source["text"])


func test_misspelling_keeps_the_space_of_a_two_word_text() -> void:
	for wrong: String in SpellingPuzzle.misspellings(IL_FAUT):
		assert_true(wrong.contains(" "), "« %s » garde son espace" % wrong)


func test_more_help_means_fewer_decoys_and_the_shuffle_follows_the_seed() -> void:
	assert_eq(SpellingPuzzle.build_odd_one_out(CHAPEAU, 2, 1)["choices"].size(), 2)
	assert_eq(SpellingPuzzle.build_odd_one_out(CHAPEAU, 0, 5)["choices"], SpellingPuzzle.build_odd_one_out(CHAPEAU, 0, 5)["choices"])
	var orders := {}
	for seed in 30:
		orders[SpellingPuzzle.build_odd_one_out(CHAPEAU, 0, seed)["choices"][0]] = true
	assert_gt(orders.size(), 1, "la bonne réponse ne reste pas toujours à la même place")


func test_tricky_part_hides_the_hard_passage_and_offers_three_pieces() -> void:
	var q: Dictionary = SpellingPuzzle.build_tricky_part(CHAPEAU, 0, 1)
	assert_eq(q["blank"], "chap _ _ _")
	assert_eq(q["answer"], "eau")
	assert_eq(_sorted(q["choices"]), ["aux", "eau", "o"])
	assert_eq(q["full"], "chapeau")


func test_tricky_part_uses_the_parents_span_when_given() -> void:
	var word: Dictionary = CHAPEAU.duplicate()
	word["tricky"] = [3, 5]
	var q: Dictionary = SpellingPuzzle.build_tricky_part(word, 0, 1)
	assert_eq(q["answer"], "pe")
	assert_eq(q["blank"], "cha _ _ au")
	assert_eq(q["choices"].size(), 3)


func test_tricky_part_finds_the_ambiguous_spelling_by_itself() -> void:
	assert_eq(SpellingPuzzle.tricky_span(GATEAU), Vector2i(3, 6), "gâ-teau : « eau »")
	assert_eq(SpellingPuzzle.tricky_span({"id": "maison", "text": "maison", "syllables": ["mai", "son"]}), Vector2i(1, 3), "mai : « ai »")


func test_tricky_part_always_has_a_piece_even_without_ambiguous_spelling() -> void:
	var q: Dictionary = SpellingPuzzle.build_tricky_part(MUR, 0, 1)
	assert_eq(q["answer"], "mur", "à défaut, la dernière syllabe")
	assert_eq(q["choices"].size(), 3)
	assert_false(q["decoys"].has("mur"))


func test_letter_stamps_hold_the_letters_of_the_word_and_three_or_four_decoys() -> void:
	var stamps: PackedStringArray = SpellingPuzzle.stamps_for(CHAPEAU, 0, 1)
	for letter: String in "chapeau":
		assert_true(stamps.has(letter), "le tampon « %s »" % letter)
	assert_eq(stamps.size(), 6 + 4, "c h a p e u (a deux fois, un seul tampon) + 4 intrus")
	assert_eq(SpellingPuzzle.stamps_for(CHAPEAU, 1, 1).size(), 6 + 3)
	assert_eq(SpellingPuzzle.stamps_for(CHAPEAU, 3, 1).size(), 6 + 1, "l'aide maximale : un seul intrus")
	assert_eq(SpellingPuzzle.stamps_for(CHAPEAU, 0, 7), SpellingPuzzle.stamps_for(CHAPEAU, 0, 7), "même graine, mêmes tampons")


func test_letter_stamps_keep_accents_and_skip_spaces() -> void:
	assert_eq(SpellingPuzzle.letters_of(GATEAU), PackedStringArray(["g", "â", "t", "e", "a", "u"]))
	assert_eq(SpellingPuzzle.letters_of(IL_FAUT), PackedStringArray(["i", "l", "f", "a", "u", "t"]))
	assert_true(SpellingPuzzle.stamps_for(GATEAU, 0, 1).has("â"))
