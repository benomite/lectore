extends GutTest
## #342 : chaque exercice commence par une réplique de l'habitant qui dit pourquoi on le fait dans l'histoire.

const DELIVERY_TEMPLATES: PackedStringArray = [
	"find_address", "fix_label", "parcel_count", "living_sentence", "riddle", "wet_letter", "missing_word",
	"odd_one_out", "tricky_part", "letter_stamps", "syllable_typewriter",
]

var characters: Dictionary = {}
var contexts: Array[Dictionary] = []


func before_each() -> void:
	characters = ContextPicker.load_characters()
	contexts = ContextPicker.load_contexts()


func _house_inhabitants() -> PackedStringArray:
	var out := PackedStringArray()
	for id: String in characters:
		if str((characters[id] as Dictionary).get("place", "")).begins_with("House"):
			out.append(id)
	out.sort()
	return out


func _contexts_of(inhabitant: String, template: String) -> Array[Dictionary]:
	return contexts.filter(func(context: Dictionary) -> bool:
		return context["character"] == inhabitant and (context["templates"] as Array).has(template))


func test_every_house_inhabitant_opens_every_delivery_exercise_with_a_line() -> void:
	var inhabitants: PackedStringArray = _house_inhabitants()
	assert_gte(inhabitants.size(), 6, "les six habitants des maisons")
	for inhabitant: String in inhabitants:
		for template: String in DELIVERY_TEMPLATES:
			var found: Array[Dictionary] = _contexts_of(inhabitant, template)
			assert_false(found.is_empty(), "%s a une demande pour %s" % [inhabitant, template])
			for context: Dictionary in found:
				var greeting: String = str((context["lines"] as Dictionary).get("greeting", ""))
				assert_ne(greeting, "", "%s : il dit pourquoi" % context["id"])
				assert_lte(ContextPicker.word_count(greeting), 10, "%s : « %s » tient en une bulle" % [context["id"], greeting])


func test_the_opening_line_asks_the_child_for_something() -> void:
	for context: Dictionary in contexts:
		var greeting: String = str((context["lines"] as Dictionary)["greeting"])
		assert_true(greeting.contains(", ") or greeting.contains(" : "), "%s : une raison puis une demande, « %s »" % [context["id"], greeting])


func test_a_round_picks_an_opening_line_for_each_of_its_deliveries() -> void:
	for template: String in DELIVERY_TEMPLATES:
		for inhabitant: String in _house_inhabitants():
			var picked: Array[Dictionary] = ContextPicker.pick(PackedStringArray([template]), contexts, [], 1, PackedStringArray([inhabitant]))
			assert_eq(picked.size(), 1)
			assert_false(picked[0].is_empty(), "%s / %s : un contexte est tiré" % [inhabitant, template])
