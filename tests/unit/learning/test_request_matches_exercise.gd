extends GutTest
## #376 : la demande d'un habitant ne nomme que ce que l'exercice montre (colis, étiquette, lettre, mot, tampon, ou le lieu que la consigne désigne).

const OBJECTS_THE_EXERCISES_NEVER_SHOW: PackedStringArray = [
	"sac", "sacs", "farine", "gâteau", "gâteaux", "grain", "livres", "bidon", "bidons", "lait",
	"pinceau", "pinceaux", "pot", "pots", "peinture", "tableau", "tableaux", "vache", "vaches", "poule", "poules",
	"meule", "thé", "roue", "abreuvoir", "couleurs", "pâte", "page", "pages", "fleurs", "commande", "sœur",
]
const OBJECTS_A_TEMPLATE_NEVER_SHOWS: Dictionary = {
	"letter_stamps": ["colis", "carton", "cartons"],
}
const WORD_SEPARATORS: PackedStringArray = [" ", "'", "’", ",", ".", "!", "?", ":", ";", "…", "-"]

var contexts: Array[Dictionary] = []


func before_each() -> void:
	contexts = ContextPicker.load_contexts()


func _words_of(line: String) -> PackedStringArray:
	var spaced: String = line.to_lower()
	for separator: String in WORD_SEPARATORS:
		spaced = spaced.replace(separator, " ")
	return spaced.split(" ", false)


func _shown_by_the_scene(context: Dictionary) -> PackedStringArray:
	if (context["templates"] as Array).has("find_address"):
		return _words_of(str((context["lines"] as Dictionary)["intro"]))
	return PackedStringArray()


func _never_shown_for(context: Dictionary) -> PackedStringArray:
	var forbidden: PackedStringArray = OBJECTS_THE_EXERCISES_NEVER_SHOW.duplicate()
	for template: String in context["templates"]:
		forbidden.append_array(PackedStringArray(OBJECTS_A_TEMPLATE_NEVER_SHOWS.get(template, [])))
	return forbidden


func _named_but_not_shown(context: Dictionary, line: String) -> PackedStringArray:
	var shown: PackedStringArray = _shown_by_the_scene(context)
	var forbidden: PackedStringArray = _never_shown_for(context)
	var out := PackedStringArray()
	for word: String in _words_of(line):
		if forbidden.has(word) and not shown.has(word):
			out.append(word)
	return out


func test_no_request_line_names_an_object_its_exercise_does_not_show() -> void:
	assert_gt(contexts.size(), 50, "tous les contextes sont lus")
	for context: Dictionary in contexts:
		var lines: Dictionary = context["lines"]
		for key: String in ["greeting", "intro"]:
			if not lines.has(key):
				continue
			var named: PackedStringArray = _named_but_not_shown(context, str(lines[key]))
			assert_eq(named, PackedStringArray(), "%s (%s) : « %s » nomme %s, que l'exercice ne montre pas" % [context["id"], key, lines[key], named])


func test_the_check_catches_flour_bags_in_a_parcel_count() -> void:
	var context: Dictionary = {"templates": ["parcel_count"], "lines": {"intro": "Compte les colis."}}
	assert_eq(_named_but_not_shown(context, "J'ai commandé de la farine, compte les sacs avec moi !"), PackedStringArray(["farine", "sacs"]))


func test_a_place_the_instruction_names_may_be_named_by_the_request() -> void:
	var context: Dictionary = {"templates": ["find_address"], "lines": {"intro": "Trouve le mot {word} sur ma meule."}}
	assert_eq(_named_but_not_shown(context, "Mon colis cherche ma meule, aide-le à lire l'adresse !"), PackedStringArray())


func test_the_check_catches_a_parcel_named_on_the_stamp_screen() -> void:
	var context: Dictionary = {"templates": ["letter_stamps"], "lines": {"intro": "Tamponne le mot."}}
	assert_eq(_named_but_not_shown(context, "Mon colis attend son tampon, écris le mot !"), PackedStringArray(["colis"]))
