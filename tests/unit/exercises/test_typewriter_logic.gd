extends GutTest
## Gabarit `typewriter` : la logique pure (mot tapé contre mot dicté, indices, cadran).


func test_typed_word_is_compared_to_the_dictated_word() -> void:
	assert_true(TypewriterLogic.matches("chapeau", "chapeau"))
	assert_true(TypewriterLogic.matches("Chapeau ", "chapeau"), "casse et espaces autour ne comptent pas")
	assert_false(TypewriterLogic.matches("chapo", "chapeau"))
	assert_false(TypewriterLogic.matches("gateau", "gâteau"), "les accents comptent : c'est de l'orthographe")
	assert_true(TypewriterLogic.matches("gâteau", "gâteau"))
	assert_false(TypewriterLogic.matches("", "chapeau"))


func test_common_prefix_counts_the_right_first_letters() -> void:
	assert_eq(TypewriterLogic.common_prefix("chapo", "chapeau"), 4)
	assert_eq(TypewriterLogic.common_prefix("xhapeau", "chapeau"), 0)
	assert_eq(TypewriterLogic.common_prefix("chapeau", "chapeau"), 7)
	assert_eq(TypewriterLogic.common_prefix("", "chapeau"), 0)


func test_paper_shows_typed_letters_then_blanks() -> void:
	assert_eq(TypewriterLogic.slots_text("", "chat"), "_ _ _ _")
	assert_eq(TypewriterLogic.slots_text("ch", "chat"), "c h _ _")
	assert_eq(TypewriterLogic.slots_text("chat", "chat"), "c h a t")


func test_hint_pattern_reveals_the_first_letters() -> void:
	assert_eq(TypewriterLogic.hint_pattern("chapeau", 1), "c _ _ _ _ _ _")
	assert_eq(TypewriterLogic.hint_pattern("chapeau", 3), "c h a _ _ _ _")


func test_hints_grow_with_attempts_and_never_give_the_whole_word() -> void:
	assert_eq(TypewriterLogic.revealed_for("xxx", "chapeau", 1), 1, "d'abord la première lettre")
	assert_eq(TypewriterLogic.revealed_for("chapo", "chapeau", 2), 5, "puis les lettres justes et la suivante")
	assert_eq(TypewriterLogic.revealed_for("xxxxxxx", "chapeau", 2), 2, "au moins deux lettres au deuxième indice")
	assert_eq(TypewriterLogic.revealed_for("chapeau", "chapeau", 2), 6, "jamais le mot entier")
	assert_eq(TypewriterLogic.revealed_for("", "a", 2), 1, "un mot d'une lettre : l'indice reste la première lettre")
	assert_eq(TypewriterLogic.hint_name(1), TypewriterLogic.HINT_FIRST_LETTER)
	assert_eq(TypewriterLogic.hint_name(2), TypewriterLogic.HINT_MORE_LETTERS)


func test_stick_pushes_along_its_strongest_axis_and_rests_in_the_deadzone() -> void:
	assert_eq(TypewriterLogic.direction_of(Vector2(0, -1)), Vector2i.UP)
	assert_eq(TypewriterLogic.direction_of(Vector2(1, 0)), Vector2i.RIGHT)
	assert_eq(TypewriterLogic.direction_of(Vector2(0.2, 0.9)), Vector2i.DOWN, "plus bas que droite : bas")
	assert_eq(TypewriterLogic.direction_of(Vector2(-0.8, 0.3)), Vector2i.LEFT)
	assert_eq(TypewriterLogic.direction_of(Vector2(0.1, 0.1)), Vector2i.ZERO, "stick au repos : rien ne bouge")


func test_stepping_wraps_around_the_keyboard() -> void:
	assert_eq(TypewriterLogic.step(0, -1, 26), 25)
	assert_eq(TypewriterLogic.step(25, 1, 26), 0)
	assert_eq(TypewriterLogic.step(3, 1, 26), 4)


func test_moving_up_or_down_keeps_the_column_and_wraps_to_the_other_edge() -> void:
	assert_eq(TypewriterLogic.move(2, Vector2i.DOWN, 26, 7), 9)
	assert_eq(TypewriterLogic.move(9, Vector2i.UP, 26, 7), 2)
	assert_eq(TypewriterLogic.move(23, Vector2i.DOWN, 26, 7), 2, "sous la dernière ligne : retour en haut, même colonne")
	assert_eq(TypewriterLogic.move(2, Vector2i.UP, 26, 7), 23, "au-dessus de la première ligne : la dernière, même colonne")
	assert_eq(TypewriterLogic.move(6, Vector2i.UP, 26, 7), 20, "la dernière ligne est incomplète : on remonte d'une ligne")
	assert_eq(TypewriterLogic.move(4, Vector2i.RIGHT, 26, 7), 5)
	assert_eq(TypewriterLogic.move(4, Vector2i.ZERO, 26, 7), 4)


func test_keyboard_has_26_letters_in_alphabetical_order_and_accents_apart() -> void:
	assert_eq(TypewriterLogic.LETTERS.size(), 26)
	assert_eq(TypewriterLogic.LETTERS[0], "a")
	assert_eq(TypewriterLogic.LETTERS[25], "z")
	for accent: String in ["é", "è", "ê", "à", "â", "î", "ô", "ù", "û", "ç"]:
		assert_true(TypewriterLogic.ACCENTS.has(accent), accent)

