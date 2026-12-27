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


## Les phrases de la lettre, dans l'ordre : une par mot, la première ouvre la lettre, la dernière la clôt.
## `words` : les mots (Dictionary avec `id`, ou ids) ; `letter` : le JSON de data/letters.
static func sentences(letter: Dictionary, words: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var frames: Array = letter.get("frames", [])
	for i: int in words.size():
		var template: String
		if i == 0 and str(letter.get("first", "")) != "":
			template = str(letter["first"])
		elif i == words.size() - 1 and str(letter.get("last", "")) != "":
			template = str(letter["last"])
		elif not frames.is_empty():
			template = str(frames[maxi(0, i - 1) % frames.size()])
		else:
			template = PLACEHOLDER + "."
		out.append({"template": template, "word_id": ExerciseRequest.item_id_of(words[i])})
	return out


## La phrase avec `word` à la place du blanc.
static func render(sentence: Dictionary, word: String) -> String:
	return str(sentence["template"]).replace(PLACEHOLDER, word)


## Le nombre de mots de la phrase, le mot du blanc compté pour un seul.
static func word_count(sentence: Dictionary) -> int:
	return render(sentence, "x").split(" ", false).size()
