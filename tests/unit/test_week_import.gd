extends GutTest
## P1-01 : import texte -> JSON de liste hebdo, ids stables, chargement par WordBank.

const SAMPLE: String = "# semaine du 14 décembre\nrègle: pluriel_s_x\nchapeau\ngâteau\n\ncheval\nle château\nil faut\nla maison\n"


func _parse(text: String = SAMPLE) -> Dictionary:
	return WeekImport.parse(text, "2026-W51", "2026-12-14T18:02:00+01:00")


func test_import_gives_valid_week_structure() -> void:
	var data: Dictionary = _parse()
	assert_eq(data["version"], 1)
	assert_eq(data["week"], "2026-W51")
	assert_eq(data["rule_id"], "pluriel_s_x")
	assert_eq(data["words"].size(), 6, "commentaires et lignes vides ignorés")
	var re := RegEx.create_from_string("^[a-z0-9_]+$")
	for w in data["words"]:
		assert_not_null(re.search(w["id"]), "id valide : %s" % w["id"])
		assert_eq("".join(PackedStringArray(w["syllables"])), w["text"].replace(" ", ""))


func test_ids_strip_accents_and_spaces() -> void:
	var data: Dictionary = _parse()
	var ids: Array = []
	for w in data["words"]:
		ids.append(w["id"])
	assert_eq(ids, ["chapeau", "gateau", "cheval", "le_chateau", "il_faut", "la_maison"])
	assert_eq(data["words"][1]["text"], "gâteau", "le texte garde ses accents")


func test_ids_stable_on_reimport_and_reorder() -> void:
	var first: Dictionary = _parse()
	var second: Dictionary = _parse("règle: pluriel_s_x\nla maison\n\n# autre\nil faut\nchapeau\n")
	var by_text: Dictionary = {}
	for w in first["words"]:
		by_text[w["text"]] = w["id"]
	for w in second["words"]:
		assert_eq(w["id"], by_text[w["text"]], "même id pour %s" % w["text"])
	assert_eq(_parse(), first, "deux imports identiques donnent le même résultat")


func test_duplicate_lines_are_dropped() -> void:
	assert_eq(_parse("chapeau\nChapeau\n")["words"].size(), 1)


func test_iso_week() -> void:
	assert_eq(WeekImport.iso_week(2026, 12, 14), "2026-W51")
	assert_eq(WeekImport.iso_week(2027, 1, 1), "2026-W53")


func test_word_bank_loads_words_from_file() -> void:
	var path: String = "user://test_week.json"
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(_parse()))
	f.close()
	assert_true(WordBank.load_file(path))
	assert_eq(WordBank.week, "2026-W51")
	assert_eq(WordBank.get_words().size(), 6)
	assert_eq(WordBank.get_word("il_faut")["text"], "il faut")
	DirAccess.remove_absolute(path)


func test_second_import_does_not_overwrite_modified_file() -> void:
	var dir: String = "user://test_import_once"
	DirAccess.make_dir_recursive_absolute(dir)
	var txt: String = dir + "/import.txt"
	var f := FileAccess.open(txt, FileAccess.WRITE)
	f.store_string(SAMPLE)
	f.close()
	var out: String = WordBank.import_text_file(txt, "2026-W51")
	assert_eq(out, dir + "/2026-W51.json")
	assert_false(FileAccess.file_exists(txt), "import.txt est consommé")
	# Le parent corrige le JSON, puis redépose un import.txt la même semaine.
	var g := FileAccess.open(out, FileAccess.WRITE)
	g.store_string('{"week":"2026-W51","words":[{"id":"corrige","text":"corrigé","syllables":["corrigé"]}]}')
	g.close()
	var again := FileAccess.open(txt, FileAccess.WRITE)
	again.store_string(SAMPLE)
	again.close()
	assert_eq(WordBank.import_text_file(txt, "2026-W51"), "")
	assert_true(WordBank.load_file(out))
	assert_eq(WordBank.get_words().size(), 1)
	assert_eq(WordBank.get_word("corrige")["text"], "corrigé")
	for fname in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir + "/" + fname)
	DirAccess.remove_absolute(dir)


func test_word_bank_loads_example_list() -> void:
	assert_true(WordBank.load_file(WordBank.FALLBACK_PATH))
	assert_eq(WordBank.get_word("chapeau")["syllables"], ["cha", "peau"])
