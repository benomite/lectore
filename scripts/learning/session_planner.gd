class_name SessionPlanner
extends RefCounted
## Compose une tournée (version simple de docs/02 « Composer une tournée ») :
## un tri du matin puis 3 livraisons, chacune avec un gabarit adapté à l'étape du mot.
## Déterministe à graine ; jamais deux fois le même gabarit dans une tournée, ni deux fois de suite le même
## gabarit pour un mot (ou une règle) quand un autre est permis ; on préfère ceux qu'il n'a pas encore eus.
## Le rôle choisit les gabarits : discover = entendre/reconnaître, practice = reconstruire,
## succeed = grosse livraison (plan.big_delivery), review = mots dus, tout gabarit jusqu'à leur étape.
## La règle de la semaine a, à chaque tournée, une livraison par gabarit qui la joue, sans prendre toute la tournée aux mots.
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
## - `rule_id` : la règle de la semaine ; une livraison par gabarit qui la couvre lui est réservée, une livraison de mot au moins restant.
static func make_plan(seed: int, role: String, words: Array, progress: Dictionary, registry: ExerciseRegistry, date: String, rule_id: String = "") -> SessionPlan:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var plan := SessionPlan.new()
	plan.seed = seed
	plan.role = role
	plan.date = date
	var used := {}
	var order: Array[String] = _word_order(rng, role, words, progress, date)
	if role == "succeed":
		plan.big_delivery = true
		for id: String in order.slice(0, LetterBuilder.MAX_SENTENCES):
			plan.big_items.append(id)
	var crowd: Dictionary = {}
	for id: String in order:
		var last: String = _last_template(progress.get(id, {}))
		if last != "":
			crowd[last] = int(crowd.get(last, 0)) + 1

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
		plan.sort = {"template": sort_template, "items": _sort_items(order, count, sort_template, progress), "avoid": _last_with(order, sort_template, progress)}

	# Livraisons : une pour la règle (si possible), les autres pour les mots les moins avancés.
	var rule_templates: PackedStringArray = _rule_templates(registry, rule_id)
	var rule_slots: Array[int] = []
	if rule_id != "" and not rule_templates.is_empty():
		var first_slot: int = rng.randi_range(0, DELIVERIES - 1)
		var declared: int = maxi(1, RuleCatalog.templates_of(rule_id).size())
		for offset: int in mini(mini(rule_templates.size(), declared), DELIVERIES - 1):
			rule_slots.append((first_slot + offset) % DELIVERIES)
	var next_word: int = 0
	var delivery_order: Array[String] = _sort_last(order, _played_sort_ids(plan, words))
	for slot in DELIVERIES:
		if rule_slots.has(slot):
			var rule_template: String = _rule_template(rule_templates, used, progress.get(rule_id, {}))
			if rule_template != "":
				used[rule_template] = true
				plan.deliveries.append({"template": rule_template, "items": [rule_id], "help_level": 0})
				continue
		while next_word < delivery_order.size():
			var id: String = delivery_order[next_word]
			next_word += 1
			var record: Dictionary = progress.get(id, {})
			var template: String = ""
			var stage: String = target_stage(role, record.get("stage", "hear"))
			# Les gabarits permis par le rôle, du plus voulu au plus facile (jamais plus dur que l'étape visée).
			# D'abord sans le gabarit de la dernière fois du mot (et de préférence un gabarit qu'il n'a pas
			# encore eu) ; s'il n'y a pas d'autre gabarit permis, le même plutôt que pas de livraison.
			var tiers: Array[PackedStringArray] = _tiers(registry, role, stage)
			for tier: PackedStringArray in tiers:
				template = _pick_for(rng, tier, used, record, true, crowd)
				if template != "":
					break
			if template == "":
				for tier: PackedStringArray in tiers:
					template = _pick(rng, tier, used)
					if template != "":
						break
			if template != "":
				plan.deliveries.append({"template": template, "items": [id], "help_level": int(record.get("help_level", 0))})
				break
	return plan


## Les gabarits de l'étape `rule` qui savent jouer la règle (champ `templates` du catalogue), dans
## l'ordre du catalogue : un gabarit de pluriel ne joue pas une règle de conjugaison. Règle hors catalogue : tous.
static func _rule_templates(registry: ExerciseRegistry, rule_id: String) -> PackedStringArray:
	var all: PackedStringArray = registry.ids_for_stage("rule")
	var allowed: PackedStringArray = RuleCatalog.templates_of(rule_id)
	if allowed.is_empty():
		return all
	var out := PackedStringArray()
	for id: String in allowed:
		if all.has(id):
			out.append(id)
	return out


## Le gabarit de la livraison de règle : le moins joué de la semaine (`record`, l'historique de la
## règle cette semaine), puis pas celui de la dernière fois, puis le premier dans l'ordre du
## catalogue. Une règle à deux gabarits les alterne donc d'une tournée à l'autre, et la semaine
## s'ouvre sur le premier (« être et avoir » : la lettre mouillée, qui fait passer les personnes).
static func _rule_template(candidates: PackedStringArray, used: Dictionary, record: Dictionary) -> String:
	var plays: Dictionary = {}
	for entry: Variant in record.get("history", []):
		var template: String = str((entry as Dictionary).get("template", ""))
		plays[template] = int(plays.get(template, 0)) + 1
	var last: String = _last_template(record)
	var best: String = ""
	for id: String in candidates:
		if used.has(id):
			continue
		if best == "" or _rule_rank(id, plays, last) < _rule_rank(best, plays, last):
			best = id
	return best


static func _rule_rank(template: String, plays: Dictionary, last: String) -> int:
	return int(plays.get(template, 0)) * 2 + (1 if template == last else 0)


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
	var order: Array[String] = _sort_last(_word_order(rng, role, words, progress, plan.date), _played_sort_ids(plan, words))

	# Livraisons manquantes : le gabarit le moins joué parmi ceux de l'étape du mot (ou plus facile).
	for id: String in order:
		if out.deliveries.size() >= DELIVERIES:
			break
		if delivered.has(id):
			continue
		var record: Dictionary = progress.get(id, {})
		var template: String = _least_used(rng, _candidates(registry, role, target_stage(role, record.get("stage", "hear"))), uses, record)
		if template == "":
			continue
		uses[template] = int(uses.get(template, 0)) + 1
		delivered[id] = true
		out.deliveries.append({"template": template, "items": [id], "help_level": int(record.get("help_level", 0))})

	# Livraisons de mot plus fournies : d'autres mots que le même gabarit sait jouer.
	for delivery: Dictionary in out.deliveries:
		if registry.stages_of(delivery["template"]).has("rule"):
			continue
		# Deux passes : d'abord les mots qui n'ont pas encore eu ce gabarit, puis les autres, sauf ceux
		# qui l'ont eu à leur dernière apparition (sauf s'il n'y a pas d'autre gabarit permis).
		for pass_index in 2:
			for id: String in order:
				if delivery["items"].size() >= items_per_delivery:
					break
				if delivered.has(id):
					continue
				var record: Dictionary = progress.get(id, {})
				var candidates: PackedStringArray = _joinable(registry, role, target_stage(role, record.get("stage", "hear")))
				if not candidates.has(delivery["template"]):
					continue
				if _last_template(record) == delivery["template"] and candidates.size() > 1:
					continue
				if pass_index == 0 and _seen(record).has(delivery["template"]):
					continue
				delivered[id] = true
				delivery["items"].append(id)

	# Aucun mot oublié (#145) : chaque mot est joué à chaque tournée ordinaire, au tri ou en livraison.
	# Un mot que ni le tri ni une livraison n'a pris rejoint une livraison dont le gabarit lui est permis
	# (jamais plus dur que son étape), sans celui de sa dernière apparition ; d'abord là où il reste de la
	# place, sinon en dépassant la taille (mieux vaut une livraison un peu plus fournie qu'un mot oublié).
	var played: Array = _played_sort_ids(out, words)
	for id: String in order:
		if delivered.has(id) or played.has(id):
			continue
		var record: Dictionary = progress.get(id, {})
		var candidates: PackedStringArray = _joinable(registry, role, target_stage(role, record.get("stage", "hear")))
		var last: String = _last_template(record)
		var target: Dictionary = {}
		for roomy_only in [true, false]:
			for delivery: Dictionary in out.deliveries:
				var template: String = delivery["template"]
				if registry.stages_of(template).has("rule") or not candidates.has(template):
					continue
				if template == last and candidates.size() > 1:
					continue
				if roomy_only and delivery["items"].size() >= items_per_delivery:
					continue
				if target.is_empty() or (not _seen(record).has(template) and _seen(record).has(target["template"])):
					target = delivery
			if not target.is_empty():
				break
		if not target.is_empty():
			delivered[id] = true
			target["items"].append(id)
	return out


## Les gabarits permis pour un mot, du plus voulu au plus facile, selon le rôle :
## discover → au plus reconnaître, puis plus facile ; un mot encore à entendre, une fois les gabarits
## « entendre » pris, y reconnaît aussi (« entendre et reconnaître les 10 mots », docs/02), sans les
## gabarits d'orthographe : les livraisons d'une tournée de découverte ne rejouent pas `find_address` ;
## practice → reconstruire d'abord, puis plus facile seulement s'il n'y en a pas ;
## autres rôles → l'étape du mot puis plus facile.
static func _tiers(registry: ExerciseRegistry, role: String, stage: String) -> Array[PackedStringArray]:
	var out: Array[PackedStringArray] = []
	var top: int = WordProgress.stage_rank(stage)
	var recognize: int = WordProgress.stage_rank("recognize")
	if role == "discover":
		top = mini(top, recognize)
	elif role == "practice":
		top = mini(top, WordProgress.stage_rank("rebuild"))
	for rank in range(top, -1, -1):
		out.append(_templates_for(registry, WordProgress.STAGES[rank]))
	if role == "discover" and top < recognize:
		out.append(_without_spelling(_templates_for(registry, "recognize")))
	return out


## Les gabarits d'une livraison que fill_round ajoute pour un mot (à plat).
static func _candidates(registry: ExerciseRegistry, role: String, stage: String) -> PackedStringArray:
	if role == "discover" or role == "practice":
		for tier: PackedStringArray in _tiers(registry, role, stage):
			if not tier.is_empty():
				return tier
		return PackedStringArray()
	return _templates_up_to(registry, stage)


## Les gabarits des livraisons déjà dans la tournée qu'un mot peut rejoindre : en découverte, tous ceux
## de ses paliers (`fix_label` reçoit aussi des mots à entendre) ; ailleurs, ceux de `_candidates`.
static func _joinable(registry: ExerciseRegistry, role: String, stage: String) -> PackedStringArray:
	if role != "discover":
		return _candidates(registry, role, stage)
	var out := PackedStringArray()
	for tier: PackedStringArray in _tiers(registry, role, stage):
		for id: String in tier:
			if not out.has(id):
				out.append(id)
	return out


## Gabarits d'un mot à l'étape `stage` ou à une étape plus facile.
static func _templates_up_to(registry: ExerciseRegistry, stage: String) -> PackedStringArray:
	var out := PackedStringArray()
	for rank in range(WordProgress.stage_rank(stage), -1, -1):
		for id: String in _templates_for(registry, WordProgress.STAGES[rank]):
			if not out.has(id):
				out.append(id)
	return out


## Le gabarit le moins utilisé de la tournée (égalités départagées par le tirage) ; "" si aucun.
## Sans répéter le gabarit de la dernière apparition du mot (`record`) quand un autre est permis,
## et de préférence parmi ceux qu'il n'a pas encore eus.
static func _least_used(rng: RandomNumberGenerator, candidates: PackedStringArray, uses: Dictionary, record: Dictionary = {}) -> String:
	candidates = _fresh(candidates, record)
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
			# À étape égale, d'abord les mots qui ont rencontré le moins de gabarits (variété sur la semaine).
			keyed.append([due, _seen(record).size(), WordProgress.stage_rank(record.get("stage", "hear")), i, ids[i]])
	keyed.sort()
	var out: Array[String] = []
	for k: Array in keyed:
		out.append(k[k.size() - 1])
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


static func _without_spelling(templates: PackedStringArray) -> PackedStringArray:
	var out := PackedStringArray()
	for id: String in templates:
		if not SpellingPuzzle.TEMPLATES.has(id):
			out.append(id)
	return out


## Le gabarit de la dernière apparition du mot (dernière entrée de son historique) ; "" s'il n'en a pas.
static func _last_template(record: Dictionary) -> String:
	var history: Array = record.get("history", [])
	if history.is_empty():
		return ""
	return str((history[history.size() - 1] as Dictionary).get("template", ""))


## Les gabarits que le mot a déjà rencontrés (son historique).
static func _seen(record: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	for entry: Variant in record.get("history", []):
		var template: String = str((entry as Dictionary).get("template", ""))
		if not out.has(template):
			out.append(template)
	return out


## Les gabarits permis pour un mot sans celui de sa dernière apparition, et de préférence ceux qu'il
## n'a pas encore eus. S'il n'y a pas d'autre gabarit permis, ils sont rendus tels quels.
static func _fresh(candidates: PackedStringArray, record: Dictionary) -> PackedStringArray:
	var last: String = _last_template(record)
	var seen: PackedStringArray = _seen(record)
	var others := PackedStringArray()
	var unseen := PackedStringArray()
	for id: String in candidates:
		if id == last:
			continue
		others.append(id)
		if not seen.has(id):
			unseen.append(id)
	if not unseen.is_empty():
		return unseen
	return others if not others.is_empty() else candidates


## L'ordre des livraisons : les mots du tri passent après les autres, pour que chaque mot soit
## vu à chaque tournée (au tri ou en livraison) plutôt que deux fois pour certains et jamais pour d'autres.
static func _sort_last(order: Array[String], sorted: Array) -> Array[String]:
	var out: Array[String] = []
	var tail: Array[String] = []
	for id: String in order:
		if sorted.has(id):
			tail.append(id)
		else:
			out.append(id)
	out.append_array(tail)
	return out


## Les mots que le tri jouera vraiment : `sort_mail` choisit ses colis parmi tous les mots
## (`SortMailPlan.select`, comme le fait RoundBuilder), pas seulement parmi ceux du plan. Les livraisons
## laissent ces mots-là au tri pour que chaque mot soit vu à chaque tournée (#145).
static func _played_sort_ids(plan: SessionPlan, words: Array) -> Array:
	if plan.sort.is_empty():
		return []
	if plan.sort["template"] != SORT_TEMPLATE:
		return plan.sort.get("items", [])
	var out: Array = []
	for w: Variant in SortMailPlan.select(words, plan.sort["items"], plan.seed, plan.sort.get("avoid", [])):
		out.append(ExerciseRequest.item_id_of(w))
	return out


## Les mots dont la dernière apparition était ce gabarit : le tri (`SortMailPlan.select`, qui choisit
## ses colis parmi tous les mots) ne les reprend que faute d'autres.
static func _last_with(order: Array[String], template: String, progress: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for id: String in order:
		if _last_template(progress.get(id, {})) == template:
			out.append(id)
	return out


## Les mots du tri : les premiers de l'ordre, sans ceux dont la dernière apparition était déjà ce
## gabarit (sauf s'il n'y a pas assez d'autres mots pour remplir le tri).
static func _sort_items(order: Array[String], count: int, template: String, progress: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var repeats: Array[String] = []
	for id: String in order:
		if _last_template(progress.get(id, {})) == template:
			repeats.append(id)
		else:
			out.append(id)
	out.append_array(repeats)
	return out.slice(0, count)


## Comme `_pick`, mais pour un mot : sans le gabarit de sa dernière apparition ; avec `prefer_unseen`,
## de préférence un gabarit qu'il n'a pas encore eu. "" s'il n'y a pas d'autre gabarit libre.
## `crowd` (gabarit → nombre de mots qui l'ont eu en dernier) départage : on prend le gabarit qui laisse
## le plus de mots libres de le jouer à cette tournée (ceux qui l'ont eu en dernier ne le rejouent pas).
static func _pick_for(rng: RandomNumberGenerator, candidates: PackedStringArray, used: Dictionary, record: Dictionary, prefer_unseen: bool = false, crowd: Dictionary = {}) -> String:
	var last: String = _last_template(record)
	var seen: PackedStringArray = _seen(record)
	var free := PackedStringArray()
	var unseen := PackedStringArray()
	for id: String in candidates:
		if used.has(id) or id == last:
			continue
		free.append(id)
		if not seen.has(id):
			unseen.append(id)
	if prefer_unseen and not unseen.is_empty():
		free = unseen
	if free.is_empty():
		return ""
	var fewest: int = 1 << 30
	for id: String in free:
		fewest = mini(fewest, int(crowd.get(id, 0)))
	var roomy := PackedStringArray()
	for id: String in free:
		if int(crowd.get(id, 0)) == fewest:
			roomy.append(id)
	free = roomy
	var chosen: String = free[rng.randi_range(0, free.size() - 1)]
	used[chosen] = true
	return chosen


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
