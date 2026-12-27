class_name VillageParty
extends RefCounted

const ROUNDS_PER_WEEK: int = 3
const WORD_PLACEHOLDER: String = "{word}"


static func is_due(rounds_played_in_week: int) -> bool:
	return rounds_played_in_week == ROUNDS_PER_WEEK


static func toasts(characters: Dictionary, week_words: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if week_words.is_empty():
		return out
	var ids: Array = characters.keys()
	ids.sort()
	for id: Variant in ids:
		var data: Dictionary = characters[id]
		var template: String = str(data.get("party", ""))
		if template == "":
			continue
		var word: Dictionary = week_words[out.size() % week_words.size()]
		out.append({"id": str(id), "name": str(data.get("name", "")), "text": template.replace(WORD_PLACEHOLDER, str(word["text"]))})
	return out
