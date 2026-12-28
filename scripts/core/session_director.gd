extends Node
## Autoload SessionDirector : déroule une tournée (docs/04) : demande un plan au planner,
## enchaîne tri → 3 livraisons → retour (au rôle `succeed` : la livraison de la règle, la grande
## livraison, la lettre dictée → retour), transmet les résultats à Progress et garde la tournée
## dans l'historique (GameState). La scène de la tournée (scenes/main/round.tscn) joue les étapes.
##
## Rien ne bloque : chaque étape avance dès que son exercice rend ses résultats (un exercice finit
## toujours, RetryFlow), et le retour donne un tampon et une récompense quel que soit le nombre
## d'erreurs.

signal step_started(step: Dictionary)
signal round_finished(summary: Dictionary)

const REWARDS_PATH: String = "res://data/rewards.json"
const LETTER_PATH: String = "res://data/letters/lettre.json"
const HOUSES: PackedStringArray = ["HouseA", "HouseB", "HouseC", "HouseD", "HouseE", "HouseF"]
## Tournées passées dont on évite les habitants.
const RECENT_ROUNDS: int = 6
## Mots des semaines passées repris dans une tournée (la semaine en cours reste l'essentiel).
const REVISION_PER_ROUND: int = 2

## Dépendances : par défaut les autoloads ; les tests les remplacent.
var word_bank: Node = null
var progress: Node = null
var game_state: Node = null
var registry: ExerciseRegistry = null

var plan: SessionPlan = null
var steps: Array[Dictionary] = []
var current: int = -1
var results: Array[ExerciseResult] = []
## Ce que montre le retour : { "stamps": int, "reward": { "id", "text" }, "errors": int,
## "big_delivery_success": bool, "notable": { "id", "text" } ou {}, "party": [{ "id", "name", "text" }] }.
## `party` n'est rempli que par la troisième tournée de la semaine : la fête du village (VillageParty).
var summary: Dictionary = {}
var week: String = ""
## Les mots de la semaine du parent (sans ceux des semaines passées que la tournée révise).
var week_words: Array = []
## Posé à true par la grande livraison quand elle est réussie ; remis à false à chaque tournée.
var big_delivery_success: bool = false
## La lettre d'histoire que ce tour apporte au retour (StoryLetter.letter_for) ; vide quand il n'en apporte pas.
var story_letter: Dictionary = {}
## La leçon que la tournée ouvre avant sa première étape (RuleLesson.FULL ou REMINDER) ; "" sans règle.
var opening_lesson: String = ""

## Les ids des mots déjà présentés dans cette tournée.
var _presented: Array = []
var _started_ms: int = 0
var _words_progress_at_start: Dictionary = {}


## Compose la tournée et lance sa première étape. `seed` < 0 : tirée de l'horloge.
func start_round(seed: int = -1, date: String = "") -> SessionPlan:
	var bank: Node = _dep(word_bank, ^"/root/WordBank")
	var words: Array = bank.get(&"words") if bank != null else []
	week = str(bank.get(&"week")) if bank != null else ""
	week_words = words.duplicate()
	var rule_id: String = str(bank.get(&"rule_id")) if bank != null else ""
	var resumed: Dictionary = _round_to_resume() if seed < 0 and date == "" else {}
	if not resumed.is_empty():
		seed = int(resumed["seed"])
		date = str(resumed["date"])
	if date == "":
		date = Time.get_date_string_from_system()
	if seed < 0:
		seed = int(Time.get_unix_time_from_system()) % 1000000
	var words_progress: Dictionary = resumed["words_progress"] if not resumed.is_empty() else _progress_words()
	_words_progress_at_start = words_progress.duplicate(true)
	var reg: ExerciseRegistry = _registry()
	var week_rounds: Array[Dictionary] = _rounds_of_this_week()
	var role: String = SessionPlanner.role_for(week_rounds.size())
	story_letter = StoryLetter.letter_for(week, week_rounds.size(), words)
	words = words + _revision_words(bank, role, words_progress, date)
	if rule_id != "":
		words_progress = words_progress.duplicate()
		words_progress[rule_id] = _rule_record(week_rounds, rule_id)
	plan = SessionPlanner.make_plan(seed, role, words, words_progress, reg, date, rule_id)
	var rule: Dictionary = RuleCatalog.load_rule(rule_id) if rule_id != "" else {}
	var letter: Dictionary = _read_json(LETTER_PATH) if plan.big_delivery else {}
	var played: Array = _played_items(week_rounds)
	plan = SessionPlanner.fill_round(plan, words, words_progress, reg, RoundBuilder.ITEMS_PER_DELIVERY)
	var templates := PackedStringArray()
	for delivery: Dictionary in plan.deliveries:
		templates.append(str(delivery["template"]))
	# Chaque maison a son habitant : la livraison i va à la maison `order[i]`, donc à son habitant.
	var order: Array = RoundBuilder.house_order(plan.seed, HOUSES)
	var characters: Dictionary = ContextPicker.load_characters()
	var owners := PackedStringArray()
	for i: int in templates.size():
		owners.append(ContextPicker.character_of(str(order[i % order.size()]), characters))
	var picked: Array[Dictionary] = ContextPicker.pick(templates, ContextPicker.load_contexts(), _recent_contexts(), seed, owners)
	plan.contexts = ContextPicker.ids_of(picked)
	steps = RoundBuilder.steps(plan, words, rule, HOUSES, picked, letter, played)
	opening_lesson = _lesson_mode(week_rounds.size())
	results.clear()
	_presented.clear()
	summary = {}
	big_delivery_success = false
	current = 0
	_started_ms = Time.get_ticks_msec()
	if not resumed.is_empty():
		_restore(resumed)
	step_started.emit(current_step())
	return plan


## Garde la tournée là où elle en est (étape, résultats, progression) pour que la prochaine
## `start_round` la reprenne. Sans effet hors tournée.
func save_for_later() -> bool:
	var state: Node = _dep(game_state, ^"/root/GameState")
	if state == null or not is_running():
		return false
	var played: Array[Dictionary] = []
	for result: ExerciseResult in results:
		played.append(result.to_dict())
	return state.call(&"save_round_resume", {
		"week": week,
		"seed": plan.seed,
		"date": plan.date,
		"history_size": (state.call(&"history") as Array).size(),
		"current": current,
		"results": played,
		"big_delivery_success": big_delivery_success,
		"elapsed_s": (Time.get_ticks_msec() - _started_ms) / 1000.0,
		"words_progress": _words_progress_at_start,
	})


## La règle de la semaine du parent, dont la leçon se rouvre à tout moment ; {} sans règle ou sans leçon.
func lesson_rule() -> Dictionary:
	var bank: Node = _dep(word_bank, ^"/root/WordBank")
	var rule_id: String = str(bank.get(&"rule_id")) if bank != null else ""
	var rule: Dictionary = RuleCatalog.load_rule(rule_id) if rule_id != "" else {}
	return rule if RuleLesson.has_lesson(rule) else {}


## La leçon due à l'ouverture de la tournée : seulement avant sa première étape.
func lesson_due() -> String:
	return opening_lesson if current == _lesson_step() else ""


func _lesson_mode(rounds_played_this_week: int) -> String:
	if lesson_rule().is_empty():
		return ""
	return RuleLesson.REMINDER if _the_child_plays_before_the_lesson() else RuleLesson.mode_for(rounds_played_this_week)


func _lesson_step() -> int:
	return 1 if _the_child_plays_before_the_lesson() else 0


func _the_child_plays_before_the_lesson() -> bool:
	return not steps.is_empty() and str(steps[0]["template"]) == LivingSentence.TEMPLATE


## L'étape en cours ; vide hors tournée ou une fois la tournée finie.
func current_step() -> Dictionary:
	return steps[current] if current >= 0 and current < steps.size() else {}


func is_running() -> bool:
	return not current_step().is_empty()


## Les présentations des mots que l'étape `step` fait paraître pour la première fois de la semaine
## (WordPresentation) ; un mot présenté ne l'est plus, ni dans cette tournée ni dans les suivantes.
func presentations_due(step: Dictionary) -> Array[Dictionary]:
	var request: ExerciseRequest = step.get("request") as ExerciseRequest
	if request == null:
		return []
	var shown: Array = _played_items(_rounds_of_this_week()) + _presented
	for result: ExerciseResult in results:
		shown.append(result.item_id)
	var due: Array[Dictionary] = WordPresentation.due(request.items, week_words, shown)
	for presentation: Dictionary in due:
		_presented.append(presentation["id"])
	return due


## La durée estimée de la tournée à son ouverture, leçon et fiches des mots comprises.
func estimated_seconds() -> int:
	return RoundBuilder.estimate_seconds(steps, opening_lesson, week_words, _played_items(_rounds_of_this_week()))


## Crée l'exercice d'une étape ; null si le gabarit est inconnu.
func instantiate(template_id: String) -> Exercise:
	return _registry().instantiate(template_id)


## L'exercice de l'étape en cours est fini : on garde ses résultats et on passe à l'étape suivante.
func complete_step(step_results: Array) -> void:
	var step: Dictionary = current_step()
	if step.is_empty() or step["kind"] == RoundBuilder.KIND_RETURN:
		return
	var prog: Node = _dep(progress, ^"/root/Progress")
	if prog != null:
		prog.call(&"apply_results", step_results, step["template"], plan.date, session_id())
	for result: Variant in step_results:
		if result is ExerciseResult:
			results.append(result)
	if step["kind"] == RoundBuilder.KIND_BIG:
		var request: ExerciseRequest = step["request"]
		big_delivery_success = RoundBuilder.big_delivery_succeeded(step_results, request.items.size())
	current += 1
	step_started.emit(current_step())


## Le retour au bureau : tampon et récompense, quel que soit le nombre d'erreurs ; la tournée
## entre dans l'historique. Rejouable sans effet : rend le même résumé.
func finish_round() -> Dictionary:
	if not summary.is_empty():
		return summary
	var state: Node = _dep(game_state, ^"/root/GameState")
	var errors: int = 0
	for result: ExerciseResult in results:
		errors += maxi(0, result.attempts - (1 if result.success else 0))
	var reward: Dictionary = {}
	var notable: Dictionary = {}
	var stamps: int = 1
	var growth: Array = []
	var party: Array[Dictionary] = []
	if state != null:
		var rewards_data: Dictionary = _read_json(REWARDS_PATH)
		var history: Array = state.call(&"history")
		var rounds_before: int = history.size()
		reward = RoundBuilder.reward_for(rewards_data.get("rewards", []), state.get(&"rewards"), history.size())
		if reward.has("id"):
			state.call(&"add_reward", str(reward["id"]))
		if big_delivery_success:
			notable = RoundBuilder.notable_for(rewards_data.get("notable", []), state.get(&"rewards"))
			if notable.has("id"):
				state.call(&"add_reward", str(notable["id"]))
		state.call(&"finish_round", plan, week, results, (Time.get_ticks_msec() - _started_ms) / 1000.0, 0.0)
		stamps = (state.call(&"history") as Array).size()
		growth = state.call(&"new_growth_since", rounds_before)
		if VillageParty.is_due((state.call(&"rounds_of_week", week) as Array).size()):
			party = VillageParty.toasts(ContextPicker.load_characters(), week_words)
	summary = {"stamps": maxi(1, stamps), "reward": reward, "errors": errors,
		"big_delivery_success": big_delivery_success, "notable": notable, "growth": growth, "story": story_letter, "party": party}
	current = steps.size()
	round_finished.emit(summary)
	return summary


## Les récompenses déjà gagnées (ids).
func owned_rewards() -> Array:
	var state: Node = _dep(game_state, ^"/root/GameState")
	return (state.get(&"rewards") as Array).duplicate() if state != null else []


## Toutes les récompenses du jeu (data/rewards.json).
func all_rewards() -> Array:
	return _read_json(REWARDS_PATH).get("rewards", [])


func session_id() -> String:
	return "%s-%d" % [plan.date, plan.seed] if plan != null else ""


# --- Interne ---


func _round_to_resume() -> Dictionary:
	var state: Node = _dep(game_state, ^"/root/GameState")
	if state == null:
		return {}
	var saved: Dictionary = state.call(&"round_resume")
	if saved.is_empty() or str(saved.get("week", "")) != week:
		return {}
	if int(saved.get("history_size", -1)) != (state.call(&"history") as Array).size():
		return {}
	return saved


func _restore(saved: Dictionary) -> void:
	current = clampi(int(saved["current"]), 0, steps.size() - 1)
	for played: Variant in saved.get("results", []):
		results.append(ExerciseResult.from_dict(played))
	big_delivery_success = bool(saved.get("big_delivery_success", false))
	_started_ms = Time.get_ticks_msec() - int(float(saved.get("elapsed_s", 0.0)) * 1000.0)


func _rounds_of_this_week() -> Array[Dictionary]:
	var state: Node = _dep(game_state, ^"/root/GameState")
	if state == null:
		return []
	return state.call(&"rounds_of_week", week)


## L'historique de la règle cette semaine, comme une fiche de mot : un gabarit par livraison de
## règle jouée. Le planificateur alterne ainsi les gabarits de la règle d'une tournée à l'autre.
static func _rule_record(week_rounds: Array[Dictionary], rule_id: String) -> Dictionary:
	var history: Array = []
	for entry: Dictionary in week_rounds:
		var plan_data: Variant = entry.get("plan", {})
		if not plan_data is Dictionary:
			continue
		for delivery: Variant in (plan_data as Dictionary).get("deliveries", []):
			if delivery is Dictionary and (delivery["items"] as Array).has(rule_id):
				history.append({"template": str(delivery["template"])})
	return {"history": history}


## Les ids des items joués cette semaine (mots et items de règle) : une phrase ne revient pas.
static func _played_items(week_rounds: Array[Dictionary]) -> Array:
	var out: Array = []
	for entry: Dictionary in week_rounds:
		for result: Variant in entry.get("results", []):
			if result is Dictionary and not out.has(str(result.get("item_id", ""))):
				out.append(str(result.get("item_id", "")))
	return out


## Les mots des semaines passées à remettre dans la tournée : ceux que le parent a remplacés
## et dont la révision est due, au plus REVISION_PER_ROUND. Jamais le jour de la découverte.
func _revision_words(bank: Node, role: String, words_progress: Dictionary, date: String) -> Array:
	var out: Array = []
	if bank == null or role == "discover":
		return out
	var pool: Variant = bank.get(&"revision_words")
	if not pool is Array:
		return out
	for word: Variant in pool:
		if out.size() >= REVISION_PER_ROUND:
			break
		var record: Dictionary = words_progress.get(str((word as Dictionary)["id"]), {})
		if not record.is_empty() and WordProgress.is_due(record, date):
			out.append(word)
	return out


## Les contextes des dernières tournées jouées, la plus récente d'abord (ContextPicker.pick).
func _recent_contexts() -> Array:
	var state: Node = _dep(game_state, ^"/root/GameState")
	var out: Array = []
	if state == null:
		return out
	var history: Array = state.call(&"history")
	for i: int in range(history.size() - 1, maxi(-1, history.size() - 1 - RECENT_ROUNDS), -1):
		var plan_data: Variant = (history[i] as Dictionary).get("plan", {})
		out.append(plan_data.get("contexts", []) if plan_data is Dictionary else [])
	return out


func _progress_words() -> Dictionary:
	var prog: Node = _dep(progress, ^"/root/Progress")
	return prog.get(&"words") if prog != null else {}


func _registry() -> ExerciseRegistry:
	if registry == null:
		registry = ExerciseRegistry.create_default()
	return registry


func _dep(injected: Node, path: NodePath) -> Node:
	if injected != null:
		return injected
	return get_node_or_null(path) if is_inside_tree() else null


static func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return data if data is Dictionary else {}
