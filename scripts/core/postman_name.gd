class_name PostmanName
extends RefCounted

const PLACEHOLDER: String = "{prenom}"
const FALLBACK: String = "le facteur"
const SENTENCE_ENDS: String = ".!?…"

static var first_name: String = ""


static func fill(text: String) -> String:
	var out: String = ""
	var rest: String = text
	var at: int = rest.find(PLACEHOLDER)
	while at >= 0:
		out += rest.substr(0, at)
		out += _replacement(_starts_sentence(out))
		rest = rest.substr(at + PLACEHOLDER.length())
		at = rest.find(PLACEHOLDER)
	return out + rest


static func fill_data(data: Variant) -> Variant:
	if data is String:
		return fill(data)
	if data is Array:
		return (data as Array).map(fill_data)
	if data is Dictionary:
		var out: Dictionary = {}
		for key: Variant in data:
			out[key] = fill_data(data[key])
		return out
	return data


static func _replacement(at_sentence_start: bool) -> String:
	var chosen: String = first_name.strip_edges()
	if chosen != "":
		return chosen
	if at_sentence_start:
		return FALLBACK[0].to_upper() + FALLBACK.substr(1)
	return FALLBACK


static func _starts_sentence(before: String) -> bool:
	var trimmed: String = before.rstrip(" ")
	return trimmed == "" or SENTENCE_ENDS.contains(trimmed[-1])
