class_name OddOneOut
extends SpellingChoice
## Gabarit `odd_one_out` « Le bon mot parmi les intrus » (docs/02) : trois colis portent
## « chapeau », « chapo », « chapaux » ; l'enfant entend le mot et livre le bon colis.
## Le mot n'est pas écrit dans la consigne : il est lu à voix haute, l'enfant le cherche des yeux.

const TEMPLATE_ID: String = "odd_one_out"


func _make_question(word: Dictionary, seed: int) -> Dictionary:
	return SpellingPuzzle.build_odd_one_out(word, request.help_level, seed)


func _template_id() -> String:
	return TEMPLATE_ID
