extends GutTest
## #142 : la liste des textes qu'une semaine fait dire, construite dans Godot, est celle de
## tools/voices/voice_cache.py sur la semaine de tests/fixtures/round_texts.json.


func test_round_texts_match_the_python_list_on_the_shared_fixture() -> void:
	var fixture: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/round_texts.json"))
	var expected: Array = fixture["texts"]
	var got: Array = Array(RoundTexts.round_texts(fixture["week"]))
	assert_gt(expected.size(), 500)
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
