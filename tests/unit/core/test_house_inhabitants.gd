extends GutTest
## #156 : chaque habitant vit dans son bâtiment (HouseA = boulangerie de Mme Farine, HouseB = atelier
## de Zoé, HouseC = jardin de Papi Gaston) : une livraison à une maison se joue avec son habitant,
## et les consignes nomment le lieu, pas une couleur.

const DIRECTOR := preload("res://scripts/core/session_director.gd")
const WORD_BANK := preload("res://scripts/core/word_bank.gd")
const PROGRESS := preload("res://scripts/core/progress.gd")
const WEEK_PATH: String = "res://tests/fixtures/week_ce2.json"
const ROUND_PATH: String = "res://data/round.json"
const HOUSES: PackedStringArray = ["HouseA", "HouseB", "HouseC", "HouseD", "HouseE", "HouseF"]
const MAPPING: Dictionary = {
	"HouseA": "mme_farine", "HouseB": "zoe_peintre", "HouseC": "papi_gaston",
	"HouseD": "basile_meunier", "HouseE": "rose_fermiere", "HouseF": "mila_bibliothecaire",
}
const COLOURS: PackedStringArray = ["jaune", "orange", "verte", "vert", "bleue", "rouge"]

var characters: Dictionary
var lines: Dictionary


func before_each() -> void:
	characters = ContextPicker.load_characters()
	lines = (JSON.parse_string(FileAccess.get_file_as_string(ROUND_PATH)) as Dictionary)["lines"]


func _director() -> Node:
	var bank: Node = autofree(WORD_BANK.new())
	bank.load_file(WEEK_PATH)
	var director: Node = autofree(DIRECTOR.new())
	director.word_bank = bank
	director.progress = autofree(PROGRESS.new())
	return director


func test_each_character_file_names_the_building_where_they_live() -> void:
	for house: String in MAPPING:
		assert_eq(ContextPicker.character_of(house, characters), MAPPING[house], "%s : son habitant" % house)
		assert_eq(characters[MAPPING[house]]["place"], house)
	assert_eq(ContextPicker.character_of("PostOffice", characters), "", "le bureau de poste n'a pas d'habitant")


func test_every_house_context_belongs_to_the_inhabitant_of_a_house() -> void:
	for context: Dictionary in ContextPicker.load_contexts():
		assert_true(MAPPING.values().has(context["character"]), "%s : un habitant qui a sa maison" % context["id"])


func test_pick_with_owners_only_returns_contexts_of_those_inhabitants() -> void:
	var contexts: Array[Dictionary] = ContextPicker.load_contexts()
	var templates := PackedStringArray(["find_address", "fix_label", "parcel_count"])
	var owners := PackedStringArray(["papi_gaston", "mme_farine", "zoe_peintre"])
	for seed in 30:
		var picked: Array[Dictionary] = ContextPicker.pick(templates, contexts, [], seed, owners)
		for i: int in 3:
			assert_eq(picked[i]["character"], owners[i], "graine %d, livraison %d" % [seed, i])
			assert_true((picked[i]["templates"] as Array).has(templates[i]))


func test_a_delivery_is_always_played_with_the_inhabitant_of_its_house() -> void:
	for seed in 40:
		var director: Node = _director()
		director.start_round(seed, "2026-12-21")
		var seen: Dictionary = {}
		var deliveries: int = 0
		for step: Dictionary in director.steps:
			if step["kind"] != RoundBuilder.KIND_DELIVERY:
				continue
			deliveries += 1
			var who: String = str((step["context"] as Dictionary).get("character", ""))
			assert_eq(who, MAPPING[step["place"]], "graine %d : %s reçoit son habitant" % [seed, step["place"]])
			seen[who] = true
		assert_eq(deliveries, 3, "graine %d : trois livraisons" % seed)
		assert_eq(seen.size(), 3, "graine %d : jamais deux fois le même habitant" % seed)


func test_house_order_matches_the_houses_the_round_builder_visits() -> void:
	var director: Node = _director()
	for seed in 20:
		director.start_round(seed, "2026-12-21")
		var order: Array = RoundBuilder.house_order(director.plan.seed, HOUSES)
		var i: int = 0
		for step: Dictionary in director.steps:
			if step["kind"] == RoundBuilder.KIND_DELIVERY:
				assert_eq(step["place"], order[i], "graine %d : la livraison %d va à la maison tirée" % [seed, i])
				i += 1


func test_every_round_goes_at_least_once_beyond_the_square() -> void:
	for seed in 80:
		var visited: Array = RoundBuilder.house_order(seed, HOUSES).slice(0, SessionPlanner.DELIVERIES)
		assert_true(visited.any(func(house: String) -> bool: return RoundBuilder.BEYOND_THE_SQUARE.has(house)), "graine %d : %s" % [seed, visited])


func test_deliveries_are_spread_over_every_place_of_the_village() -> void:
	var seen: Dictionary = {}
	for seed in 80:
		for house: String in RoundBuilder.house_order(seed, HOUSES).slice(0, SessionPlanner.DELIVERIES):
			seen[house] = true
	assert_eq(seen.keys().size(), HOUSES.size(), "chaque lieu reçoit des livraisons : %s" % [seen.keys()])


func test_the_new_places_have_three_expressions_and_their_painted_files() -> void:
	for id: String in ["basile_meunier", "rose_fermiere", "mila_bibliothecaire"]:
		var character: Dictionary = characters[id]
		var files: Array = [character["portrait"], character["expressions"]["happy"], character["expressions"]["puzzled"]]
		assert_eq(files.size(), 3)
		for file: String in files:
			assert_true(ResourceLoader.exists(file), "%s : %s est livré" % [id, file])


func test_an_inhabitant_does_not_replay_a_context_within_three_rounds_when_there_are_enough() -> void:
	# Chaque habitant a trois contextes find_address : jamais le même avant trois tournées.
	var contexts: Array[Dictionary] = ContextPicker.load_contexts()
	var templates := PackedStringArray(["find_address", "find_address", "find_address"])
	for start in 10:
		var recent: Array = []
		var rounds: Array[Array] = []
		for r in 12:
			var seed: int = start * 100 + r
			var owners := PackedStringArray()
			for house: Variant in RoundBuilder.house_order(seed, HOUSES):
				owners.append(ContextPicker.character_of(str(house), characters))
			var ids: Array[String] = ContextPicker.ids_of(ContextPicker.pick(templates, contexts, recent, seed, owners))
			assert_eq(ids.size(), 3)
			for back in mini(2, rounds.size()):
				for id: String in ids:
					assert_false((rounds[rounds.size() - 1 - back] as Array).has(id), "graine %d, tournée %d : « %s » revient trop vite" % [start, r, id])
			rounds.append(ids)
			recent.push_front(ids)


func test_instructions_and_map_labels_name_the_place_not_a_colour() -> void:
	var expected: Dictionary = {
		"HouseA": "boulangerie",
		"HouseB": "rivière",
		"HouseC": "jardin de Papi Gaston",
		"HouseD": "moulin de Basile",
		"HouseE": "ferme de Rose",
		"HouseF": "bibliothèque de Mila",
	}
	for house: String in expected:
		for key: String in ["go_delivery", "go_big"]:
			var line: String = str((lines[key] as Dictionary)[house])
			assert_string_contains(line, expected[house], "%s %s" % [key, house])
			for sentence: String in line.split("."):
				assert_true(ContextPicker.word_count(sentence) <= 10, "%s : « %s » reste court" % [house, sentence])
		var label: String = str((lines["places"] as Dictionary)[house])
		assert_true(ContextPicker.word_count(label) <= 4, "%s : une étiquette courte" % house)
		for text: String in [str((lines["go_delivery"] as Dictionary)[house]), str((lines["go_big"] as Dictionary)[house]), label]:
			for colour: String in COLOURS:
				assert_false(text.to_lower().split(" ").has(colour), "%s : « %s » ne nomme pas une couleur" % [house, text])
	assert_eq((lines["go_delivery"] as Dictionary)["HouseA"], "Livre le colis à la boulangerie.")
	assert_eq((lines["go_delivery"] as Dictionary)["HouseB"], "Livre le colis à l'atelier au bord de la rivière.")
	assert_eq((lines["go_delivery"] as Dictionary)["HouseC"], "Livre le colis au jardin de Papi Gaston.")
