extends GutTest
## P1-11 : une tournée entière se compose avec les gabarits du prototype : un tri, trois
## livraisons, un retour ; elle est dimensionnée pour 10 à 15 minutes avec une liste de 10 mots.

const WEEK_PATH: String = "res://tests/fixtures/week_ce2.json"
const RULE_PATH: String = "res://data/rules/pluriel_s_x.json"
const HOUSES: PackedStringArray = ["HouseA", "HouseB", "HouseC"]
const DAY: String = "2026-12-21"

var registry: ExerciseRegistry
var week: Dictionary
var rule: Dictionary


func before_each() -> void:
	registry = ExerciseRegistry.create_default()
	week = JSON.parse_string(FileAccess.get_file_as_string(WEEK_PATH))
	rule = JSON.parse_string(FileAccess.get_file_as_string(RULE_PATH))


func _progress_at(stage: String) -> Dictionary:
	var progress := {}
	for w: Dictionary in week["words"]:
		var rec: Dictionary = WordProgress.new_record(DAY)
		rec["stage"] = stage
		progress[w["id"]] = rec
	return progress


func _round(seed: int, role: String, progress: Dictionary) -> SessionPlan:
	var plan: SessionPlan = SessionPlanner.make_plan(seed, role, week["words"], progress, registry, DAY, week["rule_id"])
	return SessionPlanner.fill_round(plan, week["words"], progress, registry, RoundBuilder.ITEMS_PER_DELIVERY)


func _steps(plan: SessionPlan) -> Array[Dictionary]:
	return RoundBuilder.steps(plan, week["words"], rule, HOUSES)


func test_fresh_week_gets_three_deliveries_and_return_without_any_mail_sorting() -> void:
	# Semaine neuve : tous les mots à « hear ». make_plan seul n'aurait qu'une livraison.
	for seed in 30:
		var plan: SessionPlan = _round(seed, "discover", {})
		assert_eq(plan.deliveries.size(), 3, "graine %d : trois livraisons" % seed)
		var steps: Array[Dictionary] = _steps(plan)
		var kinds: Array = steps.map(func(s: Dictionary) -> String: return s["kind"])
		assert_eq(kinds, ["delivery", "delivery", "delivery", "return"], "graine %d" % seed)
		for step: Dictionary in steps:
			assert_ne(step["template"], "sort_mail", "graine %d : plus de tri du courrier" % seed)


func test_every_stage_gets_three_deliveries_never_harder_than_the_word() -> void:
	for stage: String in WordProgress.STAGES:
		for seed in 20:
			var progress: Dictionary = _progress_at(stage)
			var plan: SessionPlan = _round(seed, "practice", progress)
			assert_eq(plan.deliveries.size(), 3, "%s, graine %d" % [stage, seed])
			for d: Dictionary in plan.deliveries:
				if d["template"] == "parcel_count":
					continue
				# La tournée 2 (practice) vise une marche au-dessus de l'étape du mot (docs/02).
				var allowed: PackedStringArray = SessionPlanner._templates_up_to(registry, SessionPlanner.target_stage("practice", stage))
				assert_true(allowed.has(d["template"]), "%s pas plus dur que %s" % [d["template"], stage])


func test_round_two_brings_in_the_three_spelling_templates() -> void:
	# Mots reconnus : la tournée 2 les fait recomposer ; mots à peine entendus : reconnaître.
	var seen := {}
	for seed in 60:
		for stage: String in ["hear", "recognize", "rebuild"]:
			for d: Dictionary in _round(seed, "practice", _progress_at(stage)).deliveries:
				seen[d["template"]] = true
	for id: String in ["odd_one_out", "tricky_part", "letter_stamps"]:
		assert_true(seen.has(id), "%s apparaît en tournée 2" % id)


func test_round_one_does_not_stretch_the_words() -> void:
	assert_eq(SessionPlanner.target_stage("discover", "hear"), "hear")
	assert_eq(SessionPlanner.target_stage("practice", "hear"), "recognize")
	assert_eq(SessionPlanner.target_stage("practice", "write"), "write")
	assert_eq(SessionPlanner.target_stage("practice", "mastered"), "mastered")
	for seed in 30:
		for d: Dictionary in _round(seed, "discover", {}).deliveries:
			assert_false(["tricky_part", "letter_stamps", "odd_one_out"].has(d["template"]), "la découverte reste facile")


func test_fill_round_keeps_make_plan_deliveries_and_spreads_words() -> void:
	var progress: Dictionary = _progress_at("recognize")
	var plan: SessionPlan = SessionPlanner.make_plan(7, "practice", week["words"], progress, registry, DAY, week["rule_id"])
	var full: SessionPlan = SessionPlanner.fill_round(plan, week["words"], progress, registry, 3)
	for i: int in plan.deliveries.size():
		assert_eq(full.deliveries[i]["template"], plan.deliveries[i]["template"])
	var seen := {}
	for d: Dictionary in full.deliveries:
		if d["template"] == "parcel_count":
			continue
		assert_between(d["items"].size(), 1, 3)
		for id: String in d["items"]:
			assert_false(seen.has(id), "« %s » livré une seule fois" % id)
			seen[id] = true


func test_fill_round_is_deterministic() -> void:
	for seed: int in [1, 42, 999]:
		assert_eq(_round(seed, "discover", {}).to_dict(), _round(seed, "discover", {}).to_dict())


func test_requests_carry_words_decoys_and_rule_items() -> void:
	var plan: SessionPlan = _round(3, "discover", {})
	for step: Dictionary in _steps(plan):
		if step["kind"] == "return":
			assert_null(step["request"])
			assert_eq(step["place"], "PostOffice")
			continue
		var request: ExerciseRequest = step["request"]
		assert_gt(request.items.size(), 0, "%s a des items" % step["template"])
		for item: Variant in request.items:
			assert_true(item is Dictionary, "un item est un mot ou un item de règle, pas un id nu")
		if step["template"] == "parcel_count":
			assert_eq(request.items[0]["rule_id"], "pluriel_s_x")
		elif step["kind"] == "delivery" and step["template"] == "find_address":
			assert_gt(request.decoys.size(), 0, "une rue avec d'autres maisons")
	var places: Array = _steps(plan).filter(func(s: Dictionary) -> bool: return s["kind"] == "delivery").map(func(s: Dictionary) -> String: return s["place"])
	places.sort()
	assert_eq(places, Array(HOUSES), "une maison par livraison")


func test_round_with_a_ten_word_week_lasts_10_to_15_minutes() -> void:
	# Estimation (RoundBuilder.SECONDS_PER_ITEM) ; le vrai chrono est dans l'historique.
	for stage: String in ["hear", "recognize", "rebuild", "write"]:
		for role: String in SessionPlanner.ROLES:
			for seed in 20:
				var progress: Dictionary = {} if stage == "hear" else _progress_at(stage)
				var plan: SessionPlan = SessionPlanner.make_plan(seed, role, week["words"], progress, registry, DAY, week["rule_id"])
				var round_seconds := func(candidate: SessionPlan) -> int: return RoundBuilder.estimate_seconds(_steps(candidate))
				var minutes: float = int(round_seconds.call(RoundBuilder.fill_to_duration(plan, week["words"], progress, registry, round_seconds))) / 60.0
				assert_between(minutes, 10.0, 15.0, "%s, %s, graine %d : %.1f min" % [stage, role, seed, minutes])


func test_the_opening_counts_in_the_estimate_lesson_reminder_and_one_card_per_new_word() -> void:
	var steps: Array[Dictionary] = _steps(_round(3, "discover", {}))
	var bare: int = RoundBuilder.estimate_seconds(steps)
	assert_eq(RoundBuilder.estimate_seconds(steps, RuleLesson.FULL), bare + 60)
	assert_eq(RoundBuilder.estimate_seconds(steps, RuleLesson.REMINDER), bare + 20)
	var presented: Array = []
	var ids: Array = []
	for word: Dictionary in week["words"]:
		var with_meaning: Dictionary = word.duplicate()
		with_meaning["meaning"] = "Une phrase qui dit le mot."
		presented.append(with_meaning)
		ids.append(word["id"])
	var card_seconds: int = RoundBuilder.opening_seconds(steps, "", presented, [])
	assert_gt(card_seconds, 0)
	assert_eq(card_seconds % RoundBuilder.WORD_CARD_S, 0, "quinze secondes par fiche")
	assert_eq(RoundBuilder.estimate_seconds(steps, "", presented), bare + card_seconds)
	assert_eq(RoundBuilder.estimate_seconds(steps, "", presented, ids), bare, "un mot déjà présenté n'a plus sa fiche")


func test_a_round_under_ten_minutes_takes_one_more_delivery_of_one_to_three_items() -> void:
	var plan: SessionPlan = SessionPlanner.make_plan(1, "practice", week["words"], {}, registry, DAY, week["rule_id"])
	var longer: SessionPlan = RoundBuilder.fill_to_duration(plan, week["words"], {}, registry, func(candidate: SessionPlan) -> int: return RoundBuilder.MIN_ROUND_S - 1 + candidate.deliveries.size())
	assert_eq(longer.deliveries.size(), SessionPlanner.DELIVERIES + 1)
	for delivery: Dictionary in longer.deliveries:
		if delivery["template"] != "parcel_count":
			assert_between(delivery["items"].size(), 1, RoundBuilder.ITEMS_PER_DELIVERY)
	var long_enough: SessionPlan = RoundBuilder.fill_to_duration(plan, week["words"], {}, registry, func(_candidate: SessionPlan) -> int: return RoundBuilder.MIN_ROUND_S)
	assert_eq(long_enough.deliveries.size(), SessionPlanner.DELIVERIES, "dix minutes : pas de livraison de plus")
	var over_the_ceiling: SessionPlan = RoundBuilder.fill_to_duration(plan, week["words"], {}, registry, func(candidate: SessionPlan) -> int: return RoundBuilder.MAX_ROUND_S + 1 if candidate.deliveries.size() > SessionPlanner.DELIVERIES else 1)
	assert_eq(over_the_ceiling.deliveries.size(), SessionPlanner.DELIVERIES, "le plafond de quinze minutes refuse la livraison de plus")


func test_every_reward_has_an_id_a_text_and_a_known_kind() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/rewards.json"))
	var kinds: Array = []
	for reward: Dictionary in data["rewards"]:
		assert_ne(str(reward["id"]), "")
		assert_ne(str(reward["text"]), "")
		assert_true(["stamp", "decoration", "bike_part"].has(reward["kind"]), "%s : genre connu" % reward["id"])
		kinds.append(reward["kind"])
	assert_true(kinds.has("decoration"), "au moins une décoration pour le bureau")


func test_reward_never_depends_on_results() -> void:
	var rewards: Array = [{"id": "a", "text": "A"}, {"id": "b", "text": "B"}]
	assert_eq(RoundBuilder.reward_for(rewards, [], 0)["id"], "a")
	assert_eq(RoundBuilder.reward_for(rewards, ["a"], 1)["id"], "b")
	assert_false(RoundBuilder.reward_for(rewards, ["a", "b"], 5).is_empty(), "tout gagné : on en redonne une")


func test_find_address_decoys_are_of_the_family_of_the_asked_word() -> void:
	for seed in 30:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed
		var decoys: Array = RoundBuilder._decoys(week["words"], ["cadeau"], rng)
		assert_eq(decoys.size(), RoundBuilder.DELIVERY_DECOYS)
		for decoy: Dictionary in decoys:
			assert_true(str(decoy["text"]).ends_with("eau"), "graine %d : « %s » finit comme cadeau" % [seed, decoy["text"]])

func test_every_door_of_a_find_address_street_is_of_the_family_of_the_asked_word() -> void:
	for seed in 30:
		for step: Dictionary in _steps(_round(seed, "discover", {})):
			if step["template"] != "find_address":
				continue
			var request: ExerciseRequest = step["request"]
			for item: Dictionary in request.items:
				var asked_is_expression: bool = str(item["text"]).contains(" ")
				var peers: Array = request.decoys.filter(func(d: Dictionary) -> bool: return str(d["text"]).contains(" ") == asked_is_expression)
				var doors: Array = WordKinship.closest(item["text"], request.decoys, RoundBuilder.DELIVERY_DECOYS)
				var door_peers: Array = doors.filter(func(d: Dictionary) -> bool: return str(d["text"]).contains(" ") == asked_is_expression)
				assert_eq(door_peers.size(), mini(peers.size(), RoundBuilder.DELIVERY_DECOYS), "graine %d : les portes de « %s » sont de sa nature autant que la livraison le permet" % [seed, item["text"]])
