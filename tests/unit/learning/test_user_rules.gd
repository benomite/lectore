extends GutTest
## #143 : les règles du parent (user://rules) lues avec celles du jeu, validées, enregistrées
## sans jamais écraser une règle du jeu.

const CATALOGUE_DIR: String = "res://data/rules"
var _user_dir: String = ""


func before_each() -> void:
	_user_dir = "user://test_rules_%d" % Time.get_ticks_usec()


func after_each() -> void:
	if not DirAccess.dir_exists_absolute(_user_dir):
		return
	for file: String in DirAccess.get_files_at(_user_dir):
		DirAccess.remove_absolute(_user_dir.path_join(file))
	DirAccess.remove_absolute(_user_dir)


func _rule(id: String = "pluriel_eau_aux") -> Dictionary:
	return {
		"version": 1,
		"id": id,
		"title": "Le pluriel en -eau / -aux",
		"domain": "accords_gn",
		"templates": ["parcel_count"],
		"explanation": "Les mots en -eau prennent un x au pluriel.",
		"items": [{"singular": "un tuyau", "plural": "des tuyaux"}, {"singular": "un seau", "plural": "des seaux"}],
	}


func _errors(rule: Dictionary) -> String:
	return "\n".join(RuleValidator.validate(rule))


func test_a_valid_rule_has_no_error() -> void:
	assert_eq(RuleValidator.validate(_rule()).size(), 0)
	var catalogue: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CATALOGUE_DIR + "/pluriel_s_x.json"))
	assert_eq(RuleValidator.validate(catalogue).size(), 0, "une règle du jeu passe aussi")


func test_unknown_template_is_explained_in_french() -> void:
	var rule: Dictionary = _rule()
	rule["templates"] = ["dance_party"]
	assert_string_contains(_errors(rule), "L'exercice « dance_party » n'existe pas")


func test_missing_fields_and_items_are_listed() -> void:
	var rule: Dictionary = _rule()
	rule.erase("explanation")
	rule["items"] = []
	var text: String = _errors(rule)
	assert_string_contains(text, "Il manque le champ « explanation »")
	assert_string_contains(text, "aucun exemple")
	assert_string_contains(_errors({"id": "x"}), "Il manque le champ « title »")


func test_bad_domain_items_are_refused() -> void:
	var rule: Dictionary = _rule()
	rule["items"] = [{"singular": "chat", "plural": "des chats"}, {"singular": "un seau"}]
	var text: String = _errors(rule)
	assert_string_contains(text, "L'exemple 1 : « singular » doit être")
	assert_string_contains(text, "L'exemple 2 n'a pas de « plural »")
	rule["domain"] = "astronomie"
	assert_string_contains(_errors(rule), "Le domaine « astronomie » est inconnu")


func test_syllables_are_required_where_the_domain_needs_them() -> void:
	var rule: Dictionary = _rule()
	rule["domain"] = "orthographe"
	rule["items"] = [{"word": "chapeau"}, {"word": "bateau", "syllables": ["ba", "tau"]}, {"word": "seau", "syllables": ["seau"]}]
	var text: String = _errors(rule)
	assert_string_contains(text, "il manque le découpage en syllabes de « chapeau »")
	assert_string_contains(text, "ne refont pas le mot « bateau »")
	assert_eq(text.count("L'exemple"), 2, "« seau » est valide")


func test_user_rule_is_listed_flagged_and_loadable_by_id() -> void:
	var saved: Dictionary = RuleCatalog.save(_rule(), null, CATALOGUE_DIR, _user_dir)
	assert_true(saved["ok"])
	var found: Dictionary = {}
	for entry: Dictionary in RuleCatalog.list(CATALOGUE_DIR, _user_dir):
		if entry["id"] == "pluriel_eau_aux":
			found = entry
	assert_eq(found["origin"], "llm", "signalée au parent comme rédigée par le LLM")
	assert_eq(RuleCatalog.list(CATALOGUE_DIR, _user_dir).filter(func(e: Dictionary) -> bool: return e["id"] == "pluriel_s_x")[0]["origin"], "catalogue")
	assert_eq(RuleCatalog.load_rule("pluriel_eau_aux", CATALOGUE_DIR, _user_dir)["items"].size(), 2)
	assert_eq(RuleCatalog.load_rule("n_importe_quoi", CATALOGUE_DIR, _user_dir), {})


func test_user_rule_is_played_by_parcel_count_in_a_round() -> void:
	RuleCatalog.save(_rule(), null, CATALOGUE_DIR, _user_dir)
	var rule: Dictionary = RuleCatalog.load_rule("pluriel_eau_aux", CATALOGUE_DIR, _user_dir)
	var items: Array[Dictionary] = PluralChoice.items_from_rule(rule)
	assert_eq(items.size(), 2)
	assert_eq(items[0]["id"], "tuyau")
	var reg: ExerciseRegistry = ExerciseRegistry.create_default()
	assert_true(reg.has(rule["templates"][0]), "le gabarit de la règle est joué par le registre")
	var q: Dictionary = PluralChoice.build(items[0], 3, 0, 1)
	assert_eq(q["answer"], "tuyaux")


func test_invalid_rule_is_never_written() -> void:
	var rule: Dictionary = _rule()
	rule["templates"] = ["dance_party"]
	var saved: Dictionary = RuleCatalog.save(rule, null, CATALOGUE_DIR, _user_dir)
	assert_false(saved["ok"])
	assert_string_contains("\n".join(saved["errors"]), "n'existe pas")
	assert_false(FileAccess.file_exists(_user_dir.path_join("pluriel_eau_aux.json")))
	assert_false(DirAccess.dir_exists_absolute(_user_dir), "rien n'est créé, pas même le dossier")


func test_user_rule_cannot_replace_a_catalogue_rule() -> void:
	var rule: Dictionary = _rule("pluriel_s_x")
	var saved: Dictionary = RuleCatalog.save(rule, null, CATALOGUE_DIR, _user_dir)
	assert_false(saved["ok"])
	assert_string_contains("\n".join(saved["errors"]), "déjà pris par une règle du jeu")
	assert_false(FileAccess.file_exists(_user_dir.path_join("pluriel_s_x.json")))
	# Même un fichier posé à la main dans user://rules ne prend pas la place.
	DirAccess.make_dir_recursive_absolute(_user_dir)
	var file: FileAccess = FileAccess.open(_user_dir.path_join("pluriel_s_x.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(rule))
	file.close()
	var loaded: Dictionary = RuleCatalog.load_rule("pluriel_s_x", CATALOGUE_DIR, _user_dir)
	assert_eq(loaded["title"], "Le pluriel des noms en -s et -x")
	assert_eq(loaded["origin"], "catalogue")
	assert_eq(RuleCatalog.list(CATALOGUE_DIR, _user_dir).filter(func(e: Dictionary) -> bool: return e["id"] == "pluriel_s_x").size(), 1)


func test_a_user_file_cannot_pose_as_the_catalogue() -> void:
	var rule: Dictionary = _rule()
	rule["origin"] = "catalogue"
	DirAccess.make_dir_recursive_absolute(_user_dir)
	var file: FileAccess = FileAccess.open(_user_dir.path_join("pluriel_eau_aux.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(rule))
	file.close()
	assert_eq(RuleCatalog.load_rule("pluriel_eau_aux", CATALOGUE_DIR, _user_dir)["origin"], "llm")


func test_saving_again_updates_the_same_user_rule() -> void:
	RuleCatalog.save(_rule(), null, CATALOGUE_DIR, _user_dir)
	var rule: Dictionary = _rule()
	rule["title"] = "Autre titre"
	assert_true(RuleCatalog.save(rule, null, CATALOGUE_DIR, _user_dir)["ok"])
	assert_eq(DirAccess.get_files_at(_user_dir).size(), 1)
	assert_eq(RuleCatalog.load_rule("pluriel_eau_aux", CATALOGUE_DIR, _user_dir)["title"], "Autre titre")
