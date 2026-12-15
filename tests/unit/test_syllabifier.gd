extends GutTest
## Découpage syllabique automatique (P1-02).

const SyllabifierScript := preload("res://scripts/learning/syllabifier.gd")
const FIXTURE_PATH := "res://tests/fixtures/syllables_ce2.json"
const MIN_FIXTURE_WORDS := 200
const MIN_ACCURACY := 0.95


func _fixture_words() -> Array:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(FIXTURE_PATH))
	assert_typeof(data, TYPE_DICTIONARY, "la fixture %s doit être un objet JSON" % FIXTURE_PATH)
	if typeof(data) != TYPE_DICTIONARY:
		return []
	return data.get("words", [])


func _split(text: String) -> PackedStringArray:
	return SyllabifierScript.split(text)


func test_fixture_has_200_ce2_words() -> void:
	var words := _fixture_words()
	assert_gte(words.size(), MIN_FIXTURE_WORDS, "la fixture doit garder au moins 200 mots de CE2")


func test_fixture_expected_syllables_rebuild_their_word() -> void:
	for entry: Dictionary in _fixture_words():
		var expected := PackedStringArray(entry["syllables"])
		assert_eq(
			"".join(expected),
			String(entry["word"]).replace(" ", ""),
			"fixture : le découpage attendu de « %s » doit redonner le mot" % entry["word"]
		)


func test_at_least_95_percent_correct_splits_on_ce2_fixture() -> void:
	var words := _fixture_words()
	var wrong: Array[String] = []
	for entry: Dictionary in words:
		var got := _split(entry["word"])
		var expected := PackedStringArray(entry["syllables"])
		if got != expected:
			wrong.append("%s : %s au lieu de %s" % [entry["word"], "-".join(got), "-".join(expected)])
	var accuracy := 1.0 - float(wrong.size()) / float(maxi(words.size(), 1))
	gut.p("Découpage : %d/%d bonnes coupes (%.1f %%)." % [words.size() - wrong.size(), words.size(), accuracy * 100.0])
	for line: String in wrong:
		gut.p("  écart : " + line)
	assert_gte(
		accuracy,
		MIN_ACCURACY,
		"moins de 95 %% de bonnes coupes ; corriger les règles de scripts/learning/syllabifier.gd : %s" % ", ".join(wrong)
	)


func test_joining_syllables_gives_back_every_fixture_word() -> void:
	for entry: Dictionary in _fixture_words():
		var word := String(entry["word"])
		assert_eq("".join(_split(word)), word.replace(" ", ""), "« %s »" % word)


func test_joining_syllables_gives_back_unusual_text() -> void:
	var samples: Array[String] = [
		"", "a", "l", "xyz", "123", "-", "'", "’", "--", "l'école", "jusqu'à", "c'est-à-dire",
		"a-t-il", "MAISON", "Éléphant", "ŒUF", "aïe", "ééé", "yyy", "qu'", "presqu’île",
		"  deux  espaces  ", "pomme de terre", "anticonstitutionnellement", "strict", "hmm!",
	]
	for text: String in samples:
		var syllables := _split(text)
		assert_eq("".join(syllables), text.replace(" ", ""), "« %s »" % text)
		assert_false(syllables.has(""), "pas de syllabe vide pour « %s »" % text)


func test_joining_syllables_gives_back_generated_text() -> void:
	var alphabet := "abcdefghijklmnopqrstuvwxyzàâäéèêëîïôöùûüÿçœæABCÉÈŒ'’- "
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261215
	for _sample: int in 2000:
		var text := ""
		for _letter: int in rng.randi_range(0, 14):
			text += alphabet[rng.randi_range(0, alphabet.length() - 1)]
		var syllables := _split(text)
		assert_eq("".join(syllables), text.replace(" ", ""), "« %s »" % text)
		assert_false(syllables.has(""), "pas de syllabe vide pour « %s »" % text)


func test_school_convention_of_docs_06() -> void:
	var cases := {
		"partir": ["par", "tir"],  # coupure entre deux consonnes
		"ballon": ["bal", "lon"],  # double consonne coupée
		"tableau": ["ta", "bleau"],  # consonne + l inséparables
		"chapeau": ["cha", "peau"],  # digrammes ch, eau
		"montagne": ["mon", "ta", "gne"],  # gn
		"maison": ["mai", "son"],  # ai
		"porte": ["por", "te"],  # e muet final : sa syllabe écrite
	}
	for word: String in cases:
		assert_eq(_split(word), PackedStringArray(cases[word]), "« %s »" % word)
