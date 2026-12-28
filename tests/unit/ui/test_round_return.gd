extends GutTest
## P1-14 : le retour au bureau est une récompense. Le tampon se pose avec un petit carillon, la
## récompense est montrée en grand sur une étiquette nette et lue à voix haute.

const SCENE: PackedScene = preload("res://scenes/ui/round_return.tscn")

var screen: RoundReturn
var spoken: Array[String] = []


func before_each() -> void:
	spoken.clear()
	screen = SCENE.instantiate() as RoundReturn
	screen.speaker = func(text: String) -> void: spoken.append(text)
	add_child_autofree(screen)
	await wait_process_frames(1)


func _lines() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/round.json"))["lines"]


func _make_summary(reward: Dictionary, stamps: int = 1) -> Dictionary:
	return {"stamps": stamps, "reward": reward, "errors": 0}


func test_the_reward_is_shown_big_with_its_name_and_read_aloud() -> void:
	var reward: Dictionary = {"id": "timbre_moulin", "kind": "stamp", "text": "un timbre du moulin"}
	screen.open(_make_summary(reward), _lines())
	assert_eq(screen.reward_name_text(), "Un timbre du moulin", "son nom sur une étiquette")
	var name_label: WordLabel = screen.get_node("%RewardName") as WordLabel
	assert_eq(name_label.get_node("Text").get_theme_font_size(&"font_size"), RoundReturn.REWARD_NAME_FONT_SIZE, "en grand")
	assert_gt(RoundReturn.REWARD_NAME_FONT_SIZE, 48, "plus grand que les autres étiquettes")
	assert_true(name_label.is_in_group(WordLabel.TARGET_GROUP), "le bouton de lecture la lit")
	assert_eq(spoken.size(), 1)
	assert_string_contains(spoken[0], "un timbre du moulin")
	var icon: TextureRect = screen.get_node("%Icon") as TextureRect
	var quarter_of_screen: float = ProjectSettings.get_setting("display/window/size/viewport_height") / 4.0
	assert_gte(icon.custom_minimum_size.y, quarter_of_screen, "environ le quart de la hauteur de l'écran")
	assert_gte(icon.custom_minimum_size.x, quarter_of_screen)


func _painting_path(texture: Texture2D) -> String:
	return (texture as AtlasTexture).atlas.resource_path


func test_the_painting_is_cropped_to_the_object_so_it_fills_its_box() -> void:
	screen.open(_make_summary({"id": "timbre_moulin", "kind": "stamp", "text": "un timbre"}), _lines())
	var cropped: AtlasTexture = (screen.get_node("%Icon") as TextureRect).texture as AtlasTexture
	var full: Vector2 = cropped.atlas.get_size()
	assert_lt(cropped.region.size.x, full.x * 0.7, "la marge blanche est retirée en largeur")
	assert_lt(cropped.region.size.y, full.y * 0.7, "la marge blanche est retirée en hauteur")
	assert_true(Rect2(Vector2.ZERO, full).encloses(cropped.region), "dans l'image")


func test_each_reward_shows_its_own_painting() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/rewards.json"))
	var seen: Dictionary = {}
	for list: String in ["rewards", "notable"]:
		for entry: Dictionary in data[list]:
			assert_true(ResourceLoader.exists(RewardPicture.PATH % entry["id"]), "une peinture pour " + entry["id"])
	for entry: Dictionary in data["rewards"]:
		screen.open(_make_summary(entry), _lines())
		var texture: Texture2D = (screen.get_node("%Icon") as TextureRect).texture
		assert_not_null(texture, "l'image de " + entry["id"])
		seen[_painting_path(texture)] = true
	assert_eq(seen.size(), data["rewards"].size(), "une image par récompense")


func test_the_stamp_lands_with_a_happy_sound() -> void:
	screen.open(_make_summary({"id": "timbre_moulin", "kind": "stamp", "text": "un timbre"}), _lines())
	assert_eq(screen.chimes_played, 0, "pas de son avant que le tampon se pose")
	watch_signals(screen)
	await wait_seconds(1.0)
	assert_signal_emit_count(screen, "stamp_landed", 1)
	assert_eq(screen.chimes_played, 1, "le carillon joue une fois")
	var stream: AudioStreamWAV = Chime.make()
	assert_gt(stream.data.size(), 1000, "un vrai son")
	assert_gt(stream.get_length(), 0.3)


func test_the_chime_is_a_soft_rising_sound() -> void:
	var stream: AudioStreamWAV = Chime.make()
	var peak: int = 0
	for i: int in range(0, stream.data.size() - 1, 2):
		peak = maxi(peak, absi(stream.data.decode_s16(i)))
	assert_gt(peak, 3000, "audible")
	assert_lt(peak, 32000, "jamais saturé ni agressif")
	assert_eq(Chime.NOTES_HZ, [523.25, 659.25, 783.99] as Array[float], "do, mi, sol : une montée joyeuse")


func test_no_reward_shows_no_reward_box() -> void:
	screen.open(_make_summary({}), _lines())
	assert_eq(screen.reward_name_text(), "")
	assert_false((screen.get_node("%Reward") as Control).visible)


# --- #194 : le village grandit, l'écran de retour le dit ---


func _growth_steps(ids: Array) -> Array:
	var out: Array = []
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/village_growth.json"))
	for step: Dictionary in data["steps"]:
		if ids.has(step["id"]):
			out.append(step)
	return out


func test_a_round_that_unlocks_nothing_shows_the_screen_as_before() -> void:
	var reward: Dictionary = {"id": "timbre_moulin", "kind": "stamp", "text": "un timbre du moulin"}
	screen.open(_make_summary(reward), _lines())
	var plain: String = spoken[0]
	spoken.clear()
	var with_empty: Dictionary = _make_summary(reward)
	with_empty["growth"] = []
	screen.open(with_empty, _lines())
	assert_eq(screen.growth_texts(), PackedStringArray())
	assert_false((screen.get_node("%Growth") as Control).visible)
	assert_eq(spoken[0], plain, "la lecture est inchangée")


func test_each_unlocked_step_gets_its_announcement_line_and_only_those() -> void:
	var steps: Array = _growth_steps(["lanterne_farine", "arrivee_leon"])
	var summary: Dictionary = _make_summary({"id": "timbre_moulin", "kind": "stamp", "text": "un timbre"})
	summary["growth"] = steps
	screen.open(summary, _lines())
	assert_eq(screen.growth_texts(), PackedStringArray([steps[0]["text"], steps[1]["text"]]))
	var box: Control = screen.get_node("%Growth") as Control
	assert_true(box.visible)
	assert_eq(box.get_child_count(), 2)
	for label: Node in box.get_children():
		assert_true(label is WordLabel)
		assert_true(label.is_in_group(WordLabel.TARGET_GROUP), "le bouton de lecture la lit")
	assert_string_contains(spoken[0], steps[0]["text"])
	assert_string_contains(spoken[0], steps[1]["text"])
	assert_false("Le jardin" in spoken[0], "pas d'étape non débloquée")


func test_the_lines_are_replaced_when_the_screen_opens_again() -> void:
	var summary: Dictionary = _make_summary({})
	summary["growth"] = _growth_steps(["lanterne_farine"])
	screen.open(summary, _lines())
	screen.open(_make_summary({}), _lines())
	assert_eq(screen.growth_texts(), PackedStringArray())


func test_a_notable_reward_shows_its_painting_beside_its_line() -> void:
	var notable: Dictionary = {"id": "casquette_doree", "text": "une casquette dorée de facteur"}
	screen.open({"stamps": 1, "reward": {}, "notable": notable}, _lines())
	var icon: TextureRect = screen.get_node("%NotableIcon") as TextureRect
	assert_true(icon.visible)
	assert_eq(_painting_path(icon.texture), RewardPicture.PATH % "casquette_doree")
	assert_string_contains(screen.notable_line_text(), "une casquette dorée de facteur")
	assert_gte(icon.custom_minimum_size.y, (screen.get_node("%Icon") as TextureRect).custom_minimum_size.y, "au moins aussi grande que la récompense")


func test_a_missing_painting_shows_the_name_alone_and_warns() -> void:
	var reward: Dictionary = {"id": "sans_peinture", "kind": "stamp", "text": "un timbre sans peinture"}
	screen.open(_make_summary(reward), _lines())
	var icon: TextureRect = screen.get_node("%Icon") as TextureRect
	assert_null(icon.texture)
	assert_false(icon.visible)
	assert_eq(screen.reward_name_text(), "Un timbre sans peinture")
	assert_engine_error("pas de peinture pour « sans_peinture »")


# --- #307 : la lettre de l'histoire de la semaine ---


func _letter_summary() -> Dictionary:
	var summary: Dictionary = _make_summary({"id": "timbre_moulin", "kind": "stamp", "text": "un timbre"})
	summary["story"] = {"author": "Madame Farine", "text": "Cher facteur, une fête arrive au village !", "chapter": 1, "chapters": 3,
		"helped": [{"text": "fête", "syllables": ["fê", "te"]}]}
	return summary


func test_a_letter_page_follows_the_stamp_page_and_is_read_aloud() -> void:
	screen.min_show_s = 0.0
	screen.open(_letter_summary(), _lines())
	assert_false(screen.is_showing_letter(), "le tampon d'abord")
	watch_signals(screen)
	screen.close()
	assert_true(screen.is_showing_letter(), "puis la lettre")
	assert_signal_not_emitted(screen, "closed")
	assert_eq(screen.letter_text(), "Cher facteur, une fête arrive au village !")
	assert_eq(screen.letter_author_text(), "Madame Farine")
	assert_eq(spoken[-1], "Cher facteur, une fête arrive au village !", "la lettre est dite à voix haute")
	var labels: Array[WordLabel] = screen.letter_word_labels()
	assert_eq(labels.size(), 1)
	assert_eq(labels[0].syllables, PackedStringArray(["fê", "te"]), "le mot difficile avec ses syllabes")
	assert_true(labels[0].colored_syllables)
	screen.close()
	assert_signal_emitted(screen, "closed")


func test_without_a_letter_the_stamp_page_closes_at_once() -> void:
	screen.min_show_s = 0.0
	screen.open(_make_summary({"id": "timbre_moulin", "kind": "stamp", "text": "un timbre"}), _lines())
	watch_signals(screen)
	screen.close()
	assert_false(screen.is_showing_letter())
	assert_signal_emitted(screen, "closed")


func test_the_stamp_card_lies_on_a_painted_post_office_counter() -> void:
	screen.open(_make_summary({"id": "timbre_moulin", "kind": "stamp", "text": "un timbre"}), _lines())
	await wait_process_frames(2)
	var backdrop: PostCounterBackdrop = screen.get_node("%Backdrop") as PostCounterBackdrop
	assert_not_null(backdrop, "le fond est le guichet peint, plus une page blanche")
	var card_rect: Rect2 = (screen.get_node("%Card") as Control).get_global_rect()
	assert_gt(backdrop.counter_top, card_rect.position.y, "le comptoir commence derrière la carte")
	assert_lt(backdrop.counter_top, card_rect.end.y, "la carte est posée dessus")


func test_the_letter_arrives_in_a_painted_envelope_that_opens() -> void:
	screen.min_show_s = 0.0
	screen.open(_letter_summary(), _lines())
	var envelope: PaintedEnvelope = screen.get_node("%Envelope") as PaintedEnvelope
	screen.close()
	assert_true(envelope.is_closed(), "l'enveloppe arrive fermée")
	assert_false(screen.is_envelope_open())
	await wait_seconds(PaintedEnvelope.OPENING_SECONDS + 0.4)
	assert_true(screen.is_envelope_open(), "puis elle s'ouvre")
