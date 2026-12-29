class_name ParentReport
extends RefCounted
## Données de l'écran parent « Suivi » (docs/06-espace-parent.md).
## Logique pure, sans interface : on lui donne les fiches de mots (progress.json), l'historique
## des tournées (`SaveStore.read_history`) et les ids de la semaine ; elle rend des Dictionaries.

const ACQUIRED: String = "acquired"
const IN_PROGRESS: String = "in_progress"
const RESISTING: String = "resisting"

## Un mot non acquis résiste à partir de ce niveau d'aide…
const RESISTING_HELP: int = 2
## … ou à partir de ce nombre d'échecs parmi ses dernières entrées d'historique.
const RESISTING_FAILURES: int = 2
const RESISTING_WINDOW: int = 3
## Nombre de dates de réussites du premier coup gardées.
const FIRST_TRY_DATES_MAX: int = 3


## Un rapport par mot de `word_ids` (dans cet ordre) ; `records` : id du mot → fiche.
## Un mot jamais joué n'a pas de fiche : il est « en cours », étape `hear`.
static func week_words(word_ids: Array, records: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for word_id: Variant in word_ids:
		var record: Variant = records.get(str(word_id), {})
		out.append(word_report(str(word_id), record if record is Dictionary else {}))
	return out


## `{id, status, stage, first_try_dates, errors}` pour un mot.
## - `first_try_dates` : les dates des dernières réussites du premier coup, de la plus récente
##   à la plus ancienne (3 au plus).
## - `errors` : `[{answer, count}]`, les mauvaises réponses de la clé `wrong`, les plus fréquentes d'abord.
static func word_report(word_id: String, record: Dictionary) -> Dictionary:
	return {
		"id": word_id,
		"status": status_of(record),
		"stage": str(record.get("stage", WordProgress.STAGES[0])),
		"first_try_dates": first_try_dates(record),
		"errors": typical_errors(record),
	}


static func status_of(record: Dictionary) -> String:
	if str(record.get("stage", "")) == "mastered":
		return ACQUIRED
	if int(record.get("help_level", 0)) >= RESISTING_HELP:
		return RESISTING
	var history: Array = _history(record)
	var failures: int = 0
	for i: int in range(maxi(history.size() - RESISTING_WINDOW, 0), history.size()):
		var entry: Variant = history[i]
		if entry is Dictionary and entry.get("success", true) == false:
			failures += 1
	return RESISTING if failures >= RESISTING_FAILURES else IN_PROGRESS


static func first_try_dates(record: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var history: Array = _history(record)
	for i: int in range(history.size() - 1, -1, -1):
		var entry: Variant = history[i]
		if not entry is Dictionary:
			continue
		if entry.get("success", false) == true and int(entry.get("attempts", 1)) <= 1:
			out.append(str(entry.get("date", "")))
			if out.size() >= FIRST_TRY_DATES_MAX:
				break
	return out


static func typical_errors(record: Dictionary) -> Array[Dictionary]:
	var counts: Dictionary = {}
	var order: Array[String] = []
	for entry: Variant in _history(record):
		if not entry is Dictionary:
			continue
		var wrong: Variant = entry.get("wrong", [])
		var answers: Array = wrong if wrong is Array else [wrong]
		for answer: Variant in answers:
			var text: String = str(answer)
			if text == "":
				continue
			if not counts.has(text):
				counts[text] = 0
				order.append(text)
			counts[text] += 1
	var out: Array[Dictionary] = []
	for text: String in order:
		out.append({"answer": text, "count": counts[text]})
	# Tri stable par fréquence : à égalité, la première rencontrée reste devant.
	var indexed: Array[Dictionary] = out.duplicate()
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a["count"] != b["count"]:
			return a["count"] > b["count"]
		return indexed.find(a) < indexed.find(b))
	return out


## Comment l'enfant s'en sort sur une règle de conjugaison : `{first_try, after_hint}`, les formes
## trouvées du premier coup et celles trouvées après un indice, telles que le jeu les montre
## (« nous sommes », ou la phrase à trou complétée). `results` : les résultats de la semaine
## (`ExerciseResult.to_dict`), dans l'ordre de jeu ; un item joué deux fois compte pour sa dernière
## fois, et un item dont la réponse a été montrée n'est dans aucune des deux listes.
static func rule_report(rule: Dictionary, results: Array) -> Dictionary:
	var labels: Dictionary = rule_labels(rule)
	var last: Dictionary = {}
	for result: Variant in results:
		if result is Dictionary and labels.has(str(result.get("item_id", ""))):
			last[str(result["item_id"])] = result
	var first_try: Array[String] = []
	var after_hint: Array[String] = []
	for id: String in last:
		var result: Dictionary = last[id]
		if result.get("success", false) != true:
			continue
		(first_try if int(result.get("attempts", 1)) <= 1 else after_hint).append(labels[id])
	return {"first_try": first_try, "after_hint": after_hint}


## Les items d'une règle de conjugaison, tous gabarits confondus : id → ce que le jeu en montre.
static func rule_labels(rule: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for item: Dictionary in ConjugationChoice.items_from_rule(rule):
		out[item["id"]] = ConjugationChoice.phrase(item)
	var verbs_in_riddles: Array[Dictionary] = Riddle.items_from_rule(rule).filter(func(item: Dictionary) -> bool: return not Riddle.is_guess(item))
	for item: Dictionary in MissingWord.items_from_rule(rule) + LivingSentence.items_from_rule(rule) + verbs_in_riddles:
		out[item["id"]] = MissingWord.filled(item["text"], item["answer"])
	return out


## Tournées et temps de jeu par semaine : `[{week, rounds, duration_s}]`, la plus récente d'abord.
## La semaine en cours y figure toujours, même sans tournée.
static func weekly_totals(history: Array, current_week: String) -> Array[Dictionary]:
	var by_week: Dictionary = {}
	if current_week != "":
		by_week[current_week] = {"week": current_week, "rounds": 0, "duration_s": 0.0}
	for entry: Variant in history:
		if not entry is Dictionary:
			continue
		var week: String = str(entry.get("week", ""))
		if week == "":
			continue
		if not by_week.has(week):
			by_week[week] = {"week": week, "rounds": 0, "duration_s": 0.0}
		by_week[week]["rounds"] += 1
		by_week[week]["duration_s"] += float(entry.get("duration_s", 0.0))
	var out: Array[Dictionary] = []
	for week: String in by_week:
		out.append(by_week[week])
	# Les semaines « AAAA-Www » se classent dans l'ordre alphabétique.
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["week"] > b["week"])
	return out


static func _history(record: Dictionary) -> Array:
	var history: Variant = record.get("history", [])
	return history if history is Array else []
