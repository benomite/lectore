extends GutTest
## P1-08 : la logique du gabarit `fix_label` (recoller l'étiquette en choisissant les morceaux).

const CHAPEAU: Dictionary = {
	"id": "chapeau",
	"text": "chapeau",
	"display": "le chapeau",
	"syllables": ["cha", "peau"],
	"distractors": ["chapo", "chapau"],
}


func _place(puzzle: FixLabelPuzzle, piece: String) -> void:
	assert_true(puzzle.place(puzzle.pool.find(piece)), "le morceau « %s » se pose" % piece)


func test_pieces_are_the_syllables_plus_plausible_decoys() -> void:
	var puzzle := FixLabelPuzzle.create(CHAPEAU, 0, 1)
	assert_eq(puzzle.word_id, "chapeau")
	assert_eq(puzzle.spoken, "le chapeau", "on fait entendre `display`")
	assert_eq(puzzle.syllables, PackedStringArray(["cha", "peau"]))
	var sorted_pool: Array = Array(puzzle.pool)
	sorted_pool.sort()
	assert_eq(sorted_pool, ["cha", "pau", "peau", "po"], "les intrus du parent (chapo, chapau) donnent « po » et « pau »")
	assert_eq(puzzle.placed, PackedStringArray(["", ""]))


func test_decoys_sound_the_same_but_are_never_a_right_piece() -> void:
	var decoys: PackedStringArray = FixLabelPuzzle.decoys_for(PackedStringArray(["gâ", "teau"]))
	assert_true(decoys.has("tau") and decoys.has("to"), "eau / au / o : %s" % [decoys])
	assert_false(decoys.has("gâ") or decoys.has("teau"))
	assert_eq(FixLabelPuzzle.decoys_for(PackedStringArray(["bon", "bon"])), PackedStringArray(["bom"]), "« on » est une voyelle nasale, pas un « o » (pas de « beaun »)")
	assert_eq(FixLabelPuzzle.decoys_for(PackedStringArray(["roi"])), PackedStringArray(), "« oi » n'est pas un « o »")
	assert_eq(FixLabelPuzzle.decoys_for(PackedStringArray(["pain"])), PackedStringArray(["pein", "pin"]), "« ain » n'est pas un « ai »")


func test_help_level_gives_fewer_decoys() -> void:
	assert_eq(FixLabelPuzzle.create(CHAPEAU, 0, 1).decoys.size(), 2, "pas plus d'intrus que de candidats")
	assert_eq(FixLabelPuzzle.create(CHAPEAU, 2, 1).decoys.size(), 1)
	assert_eq(FixLabelPuzzle.create(CHAPEAU, 3, 1).pool.size(), 2, "aide maximale : seulement les bons morceaux")


func test_same_seed_same_pieces_and_never_already_in_order() -> void:
	for seed: int in 20:
		var a := FixLabelPuzzle.create(CHAPEAU, 3, seed)
		assert_eq(a.pool, FixLabelPuzzle.create(CHAPEAU, 3, seed).pool, "graine %d rejouable" % seed)
		assert_ne(a.pool, a.syllables, "graine %d : le tas ne donne pas la réponse" % seed)


func test_syllables_come_from_the_syllabifier_when_missing() -> void:
	var puzzle := FixLabelPuzzle.create({"id": "cadeau", "text": "cadeau"}, 3, 0)
	assert_eq(puzzle.syllables, PackedStringArray(["ca", "deau"]))
	assert_eq(puzzle.spoken, "cadeau")


func test_placing_in_order_fixes_the_label() -> void:
	var puzzle := FixLabelPuzzle.create(CHAPEAU, 0, 1)
	_place(puzzle, "cha")
	assert_false(puzzle.is_full())
	_place(puzzle, "peau")
	assert_true(puzzle.is_full())
	assert_true(puzzle.is_correct())


func test_a_wrong_piece_makes_a_wrong_label_and_can_be_taken_back() -> void:
	var puzzle := FixLabelPuzzle.create(CHAPEAU, 0, 1)
	_place(puzzle, "cha")
	_place(puzzle, "po")
	assert_true(puzzle.is_full())
	assert_false(puzzle.is_correct())
	assert_true(puzzle.take_back(1))
	assert_eq(puzzle.placed, PackedStringArray(["cha", ""]))
	assert_true(puzzle.pool.has("po"), "le morceau repris revient au tas")
	puzzle.reset()
	assert_eq(puzzle.placed, PackedStringArray(["", ""]))
	assert_eq(puzzle.pool.size(), 4)


func test_hints_remove_a_decoy_then_give_the_first_syllable() -> void:
	var puzzle := FixLabelPuzzle.create(CHAPEAU, 0, 1)
	_place(puzzle, "cha")
	_place(puzzle, "po")
	assert_true(puzzle.remove_decoy())
	assert_eq(puzzle.decoys.size(), 1)
	assert_eq(puzzle.pool.size() + puzzle.placed.size() - puzzle.placed.count(""), 3, "un morceau en moins en tout")
	assert_true(puzzle.give_first())
	assert_eq(puzzle.placed, PackedStringArray(["cha", ""]), "le début est posé, le reste vidé")
	assert_false(puzzle.take_back(0), "un morceau donné reste en place")
	puzzle.reset()
	assert_eq(puzzle.placed[0], "cha", "réessayer garde le début donné")
	assert_false(puzzle.give_first(), "pas deux fois")


func test_first_syllable_is_never_given_for_a_one_piece_word() -> void:
	var puzzle := FixLabelPuzzle.create({"id": "chat", "text": "chat"}, 3, 0)
	assert_false(puzzle.give_first(), "ce serait donner la réponse")


func test_fill_answer_shows_the_right_label() -> void:
	var puzzle := FixLabelPuzzle.create(CHAPEAU, 0, 1)
	puzzle.fill_answer()
	assert_true(puzzle.is_correct())
	assert_eq(puzzle.pool, PackedStringArray())
