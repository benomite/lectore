class_name RuleLesson
extends RefCounted
## La leçon d'une règle (#340) : ce que l'enfant voit et entend avant de jouer la règle de la semaine, lu dans
## le champ `lesson` du JSON de la règle (le parent ne touche jamais au code). Une règle sans `lesson` n'a pas
## de leçon : le jeu n'invente pas de contenu pédagogique. La leçon complète s'ouvre avant la première livraison de la semaine, se
## rouvre à volonté ; les tournées suivantes n'ouvrent que le rappel (1 à 3 lignes).
##
## Une étape est ce que montre un écran : `{ heading, lines: [{ text, example, say }], say }`. Une ligne de
## la leçon complète arrive à chaque étape, les précédentes de sa page restent affichées ; le rappel tient
## en une seule étape. `say` est ce que le bouton de lecture dit de la ligne, ou de l'étape.

const TEACHER: String = "mila_bibliothecaire"
const FULL: String = "full"
const REMINDER: String = "reminder"
## Débit de la voix, et durée au-delà de laquelle la leçon complète n'est plus « courte ».
const WORDS_PER_SECOND: float = 2.5
const MAX_SECONDS: float = 60.0
const MAX_REMINDER_LINES: int = 3


## La leçon qu'ouvre une tournée selon le nombre de tournées déjà jouées cette semaine.
static func mode_for(rounds_played_this_week: int) -> String:
	return FULL if rounds_played_this_week == 0 else REMINDER


## Vrai si la règle porte les données d'une leçon (champ `lesson`).
static func has_lesson(rule: Dictionary) -> bool:
	return rule.has("lesson")


## Les étapes de la leçon ; aucune pour une règle sans `lesson`.
static func steps(rule: Dictionary, mode: String) -> Array[Dictionary]:
	if not has_lesson(rule):
		return []
	return _reminder_steps(rule) if mode == REMINDER else _full_steps(rule)


## Combien de secondes la voix met à dire toutes les étapes.
static func seconds_to_say(lesson_steps: Array[Dictionary]) -> float:
	var words: int = 0
	for step: Dictionary in lesson_steps:
		words += str(step["say"]).split(" ", false).size()
	return words / WORDS_PER_SECOND


## Tous les textes que la leçon fait dire ou montre, pour que leurs clips de voix soient générés (RoundTexts).
static func texts(rule: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	for mode: String in [FULL, REMINDER]:
		for step: Dictionary in steps(rule, mode):
			out.append(str(step["heading"]))
			for line: Dictionary in step["lines"]:
				out.append(str(line["text"]))
				out.append(str(line["example"]))
			out.append(str(step["say"]))
	return PackedStringArray(Array(out).filter(func(text: String) -> bool: return text != ""))


## Les erreurs du champ `lesson` d'une règle, en français pour le parent.
static func errors(lesson: Variant) -> PackedStringArray:
	var found := PackedStringArray()
	if not lesson is Dictionary:
		found.append("La leçon (« lesson ») doit être un objet.")
		return found
	var data: Dictionary = lesson
	var pages: Variant = data.get("pages")
	if not (pages is Array and not (pages as Array).is_empty()):
		found.append("La leçon doit avoir au moins une page (« pages »).")
	else:
		for page: Variant in pages:
			found += _page_errors(page)
	var reminder: Variant = data.get("reminder")
	if not (reminder is Array and not (reminder as Array).is_empty() and (reminder as Array).size() <= MAX_REMINDER_LINES):
		found.append("Le rappel de la leçon (« reminder ») doit avoir de 1 à %d lignes." % MAX_REMINDER_LINES)
	else:
		for line: Variant in reminder:
			if not _is_text(line):
				found.append("Une ligne du rappel de la leçon est vide.")
	return found


static func _page_errors(page: Variant) -> PackedStringArray:
	var found := PackedStringArray()
	if not (page is Dictionary and _is_text((page as Dictionary).get("title")) and (page as Dictionary).get("lines") is Array and not ((page as Dictionary)["lines"] as Array).is_empty()):
		found.append("Chaque page de la leçon doit avoir un « title » et des « lines ».")
		return found
	for line: Variant in (page as Dictionary)["lines"]:
		if not (line is Dictionary and _is_text((line as Dictionary).get("text")) and (not (line as Dictionary).has("example") or _is_text((line as Dictionary)["example"]))):
			found.append("Chaque ligne de la leçon doit avoir un « text », et un « example » s'il y en a un.")
	return found


static func _is_text(value: Variant) -> bool:
	return value is String and not (value as String).strip_edges().is_empty()


static func _full_steps(rule: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for page: Dictionary in _pages(rule):
		var lines: Array[Dictionary] = []
		for raw: Dictionary in page["lines"]:
			lines.append(_line(str(raw["text"]), str(raw.get("example", ""))))
			out.append({"heading": str(page["title"]), "lines": lines.duplicate(), "say": str(lines.back()["say"])})
	return out


static func _reminder_steps(rule: Dictionary) -> Array[Dictionary]:
	var lines: Array[Dictionary] = []
	var spoken := PackedStringArray()
	var texts_to_say: Array = _reminder(rule)
	var pictures: Array = (rule["lesson"] as Dictionary).get("reminder_pictures", [])
	for i: int in texts_to_say.size():
		var line: Dictionary = _line(str(texts_to_say[i]), "")
		line["picture"] = str(pictures[i]) if i < pictures.size() else ""
		lines.append(line)
		spoken.append(str(texts_to_say[i]))
	return [{"heading": str(rule.get("title", "")), "lines": lines, "say": " ".join(spoken)}]


static func _line(text: String, example: String) -> Dictionary:
	return {"text": text, "example": example, "say": text if example == "" else "%s. %s" % [text, example]}


static func _pages(rule: Dictionary) -> Array:
	return (rule.get("lesson", {}) as Dictionary).get("pages", [])


static func _reminder(rule: Dictionary) -> Array:
	return (rule.get("lesson", {}) as Dictionary).get("reminder", [])
