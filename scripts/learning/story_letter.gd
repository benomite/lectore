class_name StoryLetter
extends RefCounted

const PATH: String = "res://data/story.json"
const CHARACTER_PATH: String = "res://data/characters/%s.json"
const WORD_PATTERN: String = "[\\p{L}']+"


static func load_data(path: String = PATH) -> Dictionary:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return data if data is Dictionary else {}


static func story_for(week: String, data: Dictionary) -> Dictionary:
	var stories: Array = data.get("stories", [])
	return stories[week.hash() % stories.size()] if not stories.is_empty() else {}


static func chapter_count(story: Dictionary) -> int:
	return (story.get("chapters", []) as Array).size()


static func fill(template: String, words: Array, first: int) -> String:
	var word: Dictionary = words[first % words.size()]
	var next: Dictionary = words[(first + 1) % words.size()]
	return template.replace("{word}", _written(word)).replace("{next}", _written(next))


static func letter_for(week: String, rounds_played: int, words: Array, data: Dictionary = {}) -> Dictionary:
	var story_data: Dictionary = data if not data.is_empty() else load_data()
	var story: Dictionary = story_for(week, story_data)
	if story.is_empty() or words.is_empty() or rounds_played >= chapter_count(story):
		return {}
	var text: String = fill(str((story["chapters"] as Array)[rounds_played]), words, rounds_played)
	return {
		"author": author_name(str(story.get("author", ""))),
		"text": text,
		"chapter": rounds_played + 1,
		"chapters": chapter_count(story),
		"helped": helped_words(text, words, story_data.get("hard_words", {})),
	}


static func author_name(character_id: String) -> String:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(CHARACTER_PATH % character_id))
	return str((data as Dictionary).get("name", "")) if data is Dictionary else ""


static func helped_words(text: String, words: Array, hard_words: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var lowered: String = text.to_lower()
	var tokens: PackedStringArray = _tokens(lowered)
	for word: Dictionary in words:
		var written: String = str(word["text"]).to_lower()
		if lowered.contains(written) and not _has(out, written):
			out.append({"text": str(word["text"]), "syllables": word.get("syllables", [])})
	for hard: String in hard_words:
		if tokens.has(hard) and not _has(out, hard):
			out.append({"text": hard, "syllables": hard_words[hard]})
	return out


static func unexplained_words(text: String, words: Array, data: Dictionary) -> PackedStringArray:
	var known: Array = data.get("known_words", [])
	var helped: Array[Dictionary] = helped_words(text, words, data.get("hard_words", {}))
	var out := PackedStringArray()
	for token: String in _tokens(text.to_lower()):
		if not known.has(token) and not _is_in_helped(helped, token):
			out.append(token)
	return out


static func spoken_texts(data: Dictionary, words: Array) -> PackedStringArray:
	var out := PackedStringArray()
	if words.is_empty():
		return out
	for story: Variant in data.get("stories", []):
		for chapter: Variant in (story as Dictionary).get("chapters", []):
			for first: int in words.size():
				out.append(fill(str(chapter), words, first))
	for hard: Variant in (data.get("hard_words", {}) as Dictionary).keys():
		out.append(str(hard))
	return out


static func _written(word: Dictionary) -> String:
	return str(word.get("display", word["text"]))


static func _has(helped: Array[Dictionary], lowered_text: String) -> bool:
	for entry: Dictionary in helped:
		if str(entry["text"]).to_lower() == lowered_text:
			return true
	return false


static func _is_in_helped(helped: Array[Dictionary], token: String) -> bool:
	for entry: Dictionary in helped:
		for part: String in _tokens(str(entry["text"]).to_lower()):
			if token == part or token.ends_with("'" + part):
				return true
	return false


static func _tokens(lowered: String) -> PackedStringArray:
	var regex := RegEx.new()
	regex.compile(WORD_PATTERN)
	var out := PackedStringArray()
	for found: RegExMatch in regex.search_all(lowered):
		out.append(found.get_string())
	return out
