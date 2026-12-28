extends GutTest
## P1-14 : les habitants et les contextes de mission sont des données ; chaque livraison reçoit un
## contexte, et un contexte ne revient pas avant trois tournées.

const WEEK_PATH: String = "res://tests/fixtures/week_ce2.json"
const RULE_PATH: String = "res://data/rules/pluriel_s_x.json"
const HOUSES: PackedStringArray = ["HouseA", "HouseB", "HouseC"]
const TEMPLATES: PackedStringArray = ["find_address", "fix_label", "parcel_count"]
const LINE_KINDS: PackedStringArray = ["intro", "hint"]

var contexts: Array[Dictionary]
var characters: Dictionary


func before_each() -> void:
	contexts = ContextPicker.load_contexts()
	characters = ContextPicker.load_characters()


func _lines_of(context: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for value: Variant in (context["lines"] as Dictionary).values():
		if value is Array:
			for line: Variant in value:
				out.append(str(line))
		else:
			out.append(str(value))
	return out


func test_at_least_three_inhabitants_and_six_contexts_exist_as_data() -> void:
	assert_gte(characters.size(), 3, "trois habitants")
	assert_gte(contexts.size(), 6, "six contextes de mission")
	var owners: Dictionary = {}
	for context: Dictionary in contexts:
		owners[context["character"]] = true
	assert_gte(owners.size(), 3, "les trois habitants ont leurs contextes")
	for template: String in TEMPLATES:
		var n: int = contexts.filter(func(c: Dictionary) -> bool: return (c["templates"] as Array).has(template)).size()
		assert_gte(n, 3, "au moins trois contextes pour %s" % template)


func test_every_inhabitant_has_a_name_a_portrait_path_and_every_context_an_inhabitant() -> void:
	for id: String in characters:
		var character: Dictionary = characters[id]
		assert_eq(character["id"], id)
		assert_ne(str(character["name"]), "", "%s a un nom" % id)
		assert_true(str(character["portrait"]).begins_with("res://assets/art/perso/"), "%s : le portrait est dans assets/art/perso/" % id)
	for context: Dictionary in contexts:
		assert_true(characters.has(context["character"]), "%s : habitant connu" % context["id"])


func test_every_line_fits_a_bubble_and_every_house_context_greets() -> void:
	for context: Dictionary in contexts:
		assert_true((context["lines"] as Dictionary).has("greeting"), "%s a un salut" % context["id"])
		for line: String in _lines_of(context):
			assert_true(ContextPicker.word_count(line) <= 10, "%s : « %s » tient en 10 mots" % [context["id"], line])


func test_word_count_ignores_lone_punctuation() -> void:
	assert_eq(ContextPicker.word_count("Oh là là ! J'ai compté des gâteaux de travers !"), 9)
	assert_eq(ContextPicker.word_count("Un deux trois quatre cinq six sept huit neuf dix onze"), 11)
	assert_eq(ContextPicker.word_count("Écoute bien : 3 oiseaux."), 4)


func test_every_context_has_two_reactions_to_vary_the_laugh() -> void:
	for context: Dictionary in contexts:
		assert_gte((context["lines"]["error"] as Array).size(), 2, "%s : de quoi varier" % context["id"])


func test_one_context_per_delivery_for_its_template_never_twice_in_a_round() -> void:
	for seed in 40:
		var picked: Array[Dictionary] = ContextPicker.pick(TEMPLATES, contexts, [], seed)
		assert_eq(picked.size(), 3)
		var ids: Array[String] = ContextPicker.ids_of(picked)
		assert_eq(ids.size(), 3, "graine %d : un contexte par livraison" % seed)
		for i: int in 3:
			assert_true((picked[i]["templates"] as Array).has(TEMPLATES[i]), "le contexte joue son gabarit")
		var unique: Dictionary = {}
		for id: String in ids:
			unique[id] = true
		assert_eq(unique.size(), 3, "graine %d : jamais le même contexte dans une tournée" % seed)


func test_same_seed_same_inhabitants() -> void:
	for seed in 10:
		assert_eq(ContextPicker.ids_of(ContextPicker.pick(TEMPLATES, contexts, [], seed)),
			ContextPicker.ids_of(ContextPicker.pick(TEMPLATES, contexts, [], seed)))


func test_no_context_repeats_within_three_rounds() -> void:
	for start in 20:
		var recent: Array = []
		var rounds: Array[Array] = []
		for r in 12:
			var ids: Array[String] = ContextPicker.ids_of(ContextPicker.pick(TEMPLATES, contexts, recent, start * 100 + r))
			for back in mini(2, rounds.size()):
				for id: String in ids:
					assert_false((rounds[rounds.size() - 1 - back] as Array).has(id),
						"graine %d, tournée %d : « %s » déjà vu il y a %d tournée(s)" % [start, r, id, back + 1])
			rounds.append(ids)
			recent.push_front(ids)


func test_a_real_round_of_hear_words_never_replays_a_context_within_three_rounds() -> void:
	# Début de semaine : tous les mots sont à « hear », la tournée joue find_address, fix_label et
	# parcel_count : il faut au moins trois contextes de chacun pour tenir trois tournées.
	for template: String in ["find_address", "fix_label"]:
		var playable: int = contexts.filter(func(c: Dictionary) -> bool: return (c["templates"] as Array).has(template)).size()
		assert_gte(playable, 3, "trois contextes jouables par %s" % template)
	var registry: ExerciseRegistry = ExerciseRegistry.create_default()
	var week: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(WEEK_PATH))
	for start in 20:
		var recent: Array = []
		var rounds: Array[Array] = []
		for r in 12:
			var seed: int = start * 100 + r
			var plan: SessionPlan = SessionPlanner.make_plan(seed, "discover", week["words"], {}, registry, "2026-12-21", week["rule_id"])
			plan = SessionPlanner.fill_round(plan, week["words"], {}, registry, RoundBuilder.ITEMS_PER_DELIVERY)
			var templates := PackedStringArray()
			for delivery: Dictionary in plan.deliveries:
				templates.append(str(delivery["template"]))
			var ids: Array[String] = ContextPicker.ids_of(ContextPicker.pick(templates, contexts, recent, seed))
			assert_eq(ids.size(), templates.size(), "un contexte par livraison")
			for back in mini(2, rounds.size()):
				for id: String in ids:
					assert_false((rounds[rounds.size() - 1 - back] as Array).has(id),
						"graine %d, tournée %d : « %s » déjà vu il y a %d tournée(s)" % [start, r, id, back + 1])
			rounds.append(ids)
			recent.push_front(ids)


func test_a_week_without_rule_plays_find_address_twice_and_still_never_replays_within_three_rounds() -> void:
	# Semaine sans règle (le parent a choisi « aucune »), tous les mots à « hear » : la tournée
	# joue deux find_address et un fix_label, donc six contextes find_address au moins pour tenir trois tournées.
	var fa: int = contexts.filter(func(c: Dictionary) -> bool: return (c["templates"] as Array).has("find_address")).size()
	assert_gte(fa, 6, "six contextes jouables par find_address")
	var registry: ExerciseRegistry = ExerciseRegistry.create_default()
	var week: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(WEEK_PATH))
	for start in 20:
		var recent: Array = []
		var rounds: Array[Array] = []
		for r in 12:
			var seed: int = start * 100 + r
			var plan: SessionPlan = SessionPlanner.make_plan(seed, "discover", week["words"], {}, registry, "2026-12-21", "")
			plan = SessionPlanner.fill_round(plan, week["words"], {}, registry, RoundBuilder.ITEMS_PER_DELIVERY)
			var templates := PackedStringArray()
			for delivery: Dictionary in plan.deliveries:
				templates.append(str(delivery["template"]))
			var ids: Array[String] = ContextPicker.ids_of(ContextPicker.pick(templates, contexts, recent, seed))
			assert_eq(ids.size(), templates.size(), "un contexte par livraison (%s)" % ",".join(templates))
			for back in mini(2, rounds.size()):
				for id: String in ids:
					assert_false((rounds[rounds.size() - 1 - back] as Array).has(id),
						"graine %d, tournée %d : « %s » déjà vu il y a %d tournée(s)" % [start, r, id, back + 1])
			rounds.append(ids)
			recent.push_front(ids)


func test_a_template_without_context_gets_none_instead_of_blocking() -> void:
	var picked: Array[Dictionary] = ContextPicker.pick(PackedStringArray(["inconnu", "find_address"]), contexts, [], 1)
	assert_eq(picked[0], {})
	assert_false(picked[1].is_empty())
	assert_eq(ContextPicker.ids_of(picked).size(), 1)


func test_round_builder_hands_each_delivery_its_context_to_the_exercise() -> void:
	var registry: ExerciseRegistry = ExerciseRegistry.create_default()
	var week: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(WEEK_PATH))
	var rule: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(RULE_PATH))
	var plan: SessionPlan = SessionPlanner.make_plan(3, "discover", week["words"], {}, registry, "2026-12-21", week["rule_id"])
	plan = SessionPlanner.fill_round(plan, week["words"], {}, registry, RoundBuilder.ITEMS_PER_DELIVERY)
	var templates := PackedStringArray()
	for delivery: Dictionary in plan.deliveries:
		templates.append(str(delivery["template"]))
	var picked: Array[Dictionary] = ContextPicker.pick(templates, contexts, [], 3)
	var steps: Array[Dictionary] = RoundBuilder.steps(plan, week["words"], rule, HOUSES, picked)
	var i: int = 0
	for step: Dictionary in steps:
		if step["kind"] != RoundBuilder.KIND_DELIVERY:
			continue
		assert_eq(step["context"], picked[i])
		assert_eq((step["request"] as ExerciseRequest).context, picked[i], "l'exercice reçoit les répliques de l'habitant")
		i += 1
	assert_eq(i, 3)
	var without: Array[Dictionary] = RoundBuilder.steps(plan, week["words"], rule, HOUSES)
	assert_null((without[0]["request"] as ExerciseRequest).context, "sans contexte : les répliques par défaut")
