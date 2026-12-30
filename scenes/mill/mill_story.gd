class_name MillStory
extends RefCounted

signal read_for_the_first_time(text_id: String)

const TEXTS_PATH: String = "res://data/mill/texts.json"
const SAVE_FILE: String = "mill.json"
const SMALL_TALK: Array[String] = ["walk_around", "hidden_words", "stopped_playing"]
const REMARKS: Array[String] = ["pond_full", "boat", "bell", "wheel"]
const WASHES: Dictionary = {
	"jeanne": Palette.TERRACOTTA, "aubin": Palette.OCHRE, "louise": Palette.RIVER_BLUE, "noe": Palette.LINDEN, "printed": Palette.SEPIA, "carved": Palette.OCHRE,
}

static var texts: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TEXTS_PATH))["texts"]
static var spoken: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TEXTS_PATH))["louise"]

var already_read: Array[String] = []

var _done: Dictionary = {}
var _remarks: Array[String] = []
var _next_small_talk: int = 0


func read(text_id: String) -> void:
	if text_id not in already_read:
		already_read.append(text_id)
		read_for_the_first_time.emit(text_id)


func has(deed: StringName) -> bool:
	return _done.has(String(deed))


func note(deed: StringName) -> void:
	_done[String(deed)] = true


func louise_notices(event: String) -> void:
	if not _done.has("noticed_" + event):
		_done["noticed_" + event] = true
		_remarks.append(event)


func has_something_to_exclaim() -> bool:
	return not _remarks.is_empty() and has(&"letter_given")


func exclaims() -> String:
	return spoken[_remarks.pop_front()]


func louise_answers() -> PackedStringArray:
	if not has(&"letter_given"):
		note(&"letter_given")
		return [spoken["surprise"], spoken["no_glasses"]]
	if has(&"last_word") and not has(&"last_word_given"):
		note(&"last_word_given")
		_remarks.clear()
		return [spoken["receives"], spoken["glasses"], spoken["voice"]]
	if has(&"last_word_given") and not has(&"reply"):
		note(&"reply")
		return [spoken["asks"]]
	if has(&"reply"):
		return [spoken["stays"]]
	if has_something_to_exclaim():
		return [exclaims()]
	if "word_6" in already_read and not has(&"told_the_sixth"):
		note(&"told_the_sixth")
		return [spoken["sixth_word"]]
	var line: String = spoken[SMALL_TALK[_next_small_talk]]
	_next_small_talk = (_next_small_talk + 1) % SMALL_TALK.size()
	return [line]


func to_dict() -> Dictionary:
	return {"read": already_read, "done": _done.keys(), "remarks": _remarks}


func from_dict(saved: Dictionary) -> void:
	already_read.assign(saved.get("read", []))
	_remarks.assign(saved.get("remarks", []))
	for deed: String in saved.get("done", []):
		_done[deed] = true


static func pages_of(text_id: String) -> Array[Dictionary]:
	var pages: Array[Dictionary] = []
	for words: String in texts[text_id]["pages"]:
		pages.append({"words": words, "hand": texts[text_id]["hand"]})
	return pages
