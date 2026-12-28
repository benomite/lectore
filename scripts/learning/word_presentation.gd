class_name WordPresentation
extends RefCounted
## La présentation d'un mot de la semaine, la première fois qu'il paraît (#344) : son image peinte, le mot
## en syllabes, une phrase du village qui dit ce qu'il veut dire, et l'astuce pour l'écrire. Tout vient de la
## fiche du mot dans la liste hebdo (docs/05 : `meaning`, `tip`, `picture`) ; le parent n'écrit aucun code.
## Un mot sans image a quand même sa phrase et son astuce ; un mot sans phrase ni astuce n'est pas présenté.

const PICTURE_FOLDER: String = "res://assets/art/mots/"
const SENTENCE_END: Array[String] = [".", "!", "?", "\u2026", ":"]


## La présentation de la fiche `word`, `{}` si elle n'a ni phrase ni astuce.
static func of(word: Dictionary) -> Dictionary:
	var meaning: String = str(word.get("meaning", "")).strip_edges()
	var tip: String = str(word.get("tip", "")).strip_edges()
	if meaning == "" and tip == "":
		return {}
	return {
		"id": str(word.get("id", "")),
		"word": str(word.get("display", word.get("text", ""))),
		"text": str(word.get("text", "")),
		"syllables": PackedStringArray(word.get("syllables", [])),
		"meaning": meaning,
		"tip": tip,
		"picture": str(word.get("picture", "")),
	}


## Les présentations à faire pour `items` (les mots d'une étape) : celles des mots de la semaine
## (`week_words`) dont l'id n'est pas dans `shown`, dans l'ordre, une par mot.
static func due(items: Array, week_words: Array, shown: Array) -> Array[Dictionary]:
	var by_id: Dictionary = {}
	for word: Variant in week_words:
		by_id[ExerciseRequest.item_id_of(word)] = word
	var out: Array[Dictionary] = []
	var seen: Array = shown.duplicate()
	for item: Variant in items:
		var id: String = ExerciseRequest.item_id_of(item)
		if seen.has(id) or not by_id.get(id) is Dictionary:
			continue
		seen.append(id)
		var presentation: Dictionary = of(by_id[id])
		if not presentation.is_empty():
			out.append(presentation)
	return out


## Ce que la voix dit : le mot, sa phrase, son astuce, chacun fini par un point.
static func spoken(presentation: Dictionary) -> String:
	var parts := PackedStringArray()
	for key: String in ["word", "meaning", "tip"]:
		var text: String = str(presentation.get(key, "")).strip_edges()
		if text != "":
			parts.append(text if SENTENCE_END.has(text[-1]) else text + ".")
	return " ".join(parts)


## Les textes que les fiches de `week` font dire (clips de la voix, RoundTexts).
static func spoken_texts(week: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	for word: Variant in week.get("words", []):
		var presentation: Dictionary = of(word as Dictionary)
		if not presentation.is_empty():
			out.append(spoken(presentation))
	return out


## L'image du mot, ou null quand la fiche n'en donne pas (ou qu'elle manque).
static func picture_of(presentation: Dictionary) -> Texture2D:
	var file: String = str(presentation.get("picture", ""))
	if file == "":
		return null
	var path: String = file if file.contains("://") else PICTURE_FOLDER + file
	if path.begins_with("res://"):
		return load(path) as Texture2D if ResourceLoader.exists(path) else null
	var image := Image.new()
	return ImageTexture.create_from_image(image) if image.load(path) == OK else null
