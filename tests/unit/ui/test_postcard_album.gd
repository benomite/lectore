extends GutTest
## #196 : l'album des cartes postales montre les cartes trouvées (devinette et phrase sur étiquettes
## nettes), laisse un emplacement vide sans texte aux autres, se lit à voix haute et accepte n'importe
## quel nombre de cartes.

const MAIN: PackedScene = preload("res://scenes/main/main.tscn")
const GAME_STATE := preload("res://scripts/core/game_state.gd")
const PROGRESS := preload("res://scripts/core/progress.gd")

var spoken: Array[String] = []


func _cards() -> Array:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/postcards.json"))
	return data["postcards"]


func _album(found: Array, cards: Array) -> PostcardAlbum:
	var album := PostcardAlbum.new()
	add_child_autofree(album)
	album.open(found, cards)
	return album


func test_the_album_lists_exactly_the_found_cards_in_data_order() -> void:
	var cards: Array = _cards()
	# Trouvées dans le désordre : l'album suit l'ordre de data/postcards.json, pas celui des trouvailles.
	var found: Array = [cards[2]["id"], cards[0]["id"]]
	var album: PostcardAlbum = _album(found, cards)
	assert_eq(album.listed, [cards[0]["id"], cards[2]["id"]] as Array[String])
	var missing: Array[String] = []
	for card: Dictionary in cards.slice(1):
		if card["id"] != cards[2]["id"]:
			missing.append(card["id"])
	assert_eq(album.empty, missing)
	assert_eq(album.riddle_labels().size(), 2)


func test_found_cards_show_their_riddle_and_text_on_clean_labels() -> void:
	var cards: Array = _cards()
	var album: PostcardAlbum = _album([cards[1]["id"]], cards)
	assert_eq(album.riddle_labels()[0].text, cards[1]["riddle"])
	assert_eq(album.text_labels()[0].text, cards[1]["text"])
	assert_true(album.riddle_labels()[0] is WordLabel, "la devinette est sur une étiquette WordLabel")


func test_empty_slots_carry_no_text_and_no_symbol() -> void:
	var cards: Array = _cards()
	var album: PostcardAlbum = _album([cards[0]["id"]], cards)
	var slots: Array[Node] = album.find_children("Empty_*", "", true, false)
	assert_eq(slots.size(), cards.size() - 1)
	for slot: Node in slots:
		assert_eq(slot.get_child_count(), 0, "un emplacement vide n'a ni étiquette ni icône")
	for text: String in album.shown_texts():
		for card: Dictionary in cards.slice(1):
			assert_ne(text, card["riddle"])
			assert_ne(text, card["text"])


func test_found_cards_show_their_painting_and_missing_ones_stay_blank() -> void:
	var cards: Array = _cards()
	var party: Dictionary = cards.filter(func(card: Dictionary) -> bool: return card["id"] == "carte_fete_village")[0]
	var album: PostcardAlbum = _album([party["id"]], cards)
	var pictures: Array[Node] = album.find_children("Picture", "TextureRect", true, false)
	assert_eq(pictures.size(), 1)
	assert_eq((pictures[0] as TextureRect).texture, PostcardPicture.texture_of(party))
	var slots: Array[Node] = album.find_children("Empty_*", "", true, false)
	assert_eq(slots.size(), cards.size() - 1)
	for slot: Node in slots:
		assert_eq(slot.get_child_count(), 0)


func test_the_album_keeps_twelve_cards_in_a_scroll() -> void:
	var cards: Array = _cards()
	var ids: Array = cards.map(func(card: Dictionary) -> String: return str(card["id"]))
	var album: PostcardAlbum = _album(ids, cards)
	assert_eq(album.listed.size(), 12)
	assert_not_null(album.find_child("Scroll", true, false) as ScrollContainer)


func test_nothing_found_leaves_every_slot_empty() -> void:
	var cards: Array = _cards()
	var album: PostcardAlbum = _album([], cards)
	assert_eq(album.listed.size(), 0)
	assert_eq(album.empty.size(), cards.size())
	assert_eq(album.riddle_labels().size(), 0)


func test_more_cards_need_no_code_change() -> void:
	var cards: Array = []
	for i: int in 9:
		cards.append({"id": "c%d" % i, "riddle": "Devinette %d" % i, "text": "Phrase %d" % i})
	var found: Array = ["c8", "c3", "c0"]
	var album: PostcardAlbum = _album(found, cards)
	assert_eq(album.listed, ["c0", "c3", "c8"] as Array[String])
	assert_eq(album.empty.size(), 6)
	assert_eq(album.text_labels()[2].text, "Phrase 8")


func test_the_read_button_reads_the_aimed_card_text() -> void:
	var cards: Array = _cards()
	var album: PostcardAlbum = _album([cards[0]["id"], cards[1]["id"]], cards)
	var reader: Node = load("res://scripts/core/read_aloud.gd").new()
	reader.speaker = func(text: String) -> void: spoken.append(text)
	add_child_autofree(reader)
	album.text_labels()[1].grab_focus()
	assert_eq(reader.read_aloud(), cards[1]["text"])
	album.riddle_labels()[0].grab_focus()
	assert_eq(reader.read_aloud(), cards[0]["riddle"])
	assert_eq(spoken, [cards[1]["text"], cards[0]["riddle"]] as Array[String])


func test_every_riddle_and_text_is_in_the_voice_pipeline() -> void:
	var clips: Dictionary = {}
	for clip: String in RoundTexts.round_texts({"words": []}):
		clips[Speech.normalize(clip)] = true
	for card: Dictionary in _cards():
		for key: String in ["riddle", "text"]:
			for clip: String in Speech.split_clips(str(card[key])):
				assert_true(clips.has(Speech.normalize(clip)), "« %s » n'a pas de voix" % clip)


func test_the_pause_of_a_round_opens_the_album_with_the_profile_cards_and_back_returns() -> void:
	var cards: Array = _cards()
	var progress: Node = autofree(PROGRESS.new())
	var state: Node = autofree(GAME_STATE.new())
	state.progress = progress
	state.postcards_found.append(str(cards[3]["id"]))
	var main: Main = MAIN.instantiate() as Main
	main.autostart_round = false
	main.game_state = state
	add_child_autofree(main)
	await wait_process_frames(6)
	main.start_round()
	main.open_pause()
	assert_ne(main.pause_card.album_button().text, "")
	main.pause_card.album_button().gui_input.emit(_action(&"interact"))
	assert_false(main.pause_card.visible)
	assert_eq(main.keepsakes.album.listed, [cards[3]["id"]] as Array[String])
	main.keepsakes.album.back_button().gui_input.emit(_action(&"interact"))
	assert_null(main.keepsakes)
	assert_true(main.pause_card.visible)
	main.close_pause()


static func _action(name: StringName) -> InputEventAction:
	var event := InputEventAction.new()
	event.action = name
	event.pressed = true
	return event
