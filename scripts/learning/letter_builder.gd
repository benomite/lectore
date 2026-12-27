class_name LetterBuilder
extends RefCounted
## La lettre de la grande livraison (docs/02) : un habitant dicte une courte lettre dont les blancs
## sont les mots de la semaine. Le texte vient de phrases à trous génériques (data/letters/lettre.json) :
## aucune lettre n'est écrite à la main pour une semaine. Logique pure.
##
## Une phrase : { "template": String (avec `{word}` pour le mot de la semaine), "word_id": String }.
## Chaque phrase fait 10 mots au plus (contrainte d'écriture de docs/02) et porte un seul mot.
## La lettre est courte : 4 à 6 phrases, d'où `MAX_SENTENCES` mots au plus (voir SessionPlanner).

const PLACEHOLDER: String = "{word}"
const MAX_WORDS_PER_SENTENCE: int = 10
const MAX_SENTENCES: int = 5
const KIND_WORD: String = "word"
const KIND_PHRASE: String = "phrase"


## Les phrases de la lettre, dans l'ordre : une par mot, la première ouvre la lettre, la dernière la clôt.
## `words` : les mots (Dictionary avec `id`, ou ids) ; `letter` : le JSON de data/letters, dont chaque
## série de gabarits nomme la nature du mot qu'elle accueille (`word` : « le mot X », `phrase` : « l'expression X »).
static func sentences(letter: Dictionary, words: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i: int in words.size():
		var templates: Dictionary = letter.get(kind_of(words[i]), {})
		out.append({"template": _template_at(templates, i, words.size()), "word_id": ExerciseRequest.item_id_of(words[i])})
	return out


## `phrase` pour un mot de plusieurs mots (« il faut »), `word` sinon.
static func kind_of(word: Variant) -> String:
	var text: String = str((word as Dictionary).get("text", "")) if word is Dictionary else ""
	return KIND_PHRASE if text.contains(" ") else KIND_WORD


static func _template_at(templates: Dictionary, index: int, count: int) -> String:
	var frames: Array = templates.get("frames", [])
	if index == 0 and str(templates.get("first", "")) != "":
		return str(templates["first"])
	if index == count - 1 and str(templates.get("last", "")) != "":
		return str(templates["last"])
	if not frames.is_empty():
		return str(frames[maxi(0, index - 1) % frames.size()])
	return PLACEHOLDER + "."


## La phrase avec `word` à la place du blanc.
static func render(sentence: Dictionary, word: String) -> String:
	return str(sentence["template"]).replace(PLACEHOLDER, word)


## Le nombre de mots de la phrase, le mot du blanc compté pour un seul.
static func word_count(sentence: Dictionary) -> int:
	return render(sentence, "x").split(" ", false).size()
