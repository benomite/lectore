class_name MillStory
extends RefCounted

signal read_for_the_first_time(text_id: String)

const TEXTS_PATH: String = "res://data/mill/texts.json"
const SAVE_FILE: String = "mill.json"
const SMALL_TALK: Array[String] = ["walk_around", "hidden_words", "stopped_playing"]
const WASHES: Dictionary = {
	"jeanne": Palette.TERRACOTTA, "aubin": Palette.OCHRE, "louise": Palette.RIVER_BLUE, "noe": Palette.LINDEN, "printed": Palette.SEPIA, "carved": Palette.OCHRE,
}

static var texts: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TEXTS_PATH))["texts"]
static var acted: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TEXTS_PATH))["louise"]

var already_read: Array[String] = []

var _done: Dictionary = {}
var _remarks: Array[String] = []
var _next_small_talk: int = 0
var _way_already_told: String = ""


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
	return _remarks.pop_front()


func has_met_louise() -> bool:
	return has(&"greeted") or has(&"letter_given")


func louise_greets() -> String:
	note(&"greeted")
	return "surprise"


func louise_answers(works: MillWorks) -> PackedStringArray:
	if not has(&"letter_given"):
		note(&"letter_given")
		if "word_1" not in already_read:
			_remarks.append("go_word_1")
		return ["no_glasses"] if has(&"greeted") else [louise_greets(), "no_glasses"]
	if has(&"last_word") and not has(&"last_word_given"):
		note(&"last_word_given")
		_remarks.clear()
		return ["receives", "glasses", "voice"]
	if has(&"last_word_given") and not has(&"reply"):
		note(&"reply")
		return ["asks"]
	if has(&"reply"):
		return ["stays"]
	if has_something_to_exclaim():
		return [exclaims()]
	if "word_6" in already_read and not has(&"told_the_sixth"):
		note(&"told_the_sixth")
		return ["sixth_word"]
	var way: String = the_way_on(works)
	if way != _way_already_told:
		_way_already_told = way
		return [way]
	_way_already_told = ""
	var line: String = SMALL_TALK[_next_small_talk]
	_next_small_talk = (_next_small_talk + 1) % SMALL_TALK.size()
	return [line]


func the_way_on(works: MillWorks) -> String:
	for word: String in ["word_1", "word_2", "word_3"]:
		if word not in already_read:
			return "go_" + word
	if "word_4" not in already_read:
		if works.is_meadow_dry():
			return "go_word_4"
		if not has(&"crank"):
			return "go_crank"
		return "go_crank_left" if works.crank_on == "big_gate" and works.small_gate_open else "go_small_gate"
	for text_id: String in ["word_5", "word_6", "loft_notebook"]:
		if text_id not in already_read:
			return "go_" + text_id
	if not works.is_turning():
		return _what_the_wheel_waits_for(works)
	return "go_basket" if works.gear_is_whole else "go_gear"


static func _what_the_wheel_waits_for(works: MillWorks) -> String:
	if not works.big_gate_open:
		return "go_crank_left" if works.crank_on == "small_gate" else "go_wheel"
	if works.pond_level < MillWorks.REACHES_THE_WHEEL:
		return "water_missing"
	return "wheel_held" if works.brake_on else "go_wheel"


func in_the_bag(works: MillWorks) -> Array[StringName]:
	var things: Array[StringName] = []
	if not already_read.is_empty():
		things.append(&"notebook")
	if has(&"crank") and works.crank_on.is_empty():
		things.append(&"crank")
	if has(&"cog") and not works.gear_is_whole:
		things.append(&"cog")
	return things


func to_dict() -> Dictionary:
	return {"read": already_read, "done": _done.keys(), "remarks": _remarks}


func from_dict(saved: Dictionary) -> void:
	already_read.assign(saved.get("read", []).filter(func(text_id: String) -> bool: return texts.has(text_id)))
	_remarks.assign(saved.get("remarks", []).filter(func(remark: String) -> bool: return acted.has(remark)))
	for deed: String in saved.get("done", []):
		_done[deed] = true


static func pages_of(text_id: String) -> Array[Dictionary]:
	var pages: Array[Dictionary] = []
	for words: String in texts[text_id]["pages"]:
		pages.append({"words": words, "hand": texts[text_id]["hand"]})
	return pages
