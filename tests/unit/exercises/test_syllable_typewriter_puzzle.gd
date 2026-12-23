extends GutTest
## #89 : la logique de la machine à écrire à syllabes. Les puces d'une syllabe sont la bonne et ses
## sosies (« teau » / « to » / « tô » / « tau »), les lettres de la fin finissent le mot si besoin,
## une mauvaise puce ne change rien.

const GATEAU: Dictionary = {"id": "gateau", "text": "gâteau", "display": "le gâteau", "syllables": ["gâ", "teau"]}
const PETIT: Dictionary = {"id": "petit", "text": "petit", "display": "le petit", "syllables": ["pe", "tit"]}
const OISEAU: Dictionary = {"id": "oiseau", "text": "oiseau", "display": "l'oiseau", "syllables": ["oi", "seau"]}


func _sorted(chips: PackedStringArray) -> Array:
	var out: Array = Array(chips)
	out.sort()
	return out


## Tape la bonne puce du morceau attendu.
func _type_right(puzzle: SyllableTypewriterPuzzle) -> void:
	assert_true(puzzle.pick(puzzle.chips().find(puzzle.expected())))


func test_the_syllable_chips_are_the_right_one_and_its_look_alikes() -> void:
	for seed: int in 10:
		var puzzle := SyllableTypewriterPuzzle.create(GATEAU, 0, seed)
		_type_right(puzzle)
		assert_eq(_sorted(puzzle.chips()), ["tau", "teau", "to", "tô"], "graine %d : « teau » et ses sosies" % seed)


func test_the_parents_distractors_become_look_alikes_of_their_syllable() -> void:
	var word: Dictionary = {"id": "chapeau", "text": "chapeau", "syllables": ["cha", "peau"], "distractors": ["chapo"]}
	var puzzle := SyllableTypewriterPuzzle.create(word, 0, 1)
	_type_right(puzzle)
	assert_true(puzzle.chips().has("po"), "chapo donne « po » à la place de « peau »")
	assert_true(puzzle.chips().has("peau"))


func test_a_word_without_silent_ending_has_no_letter_step() -> void:
	var puzzle := SyllableTypewriterPuzzle.create(GATEAU, 0, 1)
	assert_eq(puzzle.units, PackedStringArray(["gâ", "teau"]))
	assert_eq(puzzle.syllable_count, 2)
	assert_eq(puzzle.phase(), SyllableTypewriterPuzzle.Phase.SYLLABLES)
	_type_right(puzzle)
	_type_right(puzzle)
	assert_eq(puzzle.phase(), SyllableTypewriterPuzzle.Phase.DONE)
	assert_true(puzzle.is_complete())
	assert_eq(puzzle.written(), "gâteau")


func test_a_silent_ending_is_finished_with_single_letters_after_the_syllables() -> void:
	var puzzle := SyllableTypewriterPuzzle.create(PETIT, 0, 1)
	assert_eq(puzzle.units, PackedStringArray(["pe", "ti", "t"]))
	_type_right(puzzle)
	assert_eq(puzzle.phase(), SyllableTypewriterPuzzle.Phase.SYLLABLES)
	_type_right(puzzle)
	assert_eq(puzzle.phase(), SyllableTypewriterPuzzle.Phase.LETTERS, "les syllabes sont finies : place aux lettres")
	assert_eq(puzzle.expected(), "t")
	for chip: String in puzzle.chips():
		assert_eq(chip.length(), 1, "des lettres seules : « %s »" % chip)
	assert_true(puzzle.chips().has("t"))
	assert_gt(puzzle.chips().size(), 1, "et quelques autres lettres")
	_type_right(puzzle)
	assert_true(puzzle.is_complete())
	assert_eq(puzzle.written(), "petit")


func test_plural_endings_are_letters_too() -> void:
	assert_eq(SyllableTypewriterPuzzle.split_ending("seaux"), PackedStringArray(["seau", "x"]))
	assert_eq(SyllableTypewriterPuzzle.split_ending("ris"), PackedStringArray(["ri", "s"]))
	assert_eq(SyllableTypewriterPuzzle.split_ending("teau"), PackedStringArray(["teau", ""]))
	assert_eq(SyllableTypewriterPuzzle.split_ending("val"), PackedStringArray(["val", ""]))
	assert_eq(SyllableTypewriterPuzzle.split_ending("s"), PackedStringArray(["s", ""]))
	assert_eq(SyllableTypewriterPuzzle.split_ending("temps"), PackedStringArray(["temps", ""]), "pas de radical sans voyelle finale")


func test_a_wrong_chip_changes_nothing_and_the_child_tries_again() -> void:
	var puzzle := SyllableTypewriterPuzzle.create(GATEAU, 0, 3)
	_type_right(puzzle)
	var wrong: int = puzzle.chips().find("tau")
	assert_false(puzzle.pick(wrong))
	assert_eq(puzzle.written(), "gâ", "rien n'est tapé")
	assert_eq(puzzle.expected(), "teau")
	assert_false(puzzle.pick(99), "une puce qui n'existe pas ne casse rien")
	_type_right(puzzle)
	assert_true(puzzle.is_complete())


func test_the_blank_shows_the_word_as_colored_syllables_with_the_ending_letters_stuck_on() -> void:
	var puzzle := SyllableTypewriterPuzzle.create(PETIT, 0, 1)
	assert_eq(puzzle.display_pieces(), PackedStringArray())
	_type_right(puzzle)
	_type_right(puzzle)
	assert_eq(puzzle.display_pieces(), PackedStringArray(["pe", "ti"]))
	_type_right(puzzle)
	assert_eq(puzzle.display_pieces(), PackedStringArray(["pe", "tit"]))


func test_help_level_sets_how_many_look_alikes_are_shown() -> void:
	for help: int in 4:
		var puzzle := SyllableTypewriterPuzzle.create(GATEAU, help, 1)
		_type_right(puzzle)
		assert_eq(puzzle.chips().size(), 1 + [3, 2, 1, 0][help], "aide %d" % help)
		assert_true(puzzle.chips().has("teau"), "la bonne puce est toujours là")


func test_a_syllable_with_no_look_alike_borrows_the_other_syllables_of_the_word() -> void:
	var puzzle := SyllableTypewriterPuzzle.create({"id": "cheval", "text": "cheval", "syllables": ["che", "val"]}, 0, 1)
	assert_eq(_sorted(puzzle.chips()), ["che", "val"], "au moins un choix")


func test_remove_decoy_takes_one_look_alike_away_and_never_the_right_chip() -> void:
	var puzzle := SyllableTypewriterPuzzle.create(GATEAU, 0, 1)
	_type_right(puzzle)
	for i: int in 3:
		assert_true(puzzle.remove_decoy())
		assert_true(puzzle.chips().has("teau"))
	assert_false(puzzle.remove_decoy(), "plus rien à retirer")
	assert_eq(puzzle.chips(), PackedStringArray(["teau"]))


func test_fill_answer_writes_the_whole_word() -> void:
	var puzzle := SyllableTypewriterPuzzle.create(PETIT, 0, 1)
	puzzle.fill_answer()
	assert_true(puzzle.is_complete())
	assert_eq(puzzle.written(), "petit")


func test_the_article_is_split_from_the_word() -> void:
	assert_eq(SyllableTypewriterPuzzle.create(GATEAU, 0, 1).article, "le")
	assert_eq(SyllableTypewriterPuzzle.create(OISEAU, 0, 1).article, "l'")
	assert_eq(SyllableTypewriterPuzzle.create({"id": "x", "text": "chat"}, 0, 1).article, "")


func test_same_seed_same_chips() -> void:
	assert_eq(SyllableTypewriterPuzzle.create(GATEAU, 0, 5).chips(), SyllableTypewriterPuzzle.create(GATEAU, 0, 5).chips())
