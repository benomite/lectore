extends GutTest
## #328 : l'album des timbres montre chaque timbre gagné avec sa peinture et son nom lu à voix haute,
## laisse un cadre perforé vide, sans texte ni chiffre, aux autres, range les objets notables sur
## leur propre page, et ne s'ouvre que depuis le titre (jamais pendant une tournée).

const MAIN: PackedScene = preload("res://scenes/main/main.tscn")
const GAME_STATE := preload("res://scripts/core/game_state.gd")
const PROGRESS := preload("res://scripts/core/progress.gd")

var spoken: Array[String] = []


func _catalogue() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/rewards.json"))


func _stamps(catalogue: Dictionary) -> Array:
	return catalogue["rewards"].filter(func(entry: Dictionary) -> bool: return entry["kind"] == "stamp")


func _album(owned: Array, catalogue: Dictionary) -> StampAlbum:
	var album := StampAlbum.new()
	add_child_autofree(album)
	album.set_texts("Mes timbres", "Mes objets", "Retour")
	album.open(owned, catalogue)
	return album


func _main_with(rewards: Array) -> Main:
	var state: Node = autofree(GAME_STATE.new())
	state.progress = autofree(PROGRESS.new())
	for id: Variant in rewards:
		state.rewards.append(str(id))
	var main: Main = MAIN.instantiate() as Main
	main.autostart_round = false
	main.game_state = state
	add_child_autofree(main)
	return main


func test_every_stamp_won_shows_its_painting_and_its_name() -> void:
	var catalogue: Dictionary = _catalogue()
	var stamps: Array = _stamps(catalogue)
	var album: StampAlbum = _album([stamps[1]["id"], stamps[0]["id"], "plante_guichet"], catalogue)
	assert_eq(album.stamps_listed, [stamps[0]["id"], stamps[1]["id"]] as Array[String], "dans l'ordre du catalogue, sans décoration")
	assert_eq(album.name_labels()[0].text, stamps[0]["text"])
	assert_eq(album.name_labels()[1].text, stamps[1]["text"])
	for id: String in album.stamps_listed:
		var picture: TextureRect = album.find_child("Won_%s" % id, true, false).get_node("Picture") as TextureRect
		assert_not_null(picture.texture, "la peinture de " + id)


func test_stamps_not_won_are_empty_perforated_frames_with_no_text() -> void:
	var catalogue: Dictionary = _catalogue()
	var stamps: Array = _stamps(catalogue)
	var album: StampAlbum = _album([stamps[0]["id"]], catalogue)
	assert_eq(album.stamps_empty.size(), stamps.size() - 1)
	var frames: Array[Node] = album.find_children("Empty_*", "PerforatedFrame", true, false)
	assert_eq(frames.size(), stamps.size() - 1)
	for frame: Node in frames:
		assert_eq(frame.get_child_count(), 0, "un cadre vide n'a ni étiquette ni icône")
	for text: String in album.shown_texts():
		assert_false(text.is_valid_int(), "aucun chiffre à atteindre")
		for stamp: Dictionary in stamps.slice(1):
			assert_ne(text, stamp["text"], "un timbre pas gagné ne se nomme pas")


func test_notable_objects_have_their_own_page() -> void:
	var catalogue: Dictionary = _catalogue()
	var notable: Array = catalogue["notable"]
	var album: StampAlbum = _album([notable[0]["id"], notable[2]["id"], _stamps(catalogue)[0]["id"]], catalogue)
	assert_eq(album.heading_text(), "Mes timbres")
	assert_false(album.shown_texts().has(notable[0]["text"]), "les objets ne sont pas sur la page des timbres")
	album.turn_button().gui_input.emit(_action(&"interact"))
	assert_eq(album.page, StampAlbum.Page.OBJECTS)
	assert_eq(album.heading_text(), "Mes objets")
	assert_eq(album.objects_listed, [notable[0]["id"], notable[2]["id"]] as Array[String])
	assert_eq(album.objects_empty.size(), notable.size() - 2)
	assert_eq(album.name_labels()[1].text, notable[2]["text"])
	var picture: TextureRect = album.find_child("Won_%s" % notable[0]["id"], true, false).get_node("Picture") as TextureRect
	assert_not_null(picture.texture)
	album.turn_button().gui_input.emit(_action(&"interact"))
	assert_eq(album.page, StampAlbum.Page.STAMPS)


func test_the_read_button_reads_the_aimed_name() -> void:
	var catalogue: Dictionary = _catalogue()
	var stamps: Array = _stamps(catalogue)
	var album: StampAlbum = _album([stamps[0]["id"], stamps[1]["id"]], catalogue)
	var reader: Node = load("res://scripts/core/read_aloud.gd").new()
	reader.speaker = func(text: String) -> void: spoken.append(text)
	add_child_autofree(reader)
	album.name_labels()[1].grab_focus()
	assert_eq(reader.read_aloud(), stamps[1]["text"])
	assert_eq(spoken, [stamps[1]["text"]] as Array[String])


func test_more_stamps_need_no_code_change() -> void:
	var catalogue: Dictionary = {"rewards": [], "notable": []}
	for i: int in 8:
		catalogue["rewards"].append({"id": "t%d" % i, "kind": "stamp", "text": "timbre %d" % i})
	var album: StampAlbum = _album(["t7", "t2"], catalogue)
	assert_eq(album.stamps_listed, ["t2", "t7"] as Array[String])
	assert_eq(album.stamps_empty.size(), 6)


func test_every_stamp_and_object_name_and_album_text_has_a_voice() -> void:
	var clips: Dictionary = {}
	for clip: String in RoundTexts.round_texts({"words": []}):
		clips[Speech.normalize(clip)] = true
	var catalogue: Dictionary = _catalogue()
	var lines: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/round.json"))["lines"]
	var texts: Array[String] = [str(lines["keepsakes_stamps"]), str(lines["album_objects"])]
	for entry: Dictionary in catalogue["rewards"] + catalogue["notable"]:
		texts.append(str(entry["text"]))
	for text: String in texts:
		assert_true(clips.has(Speech.normalize(text)), "« %s » n'a pas de voix" % text)


func test_the_pause_of_a_round_opens_the_stamp_album_with_the_profile_rewards_and_back_returns() -> void:
	var catalogue: Dictionary = _catalogue()
	var main: Main = _main_with([catalogue["notable"][1]["id"], _stamps(catalogue)[2]["id"]])
	await wait_process_frames(6)
	main.start_round()
	main.open_pause()
	assert_ne(main.pause_card.stamps_button().text, "")
	main.pause_card.stamps_button().gui_input.emit(_action(&"interact"))
	var stamp_album: StampAlbum = main.keepsakes.stamp_album
	assert_false(main.pause_card.visible)
	assert_true(stamp_album.can_process(), "l'album répond pendant la pause")
	assert_eq(stamp_album.stamps_listed, [_stamps(catalogue)[2]["id"]] as Array[String])
	stamp_album.turn_page()
	assert_eq(stamp_album.objects_listed, [catalogue["notable"][1]["id"]] as Array[String])
	stamp_album.back_button().gui_input.emit(_action(&"interact"))
	assert_null(main.keepsakes)
	assert_true(main.pause_card.visible)
	main.close_pause()


func test_the_pause_of_the_mill_shows_no_keepsake_of_the_village() -> void:
	var main: Main = _main_with([])
	await wait_process_frames(6)
	main.go_to_the_mill()
	main.mill_scene.save_dir = ""
	main.open_pause()
	for keepsake: WordLabel in [main.pause_card.map_button(), main.pause_card.album_button(), main.pause_card.stamps_button()]:
		assert_false(keepsake.visible)
	main.close_pause()


static func _action(name: StringName) -> InputEventAction:
	var event := InputEventAction.new()
	event.action = name
	event.pressed = true
	return event
