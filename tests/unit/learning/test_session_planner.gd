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


func test_plan_has_sort_and_three_deliveries_with_rule() -> void:
	var progress := {}
	for w: Dictionary in words:
		var rec: Dictionary = WordProgress.new_record(DAY)
		rec["stage"] = "recognize"
		progress[w["id"]] = rec
	var plan: SessionPlan = _plan(7, "practice", progress)
	assert_true(plan.sort["template"] in ["find_address", "sort_mail"])
	assert_between(plan.sort["items"].size(), 4, 6)
	assert_eq(plan.deliveries.size(), 3)
	var rule_deliveries: int = 0
	for d: Dictionary in plan.deliveries:
		if d["template"] == "parcel_count":
			rule_deliveries += 1
			assert_eq(d["items"], ["pluriel_s_x"])
	assert_eq(rule_deliveries, 1)


func test_morning_sort_uses_sort_mail_and_no_delivery_ever_does() -> void:
	for seed in 100:
		for role: String in SessionPlanner.ROLES:
			var plan: SessionPlan = _plan(seed, role)
			assert_eq(plan.sort["template"], "sort_mail", "graine %d, %s" % [seed, role])
			var full: SessionPlan = SessionPlanner.fill_round(plan, words, {}, registry, 3)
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
	assert_eq(plan.sort["items"][0], "lapin")


func test_too_few_templates_shortens_round_instead_of_repeating() -> void:
	var small := ExerciseRegistry.new()
	small.register("find_address", FAKE, PackedStringArray(["hear", "recognize"]))
	small.register("fix_label", FAKE, PackedStringArray(["recognize", "rebuild"]))
	var plan: SessionPlan = SessionPlanner.make_plan(5, "discover", words, {}, small, DAY)
	assert_eq(plan.templates(), PackedStringArray(["find_address"]), "les mots à « hear » n'ont qu'un gabarit")


func test_role_for_rounds_played() -> void:
	assert_eq(SessionPlanner.role_for(0), "discover")
	assert_eq(SessionPlanner.role_for(1), "practice")
	assert_eq(SessionPlanner.role_for(2), "succeed")
	assert_eq(SessionPlanner.role_for(5), "review")
