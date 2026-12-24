class_name SessionPlanner
extends RefCounted
## Compose une tournée (version simple de docs/02 « Composer une tournée ») :
## un tri du matin puis 3 livraisons, chacune avec un gabarit adapté à l'étape du mot.
## Déterministe à graine ; jamais deux fois le même gabarit dans une tournée.
## Le rôle choisit les gabarits : discover = entendre/reconnaître, practice = reconstruire (+ la règle),
## succeed = grosse livraison (plan.big_delivery), review = mots dus, tout gabarit jusqu'à leur étape.
## Pas encore de contextes de mission ni de mots des semaines passées.

const ROLES: PackedStringArray = ["discover", "practice", "succeed", "review"]
const DELIVERIES: int = 3
const SORT_MIN: int = 4
const SORT_MAX: int = 6
const WORD_STAGES: PackedStringArray = ["hear", "recognize", "rebuild", "write"]
## Le gabarit du tri du matin : il ne sert qu'au tri, jamais à une livraison.
const SORT_TEMPLATE: String = "sort_mail"


## Rôle de la tournée selon le nombre de tournées déjà jouées dans la semaine (docs/02).
static func role_for(rounds_played: int) -> String:
	return ROLES[clampi(rounds_played, 0, ROLES.size() - 1)]


## L'étape que la tournée vise pour un mot à l'étape `stage` : celle du mot, sauf en tournée 2
## (`practice`, « recomposer les mots », docs/02) où elle monte d'une marche, jusqu'à `write` :
## c'est là que `tricky_part` et `letter_stamps` entrent dans la semaine. Un mot acquis reste acquis.
static func target_stage(role: String, stage: String) -> String:
	if role != "practice" or stage == "mastered":
		return stage
	return WordProgress.STAGES[mini(WordProgress.stage_rank(stage) + 1, WordProgress.stage_rank("write"))]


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
	if role == "succeed":
		plan.big_delivery = true
		for w: Variant in words:
			plan.big_items.append(ExerciseRequest.item_id_of(w))
	var used := {}
	var order: Array[String] = _word_order(rng, role, words, progress, date)

	# Tri du matin : un gabarit « entendre », 4 à 6 mots (quel que soit le rôle).
	var sort_template: String = _pick(rng, registry.ids_for_stage("hear"), used)
	# Le tri se joue avec `sort_mail` quand il existe : `sort_mail` ne sert jamais à une livraison
	# (voir _templates_for) et le gabarit tiré, qui ne sert pas au tri, est rendu aux livraisons
	# (sinon une tournée « découverte » n'aurait parfois plus qu'un seul gabarit).
	if sort_template != "" and registry.stages_of(SORT_TEMPLATE).has("hear"):
		used.erase(sort_template)
		used[SORT_TEMPLATE] = true
		sort_template = SORT_TEMPLATE
	if sort_template != "" and not order.is_empty():
		var count: int = mini(order.size(), rng.randi_range(SORT_MIN, SORT_MAX))
		plan.sort = {"template": sort_template, "items": order.slice(0, count)}

	# Livraisons : une pour la règle (si possible), les autres pour les mots les moins avancés.
	var rule_templates: PackedStringArray = _rule_templates(registry, rule_id)
	var rule_slot: int = -1
	if rule_id != "" and role != "discover" and not rule_templates.is_empty():
		rule_slot = rng.randi_range(0, DELIVERIES - 1)
	var next_word: int = 0
	for slot in DELIVERIES:
		if slot == rule_slot:
			var rule_template: String = _pick(rng, rule_templates, used)
			if rule_template != "":
				plan.deliveries.append({"template": rule_template, "items": [rule_id], "help_level": 0})
				continue
		while next_word < order.size():
			var id: String = order[next_word]
			next_word += 1
			var record: Dictionary = progress.get(id, {})
			var template: String = ""
			var stage: String = target_stage(role, record.get("stage", "hear"))
			# Les gabarits permis par le rôle, du plus voulu au plus facile (jamais plus dur que l'étape visée).
			for tier: PackedStringArray in _tiers(registry, role, stage):
				template = _pick(rng, tier, used)
				if template != "":
					break
			if template != "":
				plan.deliveries.append({"template": template, "items": [id], "help_level": int(record.get("help_level", 0))})
				break
	return plan


## Les gabarits de l'étape `rule` qui savent jouer la règle (champ `templates` du catalogue) :
## un gabarit de pluriel ne joue pas une règle de conjugaison. Règle hors catalogue : tous.
static func _rule_templates(registry: ExerciseRegistry, rule_id: String) -> PackedStringArray:
	var all: PackedStringArray = registry.ids_for_stage("rule")
	var allowed: PackedStringArray = RuleCatalog.templates_of(rule_id)
	if allowed.is_empty():
		return all
	var out := PackedStringArray()
	for id: String in all:
		if allowed.has(id):
			out.append(id)
	return out


## Complète un plan pour qu'il se joue comme une tournée entière (P1-11) : toujours
## DELIVERIES livraisons, et jusqu'à `items_per_delivery` mots par livraison de mot.
## make_plan raccourcit la tournée plutôt que de répéter un gabarit ; ici, quand les gabarits
## manquent (le prototype n'en a que trois), une livraison reprend le gabarit le moins joué de
## la tournée, avec d'autres mots : trois livraisons comptent plus que la variété. Jamais un
## gabarit plus dur que l'étape du mot. Les mots restent ceux de make_plan, puis les autres
## dans l'ordre du tirage ; un mot n'est livré qu'une fois (tri + 1 livraison au plus).
static func fill_round(plan: SessionPlan, words: Array, progress: Dictionary, registry: ExerciseRegistry, items_per_delivery: int = 1) -> SessionPlan:
	var rng := RandomNumberGenerator.new()
	rng.seed = plan.seed + 1
	var out := SessionPlan.new()
	out.seed = plan.seed
	out.role = plan.role
	out.date = plan.date
	out.big_delivery = plan.big_delivery
	out.big_items = plan.big_items.duplicate()
	out.sort = plan.sort.duplicate(true)
	for delivery: Dictionary in plan.deliveries:
		out.deliveries.append(delivery.duplicate(true))
	var uses: Dictionary = {}
	for template: String in out.templates():
		uses[template] = int(uses.get(template, 0)) + 1
	var delivered: Dictionary = {}
	for delivery: Dictionary in out.deliveries:
		if registry.stages_of(delivery["template"]).has("rule"):
			continue
		for id: Variant in delivery["items"]:
			delivered[str(id)] = true
	var role: String = plan.role if plan.role != "" else "practice"
	var order: Array[String] = _word_order(rng, role, words, progress, plan.date)

	# Livraisons manquantes : le gabarit le moins joué parmi ceux de l'étape du mot (ou plus facile).
	for id: String in order:
		if out.deliveries.size() >= DELIVERIES:
			break
		if delivered.has(id):
			continue
		var record: Dictionary = progress.get(id, {})
		var template: String = _least_used(rng, _candidates(registry, role, target_stage(role, record.get("stage", "hear"))), uses)
		if template == "":
			continue
		uses[template] = int(uses.get(template, 0)) + 1
		delivered[id] = true
		out.deliveries.append({"template": template, "items": [id], "help_level": int(record.get("help_level", 0))})

	# Livraisons de mot plus fournies : d'autres mots que le même gabarit sait jouer.
	for delivery: Dictionary in out.deliveries:
		if registry.stages_of(delivery["template"]).has("rule"):
			continue
		for id: String in order:
			if delivery["items"].size() >= items_per_delivery:
				break
			if delivered.has(id):
				continue
			var record: Dictionary = progress.get(id, {})
			if _candidates(registry, role, target_stage(role, record.get("stage", "hear"))).has(delivery["template"]):
				delivered[id] = true
				delivery["items"].append(id)
	return out


## Les gabarits permis pour un mot, du plus voulu au plus facile, selon le rôle :
## discover → au plus reconnaître, puis plus facile ; practice → reconstruire d'abord, puis plus facile
## seulement s'il n'y en a pas ; autres rôles → l'étape du mot puis plus facile.
static func _tiers(registry: ExerciseRegistry, role: String, stage: String) -> Array[PackedStringArray]:
	var out: Array[PackedStringArray] = []
	var top: int = WordProgress.stage_rank(stage)
	if role == "discover":
		top = mini(top, WordProgress.stage_rank("recognize"))
	elif role == "practice":
		top = mini(top, WordProgress.stage_rank("rebuild"))
	for rank in range(top, -1, -1):
		out.append(_templates_for(registry, WordProgress.STAGES[rank]))
	return out


## Tous les gabarits permis (à plat) pour compléter une tournée.
static func _candidates(registry: ExerciseRegistry, role: String, stage: String) -> PackedStringArray:
	if role == "discover" or role == "practice":
		for tier: PackedStringArray in _tiers(registry, role, stage):
			if not tier.is_empty():
				return tier
		return PackedStringArray()
	return _templates_up_to(registry, stage)


## Gabarits d'un mot à l'étape `stage` ou à une étape plus facile.
static func _templates_up_to(registry: ExerciseRegistry, stage: String) -> PackedStringArray:
	var out := PackedStringArray()
	for rank in range(WordProgress.stage_rank(stage), -1, -1):
		for id: String in _templates_for(registry, WordProgress.STAGES[rank]):
			if not out.has(id):
				out.append(id)
	return out


## Le gabarit le moins utilisé de la tournée (égalités départagées par le tirage) ; "" si aucun.
static func _least_used(rng: RandomNumberGenerator, candidates: PackedStringArray, uses: Dictionary) -> String:
	var best := PackedStringArray()
	var best_uses: int = 1 << 30
	for id: String in candidates:
		var n: int = int(uses.get(id, 0))
		if n < best_uses:
			best_uses = n
			best = PackedStringArray([id])
		elif n == best_uses:
			best.append(id)
	if best.is_empty():
		return ""
	return best[rng.randi_range(0, best.size() - 1)]


## Ordre des mots : en découverte, tous mélangés ; en révision, d'abord les révisions dues par
## date (boîte de Leitner), la plus ancienne en premier ; sinon d'abord les révisions dues,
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
		if role == "review":
			keyed.append([due, str(record.get("next_review", "")), i, ids[i]])
		else:
			keyed.append([due, WordProgress.stage_rank(record.get("stage", "hear")), i, ids[i]])
	keyed.sort()
	var out: Array[String] = []
	for k: Array in keyed:
		out.append(k[3])
	return out


## Gabarits pour un mot à l'étape `stage` ; un mot acquis accepte tous les gabarits de mot.
static func _templates_for(registry: ExerciseRegistry, stage: String) -> PackedStringArray:
	var out := PackedStringArray()
	if stage != "mastered":
		for id: String in registry.ids_for_stage(stage):
			if id != SORT_TEMPLATE:
				out.append(id)
		return out
	for id: String in registry.ids():
		if id == SORT_TEMPLATE:
			continue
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
