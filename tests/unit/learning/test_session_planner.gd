extends GutTest
## P1-10 : un plan de tournée est déterministe à graine et n'utilise jamais deux fois le même gabarit.

const FAKE := "res://tests/fixtures/exercises/fake_exercise.gd"
const DAY: String = "2026-12-14"

var registry: ExerciseRegistry
var words: Array = []


func before_each() -> void:
	registry = ExerciseRegistry.new()
	registry.register("find_address", FAKE, PackedStringArray(["hear", "recognize"]))
	registry.register("sort_mail", FAKE, PackedStringArray(["hear", "recognize"]))
	registry.register("odd_one_out", FAKE, PackedStringArray(["recognize"]))
	registry.register("fix_label", FAKE, PackedStringArray(["recognize", "rebuild"]))
	registry.register("tricky_part", FAKE, PackedStringArray(["rebuild"]))
	registry.register("parcel_count", FAKE, PackedStringArray(["rule"]))
	words = []
	for id: String in ["chapeau", "gateau", "cheval", "chateau", "il_faut", "maison", "bateau", "oiseau", "jardin", "lapin"]:
		words.append({"id": id, "text": id, "syllables": [id]})


func _plan(seed: int, role: String = "practice", progress: Dictionary = {}) -> SessionPlan:
	return SessionPlanner.make_plan(seed, role, words, progress, registry, DAY, "pluriel_s_x")


func test_same_seed_gives_same_plan() -> void:
	for seed: int in [1, 42, 9999]:
		assert_eq(_plan(seed).to_dict(), _plan(seed).to_dict(), "graine %d" % seed)


func test_different_seeds_vary_the_plan() -> void:
	var plans := {}
	for seed in 20:
		plans[JSON.stringify(_plan(seed).to_dict()["deliveries"])] = true
	assert_gt(plans.size(), 1, "les exercices changent d'une tournée à l'autre")


func test_round_never_uses_the_same_template_twice() -> void:
	for seed in 200:
		for role: String in SessionPlanner.ROLES:
			var templates: PackedStringArray = _plan(seed, role).templates()
			var seen := {}
			for t: String in templates:
				if seen.has(t):
					fail_test("graine %d, %s : « %s » deux fois dans %s" % [seed, role, t, templates])
					return
				seen[t] = true
	pass_test("aucun gabarit répété sur 800 tournées")


func test_plan_has_three_deliveries_with_rule() -> void:
	var progress := {}
	for w: Dictionary in words:
		var rec: Dictionary = WordProgress.new_record(DAY)
		rec["stage"] = "recognize"
		progress[w["id"]] = rec
	var plan: SessionPlan = _plan(7, "practice", progress)
	assert_eq(plan.deliveries.size(), 3)
	var rule_deliveries: int = 0
	for d: Dictionary in plan.deliveries:
		if d["template"] == "parcel_count":
			rule_deliveries += 1
			assert_eq(d["items"], ["pluriel_s_x"])
	assert_eq(rule_deliveries, 1)


func test_the_round_has_no_mail_sorting_and_no_delivery_is_one() -> void:
	for seed in 100:
		for role: String in SessionPlanner.ROLES:
			var plan: SessionPlan = _plan(seed, role)
			var full: SessionPlan = SessionPlanner.fill_round(plan, words, {}, registry, 3)
			assert_false(plan.templates().has("sort_mail"), "graine %d, %s : pas de tri du courrier" % [seed, role])
			for d: Dictionary in full.deliveries:
				assert_ne(d["template"], "sort_mail", "le tri n'est pas une livraison")


func test_delivery_template_matches_word_stage() -> void:
	var progress := {}
	for w: Dictionary in words:
		var rec: Dictionary = WordProgress.new_record(DAY)
		rec["stage"] = "rebuild"
		rec["help_level"] = 2
		progress[w["id"]] = rec
	for seed in 50:
		for d: Dictionary in _plan(seed, "practice", progress).deliveries:
			if d["template"] != "parcel_count":
				assert_true(registry.stages_of(d["template"]).has("rebuild"), "%s couvre rebuild" % d["template"])
				assert_eq(d["help_level"], 2, "l'aide vient de la fiche du mot")


func test_without_template_for_stage_falls_back_to_easier_stage() -> void:
	var progress := {}
	for w: Dictionary in words:
		var rec: Dictionary = WordProgress.new_record(DAY)
		rec["stage"] = "write"
		progress[w["id"]] = rec
	var plan: SessionPlan = SessionPlanner.make_plan(11, "practice", words, progress, registry, DAY)
	assert_eq(plan.deliveries.size(), 3, "aucun gabarit « write » : des gabarits plus faciles prennent le relais")
	for d: Dictionary in plan.deliveries:
		assert_false(registry.stages_of(d["template"]).has("write"))


func test_least_advanced_words_come_first_outside_discovery() -> void:
	var progress := {}
	for w: Dictionary in words:
		var rec: Dictionary = WordProgress.new_record(DAY)
		rec["stage"] = "write"
		rec["next_review"] = "2026-12-30"
		progress[w["id"]] = rec
	progress["lapin"]["stage"] = "hear"
	var plan: SessionPlan = SessionPlanner.make_plan(3, "practice", words, progress, registry, DAY)
	var delivered_words: Array = []
	for d: Dictionary in plan.deliveries:
		if not registry.stages_of(d["template"]).has("rule"):
			delivered_words.append_array(d["items"])
	assert_eq(delivered_words[0], "lapin", "le mot le moins avancé est livré le premier")


func test_too_few_templates_shortens_round_instead_of_repeating() -> void:
	var small := ExerciseRegistry.new()
	small.register("find_address", FAKE, PackedStringArray(["hear", "recognize"]))
	small.register("fix_label", FAKE, PackedStringArray(["recognize", "rebuild"]))
	var progress := {}
	for w: Dictionary in words:
		var rec: Dictionary = WordProgress.new_record(DAY)
		rec["stage"] = "recognize"
		progress[w["id"]] = rec
	var plan: SessionPlan = SessionPlanner.make_plan(5, "discover", words, progress, small, DAY)
	assert_lte(plan.deliveries.size(), 2, "deux gabarits au plus, jamais répétés")
	var seen_templates: Array = plan.templates()
	for template: String in seen_templates:
		assert_eq(seen_templates.count(template), 1, "%s n'est joué qu'une fois" % template)
	var hear_plan: SessionPlan = SessionPlanner.make_plan(5, "discover", words, {}, small, DAY)
	assert_lte(hear_plan.deliveries.size(), 2)
	small.register("tricky_part", FAKE, PackedStringArray(["rebuild"]))
	small.register("odd_one_out", FAKE, PackedStringArray(["recognize"]))
	for d: Dictionary in SessionPlanner.make_plan(5, "discover", words, {}, small, DAY).deliveries:
		assert_ne(d["template"], "tricky_part", "jamais un gabarit d'orthographe à la découverte (#62)")
	var tiny := ExerciseRegistry.new()
	tiny.register("find_address", FAKE, PackedStringArray(["hear"]))
	assert_eq(SessionPlanner.make_plan(5, "discover", words, {}, tiny, DAY).templates(), PackedStringArray(["find_address"]))


func test_role_for_rounds_played() -> void:
	assert_eq(SessionPlanner.role_for(0), "discover")
	assert_eq(SessionPlanner.role_for(1), "practice")
	assert_eq(SessionPlanner.role_for(2), "succeed")
	assert_eq(SessionPlanner.role_for(5), "review")


func _all_at(stage: String) -> Dictionary:
	var progress := {}
	for w: Dictionary in words:
		var rec: Dictionary = WordProgress.new_record(DAY)
		rec["stage"] = stage
		progress[w["id"]] = rec
	return progress


func test_discover_gives_words_only_hear_or_recognize_and_meets_the_rule_once() -> void:
	for stage: String in ["hear", "rebuild", "write"]:
		for seed in 30:
			var plan: SessionPlan = _plan(seed, "discover", _all_at(stage))
			assert_true(plan.templates().size() > 1)
			for t: String in plan.templates():
				var stages: PackedStringArray = registry.stages_of(t)
				assert_true(stages.has("hear") or stages.has("recognize") or stages.has("rule"), "%s à %s" % [t, stage])
			var filled: SessionPlan = SessionPlanner.fill_round(plan, words, _all_at(stage), registry)
			var rules: int = 0
			for t: String in filled.templates():
				if registry.stages_of(t).has("rule"):
					rules += 1
				assert_false(t == "tricky_part", "fill_round : jamais plus dur")
			assert_eq(rules, 1, "la tournée 1 est la première rencontre avec la règle")


func test_practice_prefers_rebuild_and_has_a_rule_delivery() -> void:
	for seed in 50:
		var plan: SessionPlan = _plan(seed, "practice", _all_at("rebuild"))
		var rules: int = 0
		var rebuilds: int = 0
		for d: Dictionary in plan.deliveries:
			if registry.stages_of(d["template"]).has("rule"):
				rules += 1
			elif registry.stages_of(d["template"]).has("rebuild"):
				rebuilds += 1
		assert_gte(rules, 1, "au moins une livraison de règle")
		assert_eq(rebuilds, 2, "les autres reconstruisent (fix_label, tricky_part)")


func test_practice_falls_back_to_easier_stage_without_rebuild_template() -> void:
	var small := ExerciseRegistry.new()
	small.register("find_address", FAKE, PackedStringArray(["hear", "recognize"]))
	small.register("odd_one_out", FAKE, PackedStringArray(["recognize"]))
	var plan: SessionPlan = SessionPlanner.make_plan(4, "practice", words, _all_at("rebuild"), small, DAY)
	assert_eq(plan.deliveries.size(), 2, "pas de gabarit pour reconstruire : find_address et odd_one_out servent en repli")
	for d: Dictionary in plan.deliveries:
		assert_true(d["template"] in ["find_address", "odd_one_out"])


func test_practice_fill_round_keeps_rebuild_and_rule() -> void:
	var plan: SessionPlan = SessionPlanner.fill_round(_plan(8, "practice", _all_at("rebuild")), words, _all_at("rebuild"), registry)
	assert_eq(plan.deliveries.size(), 3)
	for d: Dictionary in plan.deliveries:
		var stages: PackedStringArray = registry.stages_of(d["template"])
		assert_true(stages.has("rebuild") or stages.has("rule"))


func test_practice_never_gives_a_word_a_template_harder_than_its_target_stage() -> void:
	for seed in 30:
		var plan: SessionPlan = SessionPlanner.fill_round(_plan(seed, "practice", _all_at("hear")), words, _all_at("hear"), registry)
		for d: Dictionary in plan.deliveries:
			if not registry.stages_of(d["template"]).has("rule"):
				# La tournée 2 vise une marche au-dessus (#62) : reconnaître au plus, jamais reconstruire.
				var stages: PackedStringArray = registry.stages_of(d["template"])
				assert_true(stages.has("hear") or stages.has("recognize"), "%s pour un mot à hear" % d["template"])
				assert_false(stages.has("rebuild") and not stages.has("recognize"), "%s trop dur pour un mot à hear" % d["template"])


func test_succeed_is_marked_big_delivery_with_week_words() -> void:
	var plan: SessionPlan = _plan(3, "succeed")
	assert_true(plan.big_delivery)
	assert_eq(plan.big_items.size(), LetterBuilder.MAX_SENTENCES, "une lettre courte, pas tous les mots")
	for id: String in plan.big_items:
		assert_true(words.any(func(w: Dictionary) -> bool: return w["id"] == id), "%s est un mot de la semaine" % id)
	assert_eq(plan.to_dict()["big_delivery"], true)
	assert_eq(SessionPlanner.fill_round(plan, words, {}, registry).big_delivery, true, "fill_round garde la marque")
	assert_false(_plan(3, "practice").big_delivery)
	assert_false(_plan(3, "review").big_delivery)


func test_review_orders_words_by_due_date_and_allows_any_template_up_to_stage() -> void:
	var progress := _all_at("recognize")
	progress["lapin"]["next_review"] = "2026-12-01"
	progress["jardin"]["next_review"] = "2026-12-05"
	progress["maison"]["next_review"] = "2026-12-03"
	for id: String in progress:
		if not id in ["lapin", "jardin", "maison"]:
			progress[id]["next_review"] = "2027-01-30"
	var plan: SessionPlan = _plan(2, "review", progress)
	var delivered_words: Array = []
	for d: Dictionary in plan.deliveries:
		if not registry.stages_of(d["template"]).has("rule"):
			delivered_words.append_array(d["items"])
	assert_eq(delivered_words, ["lapin", "maison"], "les mots les plus dus sont livrés les premiers")
	for seed in 30:
		for d: Dictionary in _plan(seed, "review", progress).deliveries:
			assert_false(registry.stages_of(d["template"]).has("rebuild") and not registry.stages_of(d["template"]).has("recognize"), "jamais plus dur que l'étape du mot")


func test_role_depends_on_rounds_played_only_and_new_list_restarts() -> void:
	assert_eq(SessionPlanner.role_for(0), "discover", "une nouvelle liste repart à la tournée 1")
	assert_eq(SessionPlanner.role_for(3), "review")
	var a: SessionPlan = SessionPlanner.make_plan(9, "practice", words, {}, registry, "2026-12-14")
	var b: SessionPlan = SessionPlanner.make_plan(9, "practice", words, {}, registry, "2026-12-20")
	assert_eq(a.templates(), b.templates(), "la date ne change pas le plan")


## #145 : une semaine simulée (tournées découverte → entraînement → grande livraison → révision),
## chaque résultat étant écrit dans la fiche du mot comme le fait Progress.
const WEEK_ROLES: PackedStringArray = ["discover", "practice", "succeed", "review"]


## La vraie chaîne : planificateur → RoundBuilder.steps (vrai tri `SortMailPlan.select`, `typewriter` à la
## grande livraison) avec le registre du jeu et la semaine de 10 mots de tests/fixtures/week_ce2.json.
func _play_week(seed: int) -> Dictionary:
	var reg := ExerciseRegistry.create_default()
	var week: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/week_ce2.json"))
	var rule: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/rules/pluriel_s_x.json"))
	var letter: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/letters/lettre.json"))
	var week_words: Array = week["words"]
	var progress := {}
	var history := {}  # id -> gabarits dans l'ordre où le mot les a rencontrés
	for round_index in WEEK_ROLES.size():
		var date: String = WordProgress.add_days(DAY, round_index)
		var plan: SessionPlan = SessionPlanner.make_plan(seed + round_index * 1000, WEEK_ROLES[round_index], week_words, progress, reg, date, week["rule_id"])
		plan = SessionPlanner.fill_round(plan, week_words, progress, reg, RoundBuilder.ITEMS_PER_DELIVERY)
		for step: Dictionary in RoundBuilder.steps(plan, week_words, rule, PackedStringArray(["A", "B", "C"]), [], letter):
			if step["request"] == null:
				continue
			var template: String = step["template"]
			var ids: Array[String] = []
			if reg.stages_of(template).has("rule"):
				ids.append(str(week["rule_id"]))
			else:
				for item: Variant in (step["request"] as ExerciseRequest).items:
					ids.append(ExerciseRequest.item_id_of(item))
			for id: String in ids:
				var result := ExerciseResult.new()
				result.item_id = id
				result.success = true
				result.attempts = 1
				var record: Dictionary = progress.get(id, WordProgress.new_record(date))
				progress[id] = WordProgress.apply_result(record, result, template, date, "s%d" % round_index)
				if not history.has(id):
					history[id] = []
				history[id].append(template)
	return history


func test_simulated_week_never_repeats_a_template_for_a_word_in_a_row() -> void:
	for seed in 40:
		var history: Dictionary = _play_week(seed)
		for id: String in history:
			if id == "pluriel_s_x":
				continue  # exception documentée : une règle dont le catalogue ne permet qu'un gabarit (`templates`) le rejoue forcément
			var seq: Array = history[id]
			for i in range(1, seq.size()):
				assert_ne(seq[i], seq[i - 1], "graine %d, %s : %s" % [seed, id, seq])


func test_simulated_week_plays_each_word_at_least_once() -> void:
	# Le registre du jeu a, pour chaque étape d'un mot, de quoi en faire rencontrer trois sur la semaine
	# (grande livraison `typewriter` comprise).
	var week: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/week_ce2.json"))
	for seed in 40:
		var history: Dictionary = _play_week(seed)
		for w: Dictionary in week["words"]:
			assert_true(history.has(w["id"]), "graine %d : %s apparaît dans la semaine" % [seed, w["id"]])
			var distinct := {}
			for t: String in history.get(w["id"], []):
				distinct[t] = true
			# Une tournée ne porte pas tous les mots (les laissés passent en premier à la suivante) ; la lettre courte
			# de la grande livraison ne porte que quelques mots.
			var in_the_letter: bool = history.get(w["id"], []).has("typewriter")
			assert_gte(distinct.size(), 2 if in_the_letter else 1, "graine %d, %s : %s" % [seed, w["id"], history.get(w["id"], [])])


func test_planner_avoids_the_last_template_of_a_word_and_a_rule() -> void:
	var progress := _all_at("recognize")
	for w: Dictionary in words:
		progress[w["id"]]["history"] = [{"template": "fix_label"}]
	# Une règle hors catalogue (pas de champ `templates`) : tous les gabarits de l'étape `rule` sont permis.
	# (`pluriel_s_x` ne permet que `parcel_count` : il n'y aurait pas d'autre gabarit à lui donner.)
	progress["regle_test"] = {"history": [{"template": "parcel_count"}]}
	var small := ExerciseRegistry.new()
	small.register("fix_label", FAKE, PackedStringArray(["recognize", "rebuild"]))
	small.register("odd_one_out", FAKE, PackedStringArray(["recognize"]))
	small.register("shopping_list", FAKE, PackedStringArray(["recognize"]))
	small.register("parcel_count", FAKE, PackedStringArray(["rule"]))
	small.register("typo_rule", FAKE, PackedStringArray(["rule"]))
	for seed in 30:
		var plan: SessionPlan = SessionPlanner.make_plan(seed, "succeed", words, progress, small, DAY, "regle_test")
		for d: Dictionary in plan.deliveries:
			assert_ne(d["template"], "fix_label", "graine %d : le mot l'a eu la dernière fois" % seed)
			assert_ne(d["template"], "parcel_count", "graine %d : la règle l'a eue la dernière fois" % seed)
		var full: SessionPlan = SessionPlanner.fill_round(plan, words, progress, small, 3)
		for d: Dictionary in full.deliveries:
			assert_ne(d["template"], "fix_label")
			assert_ne(d["template"], "parcel_count")


func test_a_word_whose_only_allowed_template_is_its_last_sits_the_round_out() -> void:
	var only := ExerciseRegistry.new()
	only.register("find_address", FAKE, PackedStringArray(["hear"]))
	var progress := _all_at("hear")
	for w: Dictionary in words:
		progress[w["id"]]["history"] = [{"template": "find_address"}]
	var plan: SessionPlan = SessionPlanner.make_plan(1, "discover", words, progress, only, DAY)
	assert_eq(plan.deliveries.size(), 0, "pas d'autre gabarit permis : les mots passent leur tour plutôt que de rejouer le même")
	var full: SessionPlan = SessionPlanner.fill_round(plan, words, progress, only, 3)
	assert_eq(full.deliveries.size(), 0, "fill_round ne rend pas non plus son dernier gabarit à un mot")
