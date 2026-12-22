class_name TrickyPart
extends SpellingChoice
## Gabarit `tricky_part` « Le piège seul » (docs/02) : « chap _ _ _ », le mot est presque écrit,
## seul le passage difficile manque. L'enfant choisit le bon morceau parmi trois (eau, o, aux).

const TEMPLATE_ID: String = "tricky_part"


func _make_question(word: Dictionary, seed: int) -> Dictionary:
	return SpellingPuzzle.build_tricky_part(word, request.help_level, seed)


func _prompt_text() -> String:
	return str(question["blank"])


func _template_id() -> String:
	return TEMPLATE_ID
