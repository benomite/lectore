extends GutTest
## #146 : la conversation de la semaine (logique pure) : prompt, réponse structurée, validation,
## relance, historique, règle nouvelle signalée, semaine finale.

const WEEK: String = "2026-W52"
const NOW: String = "2026-12-21T09:00:00"


func _conversation() -> WeekConversation:
	return WeekConversation.create_default()


func _reply(message: String, draft: Dictionary) -> String:
	return "Voici.\n```json\n%s\n```\n" % JSON.stringify({"message": message, "draft": draft})


func _word(text: String, syllables: Array) -> Dictionary:
	return {"text": text, "syllables": syllables}


func _five_words() -> Array:
	return [
		_word("chapeau", ["cha", "peau"]), _word("gâteau", ["gâ", "teau"]), _word("cheval", ["che", "val"]),
		_word("château", ["châ", "teau"]), _word("bateau", ["ba", "teau"]),
	]


func _plural_rule() -> Dictionary:
	var items: Array = []
	for noun: String in ["chapeau", "gâteau", "bateau", "château", "cadeau", "oiseau", "tuyau", "noyau", "journal", "cheval"]:
		var plural: String = noun.replace("eau", "eaux").replace("tuyau", "tuyaux").replace("noyau", "noyaux").replace("journal", "journaux").replace("cheval", "chevaux")
		items.append({"singular": "un " + noun, "plural": "des " + plural})
	return {
		"version": 1, "id": "pluriel_au_eau_aux", "title": "Le pluriel en -au, -eau, -aux", "domain": "accords_gn",
		"templates": ["parcel_count"], "explanation": "Les mots en -au et -eau prennent un x au pluriel.", "items": items,
	}


func _ten_words() -> Array:
	var out: Array = _five_words()
	out.append_array([
		_word("oiseau", ["oi", "seau"]), _word("cadeau", ["ca", "deau"]), _word("tuyau", ["tu", "yau"]),
		_word("noyau", ["no", "yau"]), _word("fléau", ["flé", "au"]),
	])
	return out


# --- Le prompt --------------------------------------------------------------------------------


func test_prompt_lists_only_templates_of_the_registry() -> void:
	var registry := ExerciseRegistry.new()
	assert_true(registry.register("find_address", "res://x.tscn", PackedStringArray(["hear"])))
	var talk := WeekConversation.new(registry, [] as Array[Dictionary], {}, {})
	var prompt: String = talk.system_prompt()
	assert_string_contains(prompt, "- find_address : hear")
	for id: String in ExerciseRegistry.TEMPLATES:
		if id != "find_address":
			assert_false(prompt.contains("- %s :" % id), "gabarit absent du registre : %s" % id)


func test_prompt_carries_live_templates_rules_schemas_and_week_format() -> void:
	var prompt: String = _conversation().system_prompt()
	for id: String in ExerciseRegistry.create_default().ids():
		assert_string_contains(prompt, "- %s :" % id)
	assert_string_contains(prompt, "pluriel_s_x")
	assert_string_contains(prompt, "Le pluriel des noms en -s et -x")
	assert_string_contains(prompt, "accords_gn")
	assert_string_contains(prompt, "\"singular\"")
	assert_string_contains(prompt, "Liste hebdo")
	assert_string_contains(prompt, "n'inventes jamais")


# --- Brouillon valide -------------------------------------------------------------------------


func test_five_words_give_a_draft_with_valid_syllables() -> void:
	var talk: WeekConversation = _conversation()
	talk.parent_says("cette semaine : chapeau, gâteau, cheval, château, bateau")
	var result: Dictionary = talk.receive(_reply("Voilà cinq mots.", {"words": _five_words()}))
	assert_eq(result["status"], "draft")
	assert_eq(result["message"], "Voilà cinq mots.")
	var words: Array = talk.draft()["words"]
	assert_eq(words.size(), 5)
	for word: Dictionary in words:
		assert_eq(WeekEntry.letters_of(word["syllables"]), String(word["text"]).replace(" ", ""))
		assert_eq(word["id"], WeekImport.make_id(word["text"]))
	assert_eq(words[1]["id"], "gateau", "l'id vient de WeekImport.make_id")
	assert_false(talk.draft()["flags"]["new_rule"], "rien ne sort du catalogue")


func test_ok_gives_a_week_that_passes_the_week_schema() -> void:
	var talk: WeekConversation = _conversation()
	talk.parent_says("cette semaine : chapeau, gâteau, cheval, château, bateau")
	talk.receive(_reply("Voilà.", {"words": _five_words(), "rule_id": "pluriel_s_x"}))
	talk.parent_says("ok")
	var done: Dictionary = talk.accept(WEEK, NOW)
	assert_true(done["ok"], str(done["errors"]))
	var schema: Dictionary = WeekConversation.load_week_schema()
	assert_eq(WeekConversation.schema_errors(done["week"], schema), [] as Array[String])
	assert_eq(done["week"]["rule_id"], "pluriel_s_x")
	assert_eq(done["week"]["words"].size(), 5)
	assert_eq(done["rule"], {}, "règle du catalogue : rien à enregistrer")


func test_accept_without_a_draft_is_refused() -> void:
	assert_false(_conversation().accept(WEEK, NOW)["ok"])


func test_schema_check_catches_a_bad_week() -> void:
	var schema: Dictionary = WeekConversation.load_week_schema()
	var bad: Dictionary = {"version": 1, "week": "2026-52", "words": [{"id": "Chapeau", "text": "chapeau", "syllables": [], "extra": 1}]}
	assert_gt(WeekConversation.schema_errors(bad, schema).size(), 3)


# --- Règle nouvelle ---------------------------------------------------------------------------


func test_plurals_in_au_eau_aux_give_ten_words_and_a_flagged_new_rule() -> void:
	var talk: WeekConversation = _conversation()
	talk.parent_says("les pluriels en -au, -eau, -aux")
	var result: Dictionary = talk.receive(_reply("Dix mots, et une règle.", {"words": _ten_words(), "new_rule": _plural_rule()}))
	assert_eq(result["status"], "draft", str(result["errors"]))
	var draft: Dictionary = talk.draft()
	assert_eq(draft["words"].size(), 10)
	assert_eq(draft["rule_id"], "pluriel_au_eau_aux")
	assert_true(draft["flags"]["new_rule"])
	assert_eq(draft["flags"]["rule_drafted_by"], "llm")
	assert_eq(draft["flags"]["new_items"].size(), 10)
	talk.parent_says("ok")
	var done: Dictionary = talk.accept(WEEK, NOW)
	assert_true(done["ok"], str(done["errors"]))
	assert_eq(done["rule"]["id"], "pluriel_au_eau_aux", "la règle à enregistrer, au format du catalogue")
	assert_eq(done["rule_drafted_by"], "llm")
	assert_eq(done["week"]["rule_id"], "pluriel_au_eau_aux")
	var rule_schema: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/schemas/rule.schema.json"))
	assert_eq(WeekConversation.schema_errors(done["rule"], rule_schema), [] as Array[String])


func test_new_rule_with_an_unknown_template_is_rejected() -> void:
	var rule: Dictionary = _plural_rule()
	rule["templates"] = ["parcel_count", "dragon_race"]
	var talk: WeekConversation = _conversation()
	var result: Dictionary = talk.receive(_reply("Voilà.", {"words": _five_words(), "new_rule": rule}))
	assert_eq(result["status"], "invalid")
	assert_string_contains(str(result["errors"]), "dragon_race")
	assert_string_contains(result["reask"], "dragon_race")
	assert_true(talk.draft().is_empty())


func test_new_rule_with_items_off_the_domain_schema_is_rejected() -> void:
	var rule: Dictionary = _plural_rule()
	rule["items"] = [{"singular": "chapeau", "plural": "des chapeaux"}]
	var result: Dictionary = _conversation().receive(_reply("Voilà.", {"words": _five_words(), "new_rule": rule}))
	assert_eq(result["status"], "invalid")


func test_unknown_catalogue_rule_id_is_rejected() -> void:
	var result: Dictionary = _conversation().receive(_reply("Voilà.", {"words": _five_words(), "rule_id": "regle_inventee"}))
	assert_eq(result["status"], "invalid")
	assert_string_contains(str(result["errors"]), "regle_inventee")


# --- Réponses invalides -----------------------------------------------------------------------


func test_bad_syllables_are_rejected_and_lead_to_a_reask() -> void:
	var talk: WeekConversation = _conversation()
	talk.parent_says("chapeau")
	var result: Dictionary = talk.receive(_reply("Voilà.", {"words": [_word("chapeau", ["cha", "peu"])]}))
	assert_eq(result["status"], "invalid")
	assert_string_contains(result["reask"], "chapeau")
	assert_string_contains(result["reask"], "chapeu")
	assert_true(talk.draft().is_empty(), "un brouillon refusé n'est pas gardé")
	var last: Dictionary = talk.history()[talk.history().size() - 1]
	assert_eq(last["role"], "user", "la relance part au LLM avec l'historique")
	assert_eq(last["content"], result["reask"])


func test_id_that_is_not_make_id_is_rejected() -> void:
	var word: Dictionary = _word("gâteau", ["gâ", "teau"])
	word["id"] = "gâteau"
	var result: Dictionary = _conversation().receive(_reply("Voilà.", {"words": [word]}))
	assert_eq(result["status"], "invalid")
	assert_string_contains(str(result["errors"]), "gateau")


func test_duplicate_words_and_garbage_are_rejected() -> void:
	var talk: WeekConversation = _conversation()
	var twice: Dictionary = talk.receive(_reply("Voilà.", {"words": [_word("chapeau", ["cha", "peau"]), _word("chapeau", ["cha", "peau"])]}))
	assert_eq(twice["status"], "invalid")
	assert_eq(talk.receive("pas du tout du JSON")["status"], "invalid")


func test_after_too_many_failures_it_falls_back_to_the_parent() -> void:
	var talk: WeekConversation = _conversation()
	var status: String = ""
	for attempt: int in WeekConversation.MAX_REASKS + 1:
		status = talk.receive("n'importe quoi")["status"]
	assert_eq(status, "fallback")
	var again: Dictionary = talk.receive(_reply("Voilà.", {"words": _five_words()}))
	assert_eq(again["status"], "draft", "le compteur repart après le repli")


func test_a_question_without_draft_is_just_a_message() -> void:
	var result: Dictionary = _conversation().receive("```json\n{\"message\": \"Quelle règle veux-tu ?\"}\n```")
	assert_eq(result["status"], "message")
	assert_eq(result["message"], "Quelle règle veux-tu ?")


# --- L'historique et les corrections ------------------------------------------------------------


func test_a_correction_in_words_is_resent_with_the_whole_history() -> void:
	var talk: WeekConversation = _conversation()
	talk.parent_says("cette semaine : chapeau, cheval")
	var first_words: Array = [_word("chapeau", ["cha", "peau"]), _word("chevals", ["che", "vals"])]
	talk.receive(_reply("Voilà.", {"words": first_words}))
	talk.parent_says("pas chevals, mets chevaux")
	var request: Dictionary = talk.request()
	var messages: Array = request["messages"]
	assert_eq(messages.size(), 3)
	assert_eq(messages[0]["content"], "cette semaine : chapeau, cheval")
	assert_eq(messages[1]["role"], "assistant")
	assert_string_contains(messages[1]["content"], "chevals")
	assert_eq(messages[2]["content"], "pas chevals, mets chevaux")
	assert_string_contains(request["system"], "corrige")
	var fixed_words: Array = [_word("chapeau", ["cha", "peau"]), _word("chevaux", ["che", "vaux"])]
	talk.receive(_reply("Corrigé.", {"words": fixed_words}))
	assert_eq(talk.draft()["words"][1]["id"], "chevaux")
	assert_eq(talk.request()["messages"].size(), 4)
