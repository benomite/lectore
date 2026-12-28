class_name LetterStamps
extends SpellingChoice
## Gabarit `letter_stamps` « Le tampon à lettres » (docs/02) : l'enfant compose le mot lettre
## par lettre avec des tampons (les lettres du mot et quelques intrus) pour tamponner le
## bordereau. Une mauvaise lettre est refusée avec douceur (le tampon ne marque pas), le mot est
## relu, et la prochaine bonne lettre s'éclaire. Les lettres déjà tamponnées restent.
## Au dernier essai, le mot est montré et l'enfant le recopie : on finit toujours sur une réussite.

const TEMPLATE_ID: String = "letter_stamps"
## Couleur du tampon à poser, quand un indice l'éclaire.
const HINT_TINT: Color = Palette.OCHRE

## Les lettres du mot, et celles déjà tamponnées.
var letters: PackedStringArray = []
var stamped: PackedStringArray = []


## La prochaine bonne lettre ; "" quand le mot est complet.
func next_letter() -> String:
	return letters[stamped.size()] if stamped.size() < letters.size() else ""


## Le bordereau : les lettres tamponnées, puis un trait par lettre à venir (« c h _ _ _ _ _ »).
func slip_text() -> String:
	var parts := PackedStringArray(stamped)
	for i: int in range(stamped.size(), letters.size()):
		parts.append("_")
	return " ".join(parts)


## Le tampon éclairé par l'indice, "" s'il n'y en a pas.
func highlighted_stamp() -> String:
	for text: String in _choice_labels.keys():
		if (_choice_labels[text] as WordLabel).self_modulate != Color.WHITE:
			return text
	return ""


func _make_question(word: Dictionary, seed: int) -> Dictionary:
	letters = SpellingPuzzle.letters_of(word)
	stamped = PackedStringArray()
	return {
		"answer": "",
		"choices": SpellingPuzzle.stamps_for(word, request.help_level, seed),
		"full": SpellingPuzzle.word_text(word),
		"spoken": SpellingPuzzle.spoken_text(word),
	}


func _prompt_text() -> String:
	return slip_text()


func _widest_prompt_text() -> String:
	return " ".join(letters)


## Un tampon se lit comme la lettre qu'il porte.
func _choice_reads_as_word() -> bool:
	return false


func _on_chosen(text: String) -> void:
	var id: String = str(_item["id"])
	if text != next_letter():
		if _confirming:
			_light(next_letter())  # le mot est montré : on rappelle seulement quelle lettre tamponner
		else:
			await answer(id, false)
		return
	stamped.append(text)
	_light("")
	_prompt.text = slip_text()
	if stamped.size() < letters.size():
		return
	if _confirming:
		_confirming = false
		await confirm_answer(id)
	else:
		await answer(id, true)


func _give_hint(_item_id: String, _attempt: int) -> String:
	_light(next_letter())
	return SpellingPuzzle.HINT_NEXT_LETTER


func _show_answer(_item_id: String) -> void:
	# Le mot est montré en entier, le bordereau se vide : l'enfant le recopie, lettre après lettre.
	stamped = PackedStringArray()
	_prompt.text = slip_text()
	_hint.text = str(question["full"])
	_hint.spoken_text = str(question["spoken"])
	_hint.visible = true
	_light(next_letter())
	_say_later(str(question["spoken"]))


func _ask_confirmation(_item_id: String) -> void:
	_confirming = true
	_light(next_letter())
	_focus_first_choice()
	_flush_speech()


func _show_full_word() -> void:
	_hint.visible = false
	_prompt.text = str(question["full"])


## Éclaire le tampon `text` ; "" éteint tous les tampons.
func _light(text: String) -> void:
	for key: String in _choice_labels.keys():
		(_choice_labels[key] as WordLabel).self_modulate = HINT_TINT if key == text and text != "" else Color.WHITE


func _template_id() -> String:
	return TEMPLATE_ID
