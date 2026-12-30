extends GutTest
## #142 : la liste des textes qu'une semaine fait dire, construite dans Godot, est celle de
## tools/voices/voice_cache.py sur la semaine de tests/fixtures/round_texts.json.


func test_round_texts_match_the_python_list_on_the_shared_fixture() -> void:
	var fixture: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/round_texts.json"))
	_assert_same_clips(fixture["texts"], Array(RoundTexts.reader_texts(fixture["week"])))
	var by_villager: Dictionary = RoundTexts.villager_texts(fixture["week"])
	assert_eq(by_villager.keys(), fixture["villagers"].keys())
	for who: String in by_villager:
		_assert_same_clips(fixture["villagers"][who], Array(by_villager[who]))


func test_every_villager_who_speaks_has_a_voice_of_his_own() -> void:
	var voices: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/voice.json"))["villager_voices"]
	var heard: Dictionary = {}
	for who: String in RoundTexts.villager_texts({"words": []}):
		assert_true(voices.has(who), who)
		assert_false(heard.has(voices[who]), "%s n'emprunte la voix de personne" % who)
		heard[voices[who]] = true


func _assert_same_clips(expected: Array, got: Array) -> void:
	# Les deux listes ont les mêmes clips, dans le même ordre (Python est la référence).
	assert_eq(got.size(), expected.size())
	for i: int in mini(got.size(), expected.size()):
		if got[i] != expected[i]:
			fail_test("clip %d : Godot dit %s, Python dit %s" % [i, got[i], expected[i]])
			return
	assert_eq(got, expected)


func test_week_texts_give_each_word_alone_and_with_its_determiner() -> void:
	var week: Dictionary = {"words": [{"text": "chapeau", "display": "le chapeau"}, {"text": "cheval"}, {"text": "Chapeau"}]}
	assert_eq(Array(RoundTexts.week_texts(week)), ["chapeau", "le chapeau", "cheval"])
