class_name RoundBuilder
extends RefCounted
## Les étapes d'une tournée (docs/01 « Boucle de jeu ») tirées d'un SessionPlan : le tri au
## bureau de poste, trois livraisons (une maison chacune), le retour au bureau.
## Logique pure : construit les ExerciseRequest, estime la durée, choisit la récompense.
##
## Une étape : { "kind": "sort" | "delivery" | "big" | "return", "index": int, "place": String,
## "template": String, "request": ExerciseRequest (null au retour) }. Une livraison porte aussi
## son "context" (le contexte de mission, {} sans habitant).
## Au rôle `succeed`, la tournée est la grande livraison : une seule étape `big` (la lettre dictée,
## mot après mot sur le gabarit `typewriter`), puis le retour.

const KIND_SORT: String = "sort"
const KIND_DELIVERY: String = "delivery"
const KIND_BIG: String = "big"
const BIG_TEMPLATE: String = "typewriter"
const KIND_RETURN: String = "return"
## Le lieu du tri et du retour.
const POST_OFFICE: String = "PostOffice"

## Mots par livraison de mot, items de règle par livraison de règle.
const ITEMS_PER_DELIVERY: int = 3
## Maisons en plus de la bonne, pour `find_address` en livraison.
const DELIVERY_DECOYS: int = 2

## Durées estimées (secondes) d'un enfant de 8 ans qui lit lentement, réessais compris en moyenne.
## Elles dimensionnent la tournée pour 10 à 15 minutes (docs/01) ; le vrai chrono est dans
## l'historique (`duration_s`) et se vérifie au playtest.
const SECONDS_PER_ITEM: Dictionary = {"find_address": 30, "fix_label": 50, "parcel_count": 40, "wet_letter": 40, "missing_word": 40, "sort_mail": 30, "odd_one_out": 30, "tricky_part": 35, "letter_stamps": 60, "syllable_typewriter": 40}
const DEFAULT_SECONDS_PER_ITEM: int = 45
## Consigne lue au début de chaque exercice.
const STEP_INTRO_S: int = 15
## Un trajet à pied entre deux lieux du village.
const WALK_S: int = 25
## Le retour : tampon, récompense.
const RETURN_S: int = 60


## Les étapes de la tournée, dans l'ordre de jeu.
## - `words` : les mots de la semaine (WordBank.words) ; les items des demandes en sont tirés.
## - `rule` : la règle de la semaine (JSON du catalogue), pour les livraisons de règle.
## - `houses` : les maisons du village, une par livraison.
## - `contexts` : le contexte de mission (ContextPicker) de chaque livraison, dans l'ordre ; il
##   donne l'habitant et les répliques de la demande. Vide : les répliques par défaut du gabarit.
## - `letter` : le JSON de la lettre (data/letters) ; sans lui, la grande livraison se joue en tournée normale.
static func steps(
	plan: SessionPlan, words: Array, rule: Dictionary, houses: PackedStringArray, contexts: Array = [], letter: Dictionary = {}
) -> Array[Dictionary]:
	var by_id: Dictionary = {}
	for w: Variant in words:
		by_id[ExerciseRequest.item_id_of(w)] = w
	var rng := RandomNumberGenerator.new()
	rng.seed = plan.seed + 2
	var out: Array[Dictionary] = []
	if plan.big_delivery and not letter.is_empty() and not plan.big_items.is_empty():
		var items: Array = _word_items(plan.big_items, by_id)
		var context := {"letter": LetterBuilder.sentences(letter, items), "done": str(letter.get("done", ""))}
		var request := ExerciseRequest.new(BIG_TEMPLATE, items, 0, context, plan.seed * 10 + 1)
		var place: String = str(houses[0]) if not houses.is_empty() else POST_OFFICE
		out.append({"kind": KIND_BIG, "index": 0, "place": place, "template": BIG_TEMPLATE, "request": request})
		out.append({"kind": KIND_RETURN, "index": 0, "place": POST_OFFICE, "template": "", "request": null})
		return out
	if not plan.sort.is_empty():
		var sort_items: Array = _word_items(plan.sort["items"], by_id)
		if plan.sort["template"] == SessionPlanner.SORT_TEMPLATE:
			# Le tri range par syllabe ou par son : les colis sont choisis pour entrer dans 2 ou 3 cases.
			sort_items = SortMailPlan.select(words, plan.sort["items"], plan.seed, plan.sort.get("avoid", []))
		var sort_request := ExerciseRequest.new(plan.sort["template"], sort_items, 0, null, plan.seed * 10)
		out.append({"kind": KIND_SORT, "index": 0, "place": POST_OFFICE, "template": plan.sort["template"], "request": sort_request})
	var order: Array = house_order(plan.seed, houses)
	# `house_order` a son propre tirage : on avance celui d'ici du même pas pour que la suite (décors) ne bouge pas.
	_shuffle(rng, Array(houses))
	for i: int in plan.deliveries.size():
		var delivery: Dictionary = plan.deliveries[i]
		var template: String = delivery["template"]
		var context: Dictionary = contexts[i] if i < contexts.size() and contexts[i] is Dictionary else {}
		var request := ExerciseRequest.new(template, [], int(delivery.get("help_level", 0)), context if not context.is_empty() else null, plan.seed * 10 + i + 1)
		if rule.has("id") and delivery["items"].has(rule["id"]):
			request.items = rule_items(rule, words, rng, template)
		else:
			request.items = _word_items(delivery["items"], by_id)
			if template == "find_address":
				request.decoys = _decoys(words, delivery["items"], rng)
		var place: String = str(order[i % order.size()]) if not order.is_empty() else POST_OFFICE
		out.append({"kind": KIND_DELIVERY, "index": i, "place": place, "template": template, "request": request, "context": context})
	out.append({"kind": KIND_RETURN, "index": 0, "place": POST_OFFICE, "template": "", "request": null})
	return out


## L'ordre des maisons visitées pour une graine : la livraison i va à `house_order(...)[i]`.
## Connu avant le tirage des contextes, car chaque maison a son habitant (ContextPicker.character_of).
static func house_order(seed: int, houses: PackedStringArray) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed + 2
	var order: Array = Array(houses)
	_shuffle(rng, order)
	return order


## Les items de règle d'une livraison jouée par `template` : d'abord ceux qui prennent un mot de la
## liste de la semaine (le nom du pluriel, ou un mot de la phrase à trou), puis les autres.
static func rule_items(rule: Dictionary, words: Array, rng: RandomNumberGenerator, template: String = "") -> Array:
	var week_ids: Array = []
	for w: Variant in words:
		week_ids.append(ExerciseRequest.item_id_of(w))
	var in_week: Array = []
	var others: Array = []
	for item: Dictionary in _items_of_rule(rule, template):
		var takes_a_week_word: bool = week_ids.any(func(id: String) -> bool: return MissingWord.mentions(item, id)) if template == MissingWord.TEMPLATE else week_ids.has(item["id"])
		(in_week if takes_a_week_word else others).append(item)
	_shuffle(rng, in_week)
	_shuffle(rng, others)
	return (in_week + others).slice(0, ITEMS_PER_DELIVERY)


static func _items_of_rule(rule: Dictionary, template: String) -> Array[Dictionary]:
	if template == MissingWord.TEMPLATE:
		return MissingWord.items_from_rule(rule)
	if str(rule.get("domain", "")) == "conjugaison":
		return ConjugationChoice.items_from_rule(rule)
	return PluralChoice.items_from_rule(rule)


## Durée estimée de la tournée, en secondes : exercices, trajets (aller au tri compris) et retour.
static func estimate_seconds(round_steps: Array[Dictionary]) -> int:
	var total: int = 0
	for step: Dictionary in round_steps:
		if step["kind"] == KIND_RETURN:
			total += WALK_S + RETURN_S
			continue
		if step["kind"] == KIND_DELIVERY or step["kind"] == KIND_BIG:
			total += WALK_S
		var request: ExerciseRequest = step["request"]
		total += STEP_INTRO_S + request.items.size() * int(SECONDS_PER_ITEM.get(step["template"], DEFAULT_SECONDS_PER_ITEM))
	return total


## La récompense du retour : la première pas encore gagnée, sinon une déjà vue, à tour de rôle.
## Elle ne dépend jamais des résultats : on récompense le fait de finir la tournée (docs/01).
static func reward_for(rewards: Array, owned: Array, rounds_played: int) -> Dictionary:
	for reward: Variant in rewards:
		if reward is Dictionary and not owned.has(str(reward.get("id", ""))):
			return reward
	if rewards.is_empty():
		return {}
	return rewards[rounds_played % rewards.size()]


## La grande livraison est réussie : chaque mot écrit (`expected` mots), par l'enfant lui-même,
## sans que la réponse ait jamais été montrée.
static func big_delivery_succeeded(step_results: Array, expected: int) -> bool:
	if expected <= 0 or step_results.size() != expected:
		return false
	for result: Variant in step_results:
		if not (result is ExerciseResult) or not result.success or result.help_used.has(RetryFlow.ANSWER_SHOWN):
			return false
	return true


## L'objet notable de la grande livraison : le premier de la liste pas encore possédé, sinon
## rien ({}) : un objet notable n'est jamais donné deux fois.
static func notable_for(notable: Array, owned: Array) -> Dictionary:
	for item: Variant in notable:
		if item is Dictionary and not owned.has(str(item.get("id", ""))):
			return item
	return {}


static func _word_items(ids: Array, by_id: Dictionary) -> Array:
	var out: Array = []
	for id: Variant in ids:
		out.append(by_id.get(str(id), str(id)))
	return out


static func _decoys(words: Array, items: Array, rng: RandomNumberGenerator) -> Array:
	var pool: Array = []
	for w: Variant in words:
		if not items.has(ExerciseRequest.item_id_of(w)):
			pool.append(w)
	_shuffle(rng, pool)
	return pool.slice(0, DELIVERY_DECOYS)


static func _shuffle(rng: RandomNumberGenerator, items: Array) -> void:
	for i in range(items.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: Variant = items[i]
		items[i] = items[j]
		items[j] = tmp
