extends "res://scenes/exercises/wet_letter/wet_letter.gd"
## Gabarit `missing_word` (docs/02) : « Le mot envolé ». Un mot manque dans la lettre d'un
## habitant (« Papi Gaston ___ un grand potager. ») ; l'enfant choisit parmi deux ou trois mots
## qui se confondent (a / est, a / à, est / et) et le bon mot remplit le trou.
##
## Items : des Dictionary de MissingWord.items_from_rule() (champ `gaps` d'une règle).
## La phrase se lit avant (le trou en suspens) et après (complète) ; chaque étiquette de choix se
## lit dans sa phrase. Une erreur : l'habitant réagit, la phrase est relue, puis l'indice de la
## bonne réponse (« On peut dire « avait » ? Alors c'est « a ». »), et l'enfant réessaie.


func _present(seed: int) -> void:
	question = MissingWord.build(_item, request.help_level, seed)
	_hint.conceal()
	_drops.hide()


func _show_explanation() -> void:
	_show_hint(str(question.get("hint", "")))


func _reread(_item_id: String) -> void:
	_say_later(str(context_lines.get("hint", "")))
	_say_later(question["prompt"])
	if not _hint.is_concealed():
		_say_later(_hint.text)


func _choice_syllables(text: String) -> PackedStringArray:
	return Syllabifier.split(text)


func _choice_reading(text: String) -> String:
	return MissingWord.filled(question["sentence_blank"], text)


func _items_of(rule: Dictionary) -> Array[Dictionary]:
	return MissingWord.items_from_rule(rule)


func _template_id() -> String:
	return MissingWord.TEMPLATE
