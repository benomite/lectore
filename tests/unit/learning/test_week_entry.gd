extends GutTest
## #58 : la logique de la saisie de la semaine par le parent : mots collés, découpage, coupure
## corrigée entre deux lettres, liste hebdo valide, catalogue de règles, verrou.

const SCHEMA_PATH: String = "res://data/schemas/week.schema.json"


func test_ten_words_pasted_one_per_line() -> void:
	var text: String = "chapeau\ngâteau\ncheval\nbateau\noiseau\nle château\nbeaucoup\ntoujours\nil faut\nla maison\n"
	var words: Array[String] = WeekEntry.split_words(text)
	assert_eq(words.size(), 10)
	assert_eq(words[5], "le château")


func test_numbers_bullets_commas_and_blank_lines_are_forgiven() -> void:
	var text: String = "# semaine du 14\r\n1. chapeau\r\n- gâteau\r\n\r\n• cheval, bateau;oiseau\r\nrègle: pluriel_s_x\r\nchapeau\r\n"
	assert_eq(WeekEntry.split_words(text), ["chapeau", "gâteau", "cheval", "bateau", "oiseau"] as Array[String], "puces ôtées, doublon et règle ignorés")


func test_prepare_splits_each_word_into_syllables() -> void:
	var entries: Array[Dictionary] = WeekEntry.prepare("chapeau\nballe\nmaison")
	assert_eq(entries[0]["id"], "chapeau")
	assert_eq(entries[0]["syllables"], ["cha", "peau"])
	assert_eq(entries[1]["syllables"], ["bal", "le"])
	assert_eq(entries[2]["syllables"], ["mai", "son"])


func test_problem_only_for_an_empty_or_huge_list() -> void:
	assert_ne(WeekEntry.problem(WeekEntry.prepare("  \n# rien\n")), "", "aucun mot : le parent est prévenu")
	assert_eq(WeekEntry.problem(WeekEntry.prepare("chapeau\ngâteau")), "")
	var many: String = "\n".join(PackedStringArray(range(WeekEntry.MAX_WORDS + 1).map(func(i: int) -> String: return "mot%s" % "abcdefghijklmnopqrstuvwxyz"[i])))
	assert_ne(WeekEntry.problem(WeekEntry.prepare(many)), "")


func test_clicking_between_letters_adds_a_cut() -> void:
	# « chapeau » découpé d'un bloc : un clic après « cha » le coupe.
	assert_eq(WeekEntry.toggled(["chapeau"], 3), ["cha", "peau"])
	assert_eq(WeekEntry.toggled(["cha", "peau"], 2), ["ch", "a", "peau"])


func test_clicking_a_cut_removes_it() -> void:
	assert_eq(WeekEntry.toggled(["cha", "peau"], 3), ["chapeau"])
	assert_eq(WeekEntry.toggled(["ba", "lle"], 2), ["balle"])


func test_a_wrong_split_is_fixed_with_two_clicks() -> void:
	# « mai-son » coupé à tort « ma-ison » : on retire la coupure en trop, on pose la bonne.
	var wrong: Array = ["ma", "ison"]
	var fixed: Array = WeekEntry.toggled(WeekEntry.toggled(wrong, 2), 3)
	assert_eq(fixed, ["mai", "son"])


func test_toggling_never_changes_the_letters() -> void:
	for word: String in ["chapeau", "il faut", "aujourd'hui"]:
		var syllables: Array = Array(Syllabifier.split(word))
		var letters: String = WeekEntry.letters_of(syllables)
		for position: int in range(-1, letters.length() + 2):
			assert_eq(WeekEntry.letters_of(WeekEntry.toggled(syllables, position)), letters)


func test_outside_the_word_nothing_changes() -> void:
	assert_eq(WeekEntry.toggled(["cha", "peau"], 0), ["cha", "peau"])
	assert_eq(WeekEntry.toggled(["cha", "peau"], 7), ["cha", "peau"])


func test_built_week_matches_the_schema_shape() -> void:
	var entries: Array[Dictionary] = WeekEntry.prepare("chapeau\nil faut")
	var data: Dictionary = WeekEntry.build(entries, "pluriel_s_x", "2026-W52", "2026-12-21T09:00:00")
	var schema: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SCHEMA_PATH))
	for key: String in schema["required"]:
		assert_true(data.has(key), "champ obligatoire : %s" % key)
	for key: String in data:
		assert_true((schema["properties"] as Dictionary).has(key), "champ connu du schéma : %s" % key)
	assert_eq(data["rule_id"], "pluriel_s_x")
	assert_eq(data["words"][1]["id"], "il_faut")
	assert_eq(WeekEntry.build(entries, "", "2026-W52", "2026-12-21T09:00:00").has("rule_id"), false, "sans règle, pas de rule_id")


func test_rule_catalog_gives_title_and_one_sentence_explanation() -> void:
	var rules: Array[Dictionary] = RuleCatalog.list()
	assert_false(rules.is_empty())
	var plural: Dictionary = {}
	for rule: Dictionary in rules:
		assert_ne(str(rule["explanation"]), "", "chaque règle a son explication : %s" % rule["id"])
		if rule["id"] == "pluriel_s_x":
			plural = rule
	assert_eq(plural["title"], "Le pluriel des noms en -s et -x")
	assert_eq(plural["explanation"], "Quand il y en a plusieurs, on ajoute un s. Les mots en -eau prennent un x.")


func test_lock_asks_a_number_in_words_and_accepts_only_the_digits() -> void:
	var number: int = ParentLock.number_for(3)
	assert_string_contains(ParentLock.question(47), "quarante-sept")
	assert_true(ParentLock.accepts(47, "47"))
	assert_true(ParentLock.accepts(47, "  47 "))
	assert_false(ParentLock.accepts(47, "quarante-sept"))
	assert_false(ParentLock.accepts(47, ""))
	assert_false(ParentLock.accepts(47, "74"))
	assert_true(ParentLock.NUMBERS.has(number))
