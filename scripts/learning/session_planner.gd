class_name SessionPlanner
extends RefCounted
## Compose une tournée (version simple de docs/02 « Composer une tournée ») :
## un tri du matin puis 3 livraisons, chacune avec un gabarit adapté à l'étape du mot.
## Déterministe à graine ; jamais deux fois le même gabarit dans une tournée.
## Pas encore de contextes de mission ni de mots des semaines passées.

const ROLES: PackedStringArray = ["discover", "practice", "succeed", "review"]
const DELIVERIES: int = 3
const SORT_MIN: int = 4
const SORT_MAX: int = 6
const WORD_STAGES: PackedStringArray = ["hear", "recognize", "rebuild", "write"]


## Rôle de la tournée selon le nombre de tournées déjà jouées dans la semaine (docs/02).
static func role_for(rounds_played: int) -> String:
	return ROLES[clampi(rounds_played, 0, ROLES.size() - 1)]


## Compose le plan.
## - `words` : les mots de la semaine (Dictionary avec `id`, comme WordBank.words).
## - `progress` : fiches par id de mot (WordProgress) ; un mot sans fiche est à `hear`.
## - `registry` : les gabarits disponibles et les étapes qu'ils couvrent.
## - `rule_id` : la règle de la semaine ; une livraison lui est réservée si un gabarit la couvre.
static func make_plan(seed: int, role: String, words: Array, progress: Dictionary, registry: ExerciseRegistry, date: String, rule_id: String = "") -> SessionPlan:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var plan := SessionPlan.new()
	plan.seed = seed
	plan.role = role
	plan.date = date
	var used := {}
	var order: Array[String] = _word_order(rng, role, words, progress, date)

	# Tri du matin : un gabarit « entendre », 4 à 6 mots.
	var sort_template: String = _pick(rng, registry.ids_for_stage("hear"), used)
	if sort_template != "" and not order.is_empty():
		var count: int = mini(order.size(), rng.randi_range(SORT_MIN, SORT_MAX))
		plan.sort = {"template": sort_template, "items": order.slice(0, count)}

	# Livraisons : une pour la règle (si possible), les autres pour les mots les moins avancés.
	var rule_slot: int = -1
	if rule_id != "" and not registry.ids_for_stage("rule").is_empty():
		rule_slot = rng.randi_range(0, DELIVERIES - 1)
	var next_word: int = 0
	for slot in DELIVERIES:
		if slot == rule_slot:
			var rule_template: String = _pick(rng, registry.ids_for_stage("rule"), used)
			if rule_template != "":
				plan.deliveries.append({"template": rule_template, "items": [rule_id], "help_level": 0})
				continue
		while next_word < order.size():
			var id: String = order[next_word]
			next_word += 1
			var record: Dictionary = progress.get(id, {})
			var template: String = ""
			var stage: String = record.get("stage", "hear")
			# L'étape du mot, sinon une étape plus facile : jamais plus dure.
			for rank in range(WordProgress.stage_rank(stage), -1, -1):
				template = _pick(rng, _templates_for(registry, WordProgress.STAGES[rank]), used)
				if template != "":
					break
			if template != "":
				plan.deliveries.append({"template": template, "items": [id], "help_level": int(record.get("help_level", 0))})
				break
	return plan


## Ordre des mots : en découverte, tous mélangés ; sinon d'abord les révisions dues,
## puis les mots les moins avancés (égalités départagées par le tirage).
static func _word_order(rng: RandomNumberGenerator, role: String, words: Array, progress: Dictionary, date: String) -> Array[String]:
	var ids: Array[String] = []
	for w: Variant in words:
		ids.append(ExerciseRequest.item_id_of(w))
	_shuffle(rng, ids)
	if role == "discover":
		return ids
	var keyed: Array = []
	for i in ids.size():
		var record: Dictionary = progress.get(ids[i], {})
		var due: int = 0 if record.is_empty() or WordProgress.is_due(record, date) else 1
		keyed.append([due, WordProgress.stage_rank(record.get("stage", "hear")), i, ids[i]])
	keyed.sort()
	var out: Array[String] = []
	for k: Array in keyed:
		out.append(k[3])
	return out


## Gabarits pour un mot à l'étape `stage` ; un mot acquis accepte tous les gabarits de mot.
static func _templates_for(registry: ExerciseRegistry, stage: String) -> PackedStringArray:
	if stage != "mastered":
		return registry.ids_for_stage(stage)
	var out := PackedStringArray()
	for id: String in registry.ids():
		for s: String in registry.stages_of(id):
			if WORD_STAGES.has(s) and not out.has(id):
				out.append(id)
	return out


## Tire un gabarit pas encore utilisé et le marque utilisé ; "" s'il n'y en a plus.
static func _pick(rng: RandomNumberGenerator, candidates: PackedStringArray, used: Dictionary) -> String:
	var free := PackedStringArray()
	for id: String in candidates:
		if not used.has(id):
			free.append(id)
	if free.is_empty():
		return ""
	var chosen: String = free[rng.randi_range(0, free.size() - 1)]
	used[chosen] = true
	return chosen


## Mélange de Fisher-Yates piloté par `rng` (Array.shuffle() ignore la graine).
static func _shuffle(rng: RandomNumberGenerator, items: Array) -> void:
	for i in range(items.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: Variant = items[i]
		items[i] = items[j]
		items[j] = tmp
