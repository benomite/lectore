class_name RoundBuilder
extends RefCounted
## Les étapes d'une tournée (docs/01 « Boucle de jeu ») tirées d'un SessionPlan : trois livraisons (une maison chacune), le retour au bureau.
## Logique pure : construit les ExerciseRequest, estime la durée, choisit la récompense.
##
## Une étape : { "kind": "delivery" | "big" | "return", "index": int, "place": String,
## "template": String, "request": ExerciseRequest (null au retour) }. Une livraison porte aussi
## son "context" (le contexte de mission, {} sans habitant).
## Au rôle `succeed`, la tournée est la grande livraison : la livraison de la règle de la semaine,
## puis l'étape `big` (la lettre dictée, mot après mot sur le gabarit `typewriter`) dans une autre
## maison, puis le retour.

const KIND_DELIVERY: String = "delivery"
const KIND_BIG: String = "big"
const BIG_TEMPLATE: String = "typewriter"
const KIND_RETURN: String = "return"
## Le lieu du retour.
const POST_OFFICE: String = "PostOffice"
## Les maisons qui ne sont plus sur la place du bureau de poste : le moulin, la ferme, la bibliothèque.
const BEYOND_THE_SQUARE: PackedStringArray = ["HouseD", "HouseE", "HouseF"]

## Mots par livraison de mot, items de règle par livraison de règle.
const ITEMS_PER_DELIVERY: int = 3
## Une lettre mouillée fait passer autant de formes qu'une livraison de mot : les trois livraisons à trois items tiennent les 10 minutes de la tournée.
const WET_LETTER_ITEMS: int = ITEMS_PER_DELIVERY
## Une lettre à trou fait passer cinq phrases : trois lettres dans la semaine couvrent les douze formes d'« être et avoir » et les deux mots qu'on en confond (à, et).
const MISSING_WORD_ITEMS: int = 5
const LIVING_SENTENCE_ITEMS: int = 6
## Maisons en plus de la bonne, pour `find_address` en livraison.
const DELIVERY_DECOYS: int = 2

## Durées estimées (secondes) d'un enfant de 8 ans qui lit lentement, réessais compris en moyenne.
## Elles dimensionnent la tournée pour 10 à 15 minutes (docs/01) ; le vrai chrono est dans
## l'historique (`duration_s`) et se vérifie au playtest.
const SECONDS_PER_ITEM: Dictionary = {"find_address": 40, "fix_label": 50, "parcel_count": 40, "living_sentence": 35, "riddle": 30, "wet_letter": 40, "missing_word": 40, "sort_mail": 30, "odd_one_out": 30, "tricky_part": 35, "letter_stamps": 60, "syllable_typewriter": 40}
const DEFAULT_SECONDS_PER_ITEM: int = 45
## Le début de chaque exercice : l'habitant salue et dit pourquoi, puis la consigne est lue.
const STEP_INTRO_S: int = 25
## Un trajet à pied entre deux lieux du village.
const WALK_S: int = 25
## L'habitant accueille le facteur et le remercie : deux répliques lues à voix haute à chaque livraison.
const DELIVERY_DIALOGUE_S: int = 10
## Un gabarit dont l'item se joue en 35 secondes au plus (trouver une adresse, l'intrus) prend un mot de plus
## par livraison : trois livraisons tiennent alors les 10 minutes de la tournée sans quatrième arrêt.
const QUICK_ITEM_S: int = 35
## Le retour : tampon, récompense.
const RETURN_S: int = 60
## L'ouverture de la tournée est du vrai temps de jeu : la leçon de la règle (complète, ou son rappel), et une fiche par mot présenté.
const LESSON_SECONDS: Dictionary = {RuleLesson.FULL: 60, RuleLesson.REMINDER: 20}
const WORD_CARD_S: int = 15


## Les étapes de la tournée, dans l'ordre de jeu.
## - `words` : les mots de la semaine (WordBank.words) ; les items des demandes en sont tirés.
## - `rule` : la règle de la semaine (JSON du catalogue), pour les livraisons de règle.
## - `houses` : les maisons du village, une par livraison.
## - `contexts` : le contexte de mission (ContextPicker) de chaque livraison, dans l'ordre ; il
##   donne l'habitant et les répliques de la demande. Vide : les répliques par défaut du gabarit.
## - `letter` : le JSON de la lettre (data/letters) ; sans lui, la grande livraison se joue en tournée normale.
## - `played` : les ids des items déjà joués cette semaine ; une livraison de règle ne les reprend pas.
static func steps(
	plan: SessionPlan, words: Array, rule: Dictionary, houses: PackedStringArray, contexts: Array = [], letter: Dictionary = {}, played: Array = []
) -> Array[Dictionary]:
	var by_id: Dictionary = {}
	for w: Variant in words:
		by_id[ExerciseRequest.item_id_of(w)] = w
	var rng := RandomNumberGenerator.new()
	rng.seed = plan.seed + 2
	var out: Array[Dictionary] = []
	var order: Array = house_order(plan.seed, houses)
	if plan.big_delivery and not letter.is_empty() and not plan.big_items.is_empty():
		var taken: Array = []
		for i: int in plan.deliveries.size():
			if _is_rule_delivery(plan.deliveries[i], rule):
				var rule_step: Dictionary = _delivery_step(plan, i, rule, words, by_id, rng, order, contexts, played)
				taken.append(rule_step["place"])
				out.append(rule_step)
		var items: Array = _word_items(plan.big_items, by_id)
		var context := {"letter": LetterBuilder.sentences(letter, items), "done": str(letter.get("done", ""))}
		var request := ExerciseRequest.new(BIG_TEMPLATE, items, 0, context, plan.seed * 10 + 1)
		out.append({"kind": KIND_BIG, "index": 0, "place": _free_house(houses, taken), "template": BIG_TEMPLATE, "request": request})
		out.append({"kind": KIND_RETURN, "index": 0, "place": POST_OFFICE, "template": "", "request": null})
		return out
	# `house_order` a son propre tirage : on avance celui d'ici du même pas pour que la suite (décors) ne bouge pas.
	_shuffle(rng, Array(houses))
	for i: int in plan.deliveries.size():
		out.append(_delivery_step(plan, i, rule, words, by_id, rng, order, contexts, played))
	out.append({"kind": KIND_RETURN, "index": 0, "place": POST_OFFICE, "template": "", "request": null})
	return out


## L'étape de la livraison `i` du plan, dans la maison `order[i]`.
static func _delivery_step(
	plan: SessionPlan, i: int, rule: Dictionary, words: Array, by_id: Dictionary, rng: RandomNumberGenerator, order: Array, contexts: Array, played: Array
) -> Dictionary:
	var delivery: Dictionary = plan.deliveries[i]
	var template: String = delivery["template"]
	var context: Dictionary = contexts[i] if i < contexts.size() and contexts[i] is Dictionary else {}
	var request := ExerciseRequest.new(template, [], int(delivery.get("help_level", 0)), context if not context.is_empty() else null, plan.seed * 10 + i + 1)
	if _is_rule_delivery(delivery, rule):
		request.items = rule_items(rule, words, rng, template, played)
	else:
		request.items = _word_items(delivery["items"], by_id)
		if template == "find_address":
			request.decoys = _decoys(words, delivery["items"], rng)
	var place: String = str(order[i % order.size()]) if not order.is_empty() else POST_OFFICE
	return {"kind": KIND_DELIVERY, "index": i, "place": place, "template": template, "request": request, "context": context}


static func _is_rule_delivery(delivery: Dictionary, rule: Dictionary) -> bool:
	return rule.has("id") and delivery["items"].has(rule["id"])


## La première maison de `houses` que `taken` ne prend pas, au-delà de la place si la tournée n'y est pas
## encore allée ; la première tout court sinon.
static func _free_house(houses: PackedStringArray, taken: Array) -> String:
	var free: Array = Array(houses).filter(func(house: String) -> bool: return not taken.has(house))
	var free_beyond: Array = free.filter(func(house: String) -> bool: return BEYOND_THE_SQUARE.has(house))
	if not free_beyond.is_empty() and not taken.any(func(house: String) -> bool: return BEYOND_THE_SQUARE.has(house)):
		return str(free_beyond[0])
	if not free.is_empty():
		return str(free[0])
	return str(houses[0]) if not houses.is_empty() else POST_OFFICE


## L'ordre des maisons visitées pour une graine : la livraison i va à `house_order(...)[i]`, et une tournée
## va toujours au moins une fois au-delà de la place.
## Connu avant le tirage des contextes, car chaque maison a son habitant (ContextPicker.character_of).
static func house_order(seed: int, houses: PackedStringArray) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed + 2
	var order: Array = Array(houses)
	_shuffle(rng, order)
	_bring_one_beyond_the_square_into_the_round(order)
	return order


static func _bring_one_beyond_the_square_into_the_round(order: Array) -> void:
	var visited: int = mini(SessionPlanner.DELIVERIES, order.size())
	for i: int in visited:
		if BEYOND_THE_SQUARE.has(str(order[i])):
			return
	for later: int in range(visited, order.size()):
		if BEYOND_THE_SQUARE.has(str(order[later])):
			var swapped: Variant = order[visited - 1]
			order[visited - 1] = order[later]
			order[later] = swapped
			return


## Les items de règle d'une livraison jouée par `template` (`played` : les ids déjà joués cette
## semaine). Une forme conjuguée que la semaine n'a pas encore rencontrée passe d'abord, une fois
## chacune ; puis les items pas encore joués avant ceux déjà joués, et à chaque fois ceux qui prennent
## un mot de la liste de la semaine (le nom du pluriel, ou un mot de la phrase à trou) avant les autres.
static func rule_items(rule: Dictionary, words: Array, rng: RandomNumberGenerator, template: String = "", played: Array = []) -> Array:
	if template == Riddle.TEMPLATE:
		return Riddle.delivery(rule, rng, played)
	var week_ids: Array = []
	for w: Variant in words:
		week_ids.append(ExerciseRequest.item_id_of(w))
	var groups: Array = [[], [], [], []]
	for item: Dictionary in _items_of_rule(rule, template):
		var takes_a_week_word: bool = week_ids.any(func(id: String) -> bool: return MissingWord.mentions(item, id)) if template == MissingWord.TEMPLATE else week_ids.has(item["id"])
		groups[(2 if played.has(item["id"]) else 0) + (0 if takes_a_week_word else 1)].append(item)
	var ordered: Array = []
	for group: Array in groups:
		_shuffle(rng, group)
		ordered.append_array(group)
	var count: int = _items_per_rule_delivery(template)
	var met: Dictionary = _forms_met(rule, played, template)
	var out: Array = []
	for item: Dictionary in ordered:
		var form: String = _form_of(item)
		if out.size() < count and form != "" and not met.has(form):
			met[form] = true
			out.append(item)
	for item: Dictionary in ordered:
		if out.size() < count and not out.has(item):
			out.append(item)
	return out


## La forme qu'un item de règle fait rencontrer : celle d'une lettre mouillée, la réponse d'une phrase à trou.
static func _form_of(item: Dictionary) -> String:
	return str(item.get("form", item.get("answer", "")))


## Combien de mots une livraison de mot du gabarit `template` peut porter : `base`, un de plus pour un gabarit rapide.
static func word_delivery_capacity(template: String, base: int) -> int:
	var item_s: int = int(SECONDS_PER_ITEM.get(template, DEFAULT_SECONDS_PER_ITEM))
	return base + 1 if base > 1 and item_s <= QUICK_ITEM_S else base


static func _items_per_rule_delivery(template: String) -> int:
	if template == ConjugationChoice.TEMPLATE:
		return WET_LETTER_ITEMS
	if template == MissingWord.TEMPLATE:
		return MISSING_WORD_ITEMS
	if template == LivingSentence.TEMPLATE:
		return LIVING_SENTENCE_ITEMS
	return ITEMS_PER_DELIVERY


## Les formes de la règle que les items `played` ont fait rencontrer par le gabarit `template` : chaque
## gabarit fait passer toutes les formes à son tour, la lettre mouillée (« sommes ») comme la phrase à
## trou (« a », « est »).
static func _forms_met(rule: Dictionary, played: Array, template: String) -> Dictionary:
	var met: Dictionary = {}
	for item: Dictionary in _items_of_rule(rule, template):
		if played.has(item["id"]):
			met[_form_of(item)] = true
	return met


static func _items_of_rule(rule: Dictionary, template: String) -> Array[Dictionary]:
	if template == MissingWord.TEMPLATE:
		return MissingWord.items_from_rule(rule)
	if template == LivingSentence.TEMPLATE:
		return LivingSentence.items_from_rule(rule)
	if str(rule.get("domain", "")) == "conjugaison":
		return ConjugationChoice.items_from_rule(rule)
	return PluralChoice.items_from_rule(rule)


## Durée estimée de la tournée, en secondes : l'ouverture (leçon `lesson_mode`, fiches des mots de `week_words`
## pas encore dans `shown`), les exercices, les trajets et le retour.
static func estimate_seconds(round_steps: Array[Dictionary], lesson_mode: String = "", week_words: Array = [], shown: Array = []) -> int:
	var total: int = opening_seconds(round_steps, lesson_mode, week_words, shown)
	for step: Dictionary in round_steps:
		if step["kind"] == KIND_RETURN:
			total += WALK_S + RETURN_S
			continue
		if step["kind"] == KIND_DELIVERY or step["kind"] == KIND_BIG:
			total += WALK_S + DELIVERY_DIALOGUE_S
		var request: ExerciseRequest = step["request"]
		total += STEP_INTRO_S + request.items.size() * int(SECONDS_PER_ITEM.get(step["template"], DEFAULT_SECONDS_PER_ITEM))
	return total


## Le temps de l'ouverture : la leçon de la règle, puis une fiche par mot que la tournée présente pour la première fois.
static func opening_seconds(round_steps: Array[Dictionary], lesson_mode: String, week_words: Array, shown: Array) -> int:
	var items: Array = []
	for step: Dictionary in round_steps:
		if step["request"] != null:
			items.append_array((step["request"] as ExerciseRequest).items)
	return int(LESSON_SECONDS.get(lesson_mode, 0)) + WordPresentation.due(items, week_words, shown).size() * WORD_CARD_S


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


## Les leurres d'une rue de livraison : pour chaque mot demandé, les mots de la semaine de sa famille.
static func _decoys(words: Array, items: Array, rng: RandomNumberGenerator) -> Array:
	var pool: Array = []
	var targets: Array = []
	for w: Variant in words:
		if items.has(ExerciseRequest.item_id_of(w)):
			targets.append(w)
		else:
			pool.append(w)
	_shuffle(rng, pool)
	var out: Array = []
	for target: Variant in targets:
		var neighbours: Array = pool
		if pool.size() < DELIVERY_DECOYS:
			neighbours = pool + targets.filter(func(other: Variant) -> bool: return other != target)
		for decoy: Variant in WordKinship.closest(target, neighbours, DELIVERY_DECOYS):
			if not out.has(decoy):
				out.append(decoy)
	return out


static func _shuffle(rng: RandomNumberGenerator, items: Array) -> void:
	for i in range(items.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: Variant = items[i]
		items[i] = items[j]
		items[j] = tmp
