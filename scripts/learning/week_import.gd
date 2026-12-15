class_name WeekImport
extends RefCounted
## Import rapide de la liste hebdo : texte (docs/05) -> dictionnaire JSON valide.
## Logique pure, sans accès disque (testable sans le jeu).

const ACCENTS: Dictionary = {
	"à": "a", "â": "a", "ä": "a", "é": "e", "è": "e", "ê": "e", "ë": "e",
	"î": "i", "ï": "i", "ô": "o", "ö": "o", "ù": "u", "û": "u", "ü": "u",
	"ç": "c", "ÿ": "y", "œ": "oe", "æ": "ae",
}


## Identifiant stable : texte en minuscules, sans accents, tout ce qui n'est pas
## a-z ou 0-9 devient `_`. Ne dépend ni de la position ni des autres mots.
static func make_id(text: String) -> String:
	var out: String = ""
	for ch in text.strip_edges().to_lower():
		if ACCENTS.has(ch):
			out += ACCENTS[ch]
		elif (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9"):
			out += ch
		elif not out.ends_with("_"):
			out += "_"
	return out.trim_prefix("_").trim_suffix("_")


## Numéro de semaine ISO « AAAA-Wss » d'une date.
static func iso_week(year: int, month: int, day: int) -> String:
	var unix: int = Time.get_unix_time_from_datetime_dict({"year": year, "month": month, "day": day, "hour": 12, "minute": 0, "second": 0})
	var days: int = unix / 86400
	var weekday: int = (days + 3) % 7 # 0 = lundi (le 1970-01-01 était un jeudi)
	var thursday: int = days - weekday + 3
	var thursday_date: Dictionary = Time.get_date_dict_from_unix_time(thursday * 86400)
	var jan1: int = Time.get_unix_time_from_datetime_dict({"year": thursday_date["year"], "month": 1, "day": 1, "hour": 12, "minute": 0, "second": 0}) / 86400
	var week: int = (thursday - jan1) / 7 + 1
	return "%04d-W%02d" % [thursday_date["year"], week]


## Convertit le texte de saisie rapide. `week` = « AAAA-Wss », `created_at` = date ISO.
## Découpage syllabique provisoire : un bloc par mot (le vrai découpage vient de P1-02,
## le parent peut le corriger).
static func parse(text: String, week: String, created_at: String) -> Dictionary:
	var rule_id: String = ""
	var words: Array = []
	var seen: Dictionary = {}
	for raw in text.replace("\r", "").split("\n"):
		var line: String = raw.strip_edges()
		if line == "" or line.begins_with("#"):
			continue
		var lower: String = line.to_lower()
		if lower.begins_with("règle:") or lower.begins_with("regle:"):
			rule_id = make_id(line.substr(line.find(":") + 1))
			continue
		var id: String = make_id(line)
		if id == "" or seen.has(id):
			continue
		seen[id] = true
		var syllables: Array = []
		for part in line.split(" ", false):
			syllables.append(part)
		words.append({"id": id, "text": line, "syllables": syllables})
	var result: Dictionary = {"version": 1, "week": week, "created_at": created_at}
	if rule_id != "":
		result["rule_id"] = rule_id
	result["words"] = words
	return result
