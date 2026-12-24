class_name WordProgress
extends RefCounted
## Fiche de progression d'un mot (docs/02 « Progression par mot », format docs/05).
## Logique pure : une fiche est un Dictionary, mis à jour par les résultats d'exercice.

## Étapes du mot, dans l'ordre.
const STAGES: PackedStringArray = ["hear", "recognize", "rebuild", "write", "mastered"]
## Intervalle de révision (jours) de chaque boîte de Leitner (docs/02).
const BOX_DAYS: PackedInt32Array = [1, 3, 7, 14, 30]
## Réussites du premier coup, dans autant de tournées différentes, pour monter d'étape.
const FIRST_TRY_TO_ADVANCE: int = 2
const MAX_HELP: int = 3
const HISTORY_MAX: int = 50


## Une fiche neuve : étape `hear`, boîte 0, sans aide, à revoir le jour même.
static func new_record(date: String) -> Dictionary:
	return {
		"stage": STAGES[0],
		"box": 0,
		"help_level": 0,
		"next_review": date,
		"first_seen": date,
		"streak_first_try": 0,
		"streak_sessions": [],
		"history": [],
	}


## Applique un résultat d'exercice à la fiche `record` (modifiée et rendue).
## `date` est « AAAA-MM-JJ » ; `session_id` distingue les tournées (la graine du plan).
## - Réussi du premier coup : boîte +1 ; compte pour monter d'étape s'il vient d'une
##   autre tournée que la réussite précédente.
## - Raté : boîte −1, aide +1, la série repart de zéro.
## - Réussi après plusieurs essais : boîte et série inchangées.
static func apply_result(record: Dictionary, result: ExerciseResult, template_id: String, date: String, session_id: String) -> Dictionary:
	var box: int = int(record.get("box", 0))
	var help: int = int(record.get("help_level", 0))
	var streak: int = int(record.get("streak_first_try", 0))
	var sessions: Array = record.get("streak_sessions", []).duplicate()
	var stage: String = record.get("stage", STAGES[0])
	var first_try: bool = result.success and result.attempts <= 1

	if first_try:
		box = mini(box + 1, BOX_DAYS.size() - 1)
		if not sessions.has(session_id):
			sessions.append(session_id)
			streak += 1
		if streak >= FIRST_TRY_TO_ADVANCE and stage != STAGES[STAGES.size() - 1]:
			stage = STAGES[STAGES.find(stage) + 1]
			help = maxi(help - 1, 0)
			streak = 0
			sessions = []
	elif not result.success:
		box = maxi(box - 1, 0)
		help = mini(help + 1, MAX_HELP)
		streak = 0
		sessions = []

	record["stage"] = stage
	record["box"] = box
	record["help_level"] = help
	record["streak_first_try"] = streak
	record["streak_sessions"] = sessions
	record["next_review"] = add_days(date, BOX_DAYS[box])
	if not record.has("first_seen"):
		record["first_seen"] = date
	var history: Array = record.get("history", [])
	history.append({"date": date, "template": template_id, "success": result.success, "attempts": result.attempts, "wrong": result.wrong.duplicate()})
	while history.size() > HISTORY_MAX:
		history.pop_front()
	record["history"] = history
	return record


## Rang de l'étape (0 = `hear`, 4 = `mastered`) ; 0 si inconnue.
static func stage_rank(stage: String) -> int:
	return maxi(STAGES.find(stage), 0)


## Vrai si la révision du mot est due à `date`.
static func is_due(record: Dictionary, date: String) -> bool:
	return str(record.get("next_review", "")) <= date


## « AAAA-MM-JJ » + `days` jours.
static func add_days(date: String, days: int) -> String:
	var unix: int = Time.get_unix_time_from_datetime_string(date + "T12:00:00")
	return Time.get_date_string_from_unix_time(unix + days * 86400)
