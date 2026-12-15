class_name RetryFlow
extends RefCounted
## La séquence non punitive de l'erreur (docs/01, « L'erreur »), pour un item.
## Logique pure : dit quelles étapes jouer après chaque réponse ; Exercise les joue.
##
## Erreur avant le dernier essai : réaction drôle, mot relu, indice, nouvel essai.
## Erreur au dernier essai : réaction drôle, mot relu, bonne réponse montrée (et lue),
## puis l'enfant la valide lui-même : on termine toujours sur une réussite.

enum Step { REACT, REREAD, HINT, RETRY, SHOW_ANSWER, CONFIRM, DONE }

const DEFAULT_MAX_ATTEMPTS: int = 3
const ANSWER_SHOWN: String = "answer_shown"

var max_attempts: int
var attempts: int = 0
## Réussi par l'enfant, sans que la réponse soit montrée.
var solved: bool = false
## La réponse a été montrée et attend la validation de l'enfant.
var awaiting_confirmation: bool = false
var done: bool = false


func _init(p_max_attempts: int = DEFAULT_MAX_ATTEMPTS) -> void:
	max_attempts = maxi(1, p_max_attempts)


## Enregistre une réponse de l'enfant et rend les étapes à jouer, dans l'ordre.
func on_answer(correct: bool) -> Array[Step]:
	if done or awaiting_confirmation:
		push_error("RetryFlow: réponse reçue alors que l'item est fini ou attend sa validation")
		return []
	attempts += 1
	if correct:
		solved = true
		done = true
		return [Step.DONE]
	if attempts >= max_attempts:
		awaiting_confirmation = true
		return [Step.REACT, Step.REREAD, Step.SHOW_ANSWER, Step.CONFIRM]
	return [Step.REACT, Step.REREAD, Step.HINT, Step.RETRY]


## L'enfant a validé la réponse montrée : l'item se termine sur une réussite.
func on_confirmed() -> Array[Step]:
	if not awaiting_confirmation:
		push_error("RetryFlow: validation reçue alors qu'aucune réponse n'est montrée")
		return []
	awaiting_confirmation = false
	done = true
	return [Step.DONE]
