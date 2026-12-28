class_name LivingSentence
extends RefCounted

const TEMPLATE: String = "living_sentence"
const VERBS: Dictionary = {"avoir": "être", "être": "avoir"}


static func items_from_rule(rule: Dictionary) -> Array[Dictionary]:
	var living: Dictionary = rule.get("living", {})
	var hints: Dictionary = living.get("hints", {})
	var items: Array[Dictionary] = []
	for scene: Dictionary in living.get("scenes", []):
		for verb: String in VERBS:
			items.append(_item(str(rule.get("id", "")), scene, verb, str(hints[verb])))
	return items


static func build(item: Dictionary, seed: int) -> Dictionary:
	return MissingWord.build(item, 0, seed)


static func verb_of(item: Dictionary, chosen: String) -> String:
	var verb: String = item["infinitive"]
	return verb if chosen == item["answer"] else str(VERBS[verb])


static func spoken_texts(rule: Dictionary) -> PackedStringArray:
	var texts := PackedStringArray()
	for item: Dictionary in items_from_rule(rule):
		texts.append_array(PackedStringArray([item["clue"], item["hint"], MissingWord.filled(item["text"], item["answer"])]))
	return texts


static func _item(rule_id: String, scene: Dictionary, verb: String, hint: String) -> Dictionary:
	var told: Dictionary = scene[verb]
	var text: String = "%s %s." % [MissingWord.BLANK, scene["thing"]]
	var answer: String = told["words"]
	return {
		"id": WeekImport.make_id(MissingWord.filled(text, answer)),
		"rule_id": rule_id,
		"infinitive": verb,
		"form": told["form"],
		"figure": scene["figure"],
		"clue": told["clue"],
		"text": text,
		"answer": answer,
		"decoys": PackedStringArray([scene[VERBS[verb]]["words"]]),
		"hint": hint,
	}
