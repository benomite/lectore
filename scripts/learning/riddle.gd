class_name Riddle
extends RefCounted

const TEMPLATE: String = "riddle"
const LINES: PackedStringArray = ["avoir", "être"]
const GUESS_STEP: int = 2
const RIDDLES_PER_DELIVERY: int = 2
const ITEMS_PER_RIDDLE: int = 3


static func items_from_rule(rule: Dictionary) -> Array[Dictionary]:
	var items: Array[Dictionary] = []
	for riddle: Dictionary in _riddles_of(rule):
		items.append_array(_items_of(rule, riddle))
	return items


static func delivery(rule: Dictionary, rng: RandomNumberGenerator, played: Array) -> Array[Dictionary]:
	var waiting: Array[Dictionary] = _riddles_of(rule)
	var met: PackedStringArray = _forms_met(rule, played)
	var items: Array[Dictionary] = []
	for nth: int in mini(RIDDLES_PER_DELIVERY, waiting.size()):
		var next: Dictionary = _freshest(rule, waiting, rng, played, met)
		waiting.erase(next)
		for verb: String in LINES:
			met.append(next[verb]["answer"])
		items.append_array(_items_of(rule, next))
	return items


static func build(item: Dictionary, seed: int) -> Dictionary:
	return MissingWord.build(item, 0, seed)


static func is_guess(item: Dictionary) -> bool:
	return item["step"] == GUESS_STEP


static func spoken_texts(rule: Dictionary) -> PackedStringArray:
	var told: Dictionary = rule["riddles"]
	var texts := PackedStringArray([told["opening"]])
	for item: Dictionary in items_from_rule(rule):
		texts.append_array(PackedStringArray([item["hint"], MissingWord.spoken_blank(item["text"])]))
		for word: String in PackedStringArray([item["answer"]]) + (item["decoys"] as PackedStringArray):
			texts.append(MissingWord.filled(item["text"], word))
	return texts


static func _riddles_of(rule: Dictionary) -> Array[Dictionary]:
	var riddles: Array[Dictionary] = []
	riddles.assign((rule.get("riddles", {}) as Dictionary).get("creatures", []))
	return riddles


static func _items_of(rule: Dictionary, riddle: Dictionary) -> Array[Dictionary]:
	var told: Dictionary = rule["riddles"]
	var found: PackedStringArray = []
	var items: Array[Dictionary] = []
	for verb: String in LINES:
		var line: Dictionary = riddle[verb]
		var clue: String = told["opening"] if found.is_empty() else "\n".join(found)
		var item: Dictionary = _item(rule, riddle, items.size(), clue, line["text"], line["answer"], PackedStringArray(line["decoys"]))
		item["infinitive"] = verb
		item["form"] = line["answer"]
		item["hint"] = rule["gaps"]["hints"][line["answer"]]
		items.append(item)
		found.append(MissingWord.filled(line["text"], line["answer"]))
	items.append(_guess(rule, riddle, "\n".join(found)))
	return items


static func _guess(rule: Dictionary, riddle: Dictionary, clue: String) -> Dictionary:
	var painting_of: Dictionary = {riddle["name"]: riddle["painting"]}
	for other: Dictionary in _riddles_of(rule):
		if (riddle["guess"]["decoys"] as Array).has(other["painting"]):
			painting_of[other["name"]] = other["painting"]
	var decoys := PackedStringArray(painting_of.keys().slice(1))
	var item: Dictionary = _item(rule, riddle, GUESS_STEP, clue, riddle["guess"]["text"], riddle["name"], decoys)
	item["hint"] = rule["riddles"]["hint"]
	item["painting_of"] = painting_of
	return item


static func _item(rule: Dictionary, riddle: Dictionary, step: int, clue: String, text: String, answer: String, decoys: PackedStringArray) -> Dictionary:
	return {
		"id": WeekImport.make_id(MissingWord.filled(text, answer)),
		"rule_id": rule["id"],
		"creature": riddle["painting"],
		"step": step,
		"clue": clue,
		"text": text,
		"answer": answer,
		"decoys": decoys,
	}


static func _forms_met(rule: Dictionary, played: Array) -> PackedStringArray:
	var met: PackedStringArray = []
	for item: Dictionary in items_from_rule(rule):
		if item.has("form") and played.has(item["id"]):
			met.append(item["form"])
	return met


static func _freshest(rule: Dictionary, waiting: Array[Dictionary], rng: RandomNumberGenerator, played: Array, met: PackedStringArray) -> Dictionary:
	var best: Dictionary = {}
	var best_freshness: float = -1.0
	for riddle: Dictionary in waiting:
		var never_played: bool = not played.has(_items_of(rule, riddle)[GUESS_STEP]["id"])
		var new_forms: int = Array(LINES).filter(func(verb: String) -> bool: return not met.has(riddle[verb]["answer"])).size()
		var freshness: float = (10.0 if never_played else 0.0) + new_forms + rng.randf()
		if freshness > best_freshness:
			best = riddle
			best_freshness = freshness
	return best
