class_name Exercise
extends Node
## Base de tout gabarit d'exercice (docs/02 « Contrat d'un gabarit », docs/04 « Exercices »).
##
## Un gabarit étend Exercise, présente ses items dans _on_start(), puis appelle
## answer(item_id, correct) à chaque réponse de l'enfant et confirm_answer(item_id)
## quand il valide une réponse montrée. La base joue la séquence non punitive de
## l'erreur (RetryFlow) via les crochets _react_to_error, _reread, _give_hint,
## _show_answer, _ask_confirmation, et émet `finished` quand tous les items sont finis.
## Aucune pression de temps : la durée est mesurée, jamais utilisée pour sanctionner.

signal finished(results: Array[ExerciseResult])
## Une réponse fausse : l'habitant réagit (la scène de la tournée anime son portrait).
signal item_missed(item_id: String)
## Un item est fini, réussi ou réponse montrée puis validée : l'habitant remercie et se réjouit.
signal item_succeeded(item_id: String)

var request: ExerciseRequest
var _flows: Dictionary = {}  # item_id -> RetryFlow
var _results: Dictionary = {}  # item_id -> ExerciseResult
var _item_started_ms: Dictionary = {}  # item_id -> int
var _finished: bool = false
var _answer_gate: AnswerGate = AnswerGate.new()


## Appelé par SessionDirector après instanciation de la scène du gabarit.
func start(p_request: ExerciseRequest) -> void:
	request = p_request
	_flows.clear()
	_results.clear()
	_item_started_ms.clear()
	_finished = false
	if _answer_gate.get_parent() == null:
		add_child(_answer_gate)
	_answer_gate.close_until_pointed()
	var now := Time.get_ticks_msec()
	for id: String in request.item_ids():
		_flows[id] = RetryFlow.new(request.max_attempts)
		var result := ExerciseResult.new()
		result.item_id = id
		_results[id] = result
		_item_started_ms[id] = now
	_on_start()
	_finish_if_complete()


## Le gabarit signale une réponse de l'enfant pour un item.
## `chosen` : la réponse de l'enfant, telle qu'affichée ; si elle est fausse, elle est
## gardée dans `ExerciseResult.wrong`.
func answer(item_id: String, correct: bool, chosen: String = "") -> void:
	var flow: RetryFlow = _flows.get(item_id)
	if flow == null:
		push_error("Exercise: item inconnu « %s »" % item_id)
		return
	if not correct and chosen != "":
		(_results[item_id] as ExerciseResult).wrong.append(chosen)
	await _play(item_id, flow.on_answer(correct))


## Le gabarit signale que l'enfant a validé la réponse montrée.
func confirm_answer(item_id: String) -> void:
	var flow: RetryFlow = _flows.get(item_id)
	if flow == null:
		push_error("Exercise: item inconnu « %s »" % item_id)
		return
	await _play(item_id, flow.on_confirmed())


func results() -> Array[ExerciseResult]:
	var out: Array[ExerciseResult] = []
	for id: String in request.item_ids():
		out.append(_results[id])
	return out


func is_finished() -> bool:
	return _finished


func frame_in(place: PlaceSet) -> Rect2:
	return place.exercise_frame


func performs_in(_place: PlaceSet) -> bool:
	return false


# --- Crochets à surcharger par les gabarits (peuvent être des coroutines) ---


## Présenter l'exercice : consigne lue, items affichés et lus.
func _on_start() -> void:
	pass


## 1. L'habitant réagit (réplique drôle, animation), jamais de son d'échec agressif.
func _react_to_error(_item_id: String) -> void:
	pass


## 2. Le mot visé est relu à voix haute.
func _reread(_item_id: String) -> void:
	pass


## 3. Un indice selon le niveau d'aide. Rend le nom de l'aide donnée
## (`colored_syllables`, `fewer_decoys`, `first_letter`…), ou "" si aucune.
func _give_hint(_item_id: String, _attempt: int) -> String:
	return ""


## 4. L'enfant réessaie : remettre l'exercice en état de répondre.
func _retry(_item_id: String) -> void:
	pass


## Dernier essai raté : montrer la bonne réponse et la lire.
func _show_answer(_item_id: String) -> void:
	pass


## Demander à l'enfant de valider lui-même la réponse montrée.
func _ask_confirmation(_item_id: String) -> void:
	pass


## L'item est fini (réussi ou réponse validée) : célébrer.
func _on_item_done(_item_id: String) -> void:
	pass


# --- Interne ---


func _play(item_id: String, steps: Array[RetryFlow.Step]) -> void:
	var flow: RetryFlow = _flows[item_id]
	var result: ExerciseResult = _results[item_id]
	_answer_gate.close_until_pointed()
	for step: RetryFlow.Step in steps:
		match step:
			RetryFlow.Step.REACT:
				item_missed.emit(item_id)
				_play_sfx(&"wrong")  # un « boing » drôle, jamais un son d'échec
				await _react_to_error(item_id)
			RetryFlow.Step.REREAD:
				await _reread(item_id)
			RetryFlow.Step.HINT:
				var hint: String = await _give_hint(item_id, flow.attempts)
				if hint != "":
					result.help_used.append(hint)
			RetryFlow.Step.RETRY:
				await _retry(item_id)
			RetryFlow.Step.SHOW_ANSWER:
				result.help_used.append(RetryFlow.ANSWER_SHOWN)
				await _show_answer(item_id)
			RetryFlow.Step.CONFIRM:
				await _ask_confirmation(item_id)
			RetryFlow.Step.DONE:
				result.success = flow.solved
				result.attempts = flow.attempts
				result.duration_s = (Time.get_ticks_msec() - int(_item_started_ms[item_id])) / 1000.0
				item_succeeded.emit(item_id)
				if flow.solved:
					_play_sfx(&"right")
				await _on_item_done(item_id)
				_finish_if_complete()


func _play_sfx(sound: StringName) -> void:
	var player: Node = get_node_or_null(^"/root/Sound")
	if player != null:
		player.call(&"play_sfx", sound)


func _finish_if_complete() -> void:
	if _finished:
		return
	for flow: RetryFlow in _flows.values():
		if not flow.done:
			return
	_finished = true
	finished.emit(results())
