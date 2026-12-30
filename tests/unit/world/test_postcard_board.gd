extends GutTest
## #125 : le tableau du bureau de poste montre les cartes postales trouvées et laisse un
## emplacement vide pour les autres ; près de lui, `interact` / `read_aloud` lit leurs phrases.

const SCENE: PackedScene = preload("res://scenes/main/round.tscn")
const DIRECTOR := preload("res://scripts/core/session_director.gd")
const WORD_BANK := preload("res://scripts/core/word_bank.gd")
const PROGRESS := preload("res://scripts/core/progress.gd")
const GAME_STATE := preload("res://scripts/core/game_state.gd")

var save_dir: String = ""
var state: Node
var director: Node
var spoken: Array[String] = []


func before_each() -> void:
	save_dir = ProjectSettings.globalize_path("res://.godot/test_saves/board_%d" % Time.get_ticks_usec())
	var bank: Node = autofree(WORD_BANK.new())
	bank.load_file("res://tests/fixtures/week_ce2.json")
	var progress: Node = autofree(PROGRESS.new())
	state = autofree(GAME_STATE.new())
	state.save_dir = save_dir
	state.progress = progress
	director = autofree(DIRECTOR.new())
	director.word_bank = bank
	director.progress = progress
	director.game_state = state
	spoken.clear()


func after_each() -> void:
	if not DirAccess.dir_exists_absolute(save_dir):
		return
	for f: String in DirAccess.get_files_at(save_dir):
		DirAccess.remove_absolute(save_dir.path_join(f))
	DirAccess.remove_absolute(save_dir)


func _round_scene() -> RoundScene:
	var scene: RoundScene = SCENE.instantiate() as RoundScene
	scene.autostart = false
	scene.fade_seconds = 0.0
	scene.director = director
	scene.speaker = func(t: String) -> void: spoken.append(t)
	scene.wait_for_speech = false
	add_child_autofree(scene)
	await wait_physics_frames(2)
	scene.start(5)
	scene.postman().parcels().fill([] as Array[PackedStringArray])
	spoken.clear()
	return scene


func _press(action: StringName, scene: RoundScene) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	scene._unhandled_input(event)


func test_two_found_out_of_n_show_two_cards_and_the_rest_empty() -> void:
	var cards: Array = state.postcards()
	state.postcards_found.append(str(cards[0]["id"]))
	state.postcards_found.append(str(cards[2]["id"]))
	var scene: RoundScene = await _round_scene()
	var board: PostcardBoard = scene.board()
	assert_eq(board.pinned.size(), 2)
	assert_eq(board.empty.size(), cards.size() - 2)
	var names: Array[String] = []
	for child: Node in board.get_children():
		names.append(child.name)
	assert_eq(names.filter(func(n: String) -> bool: return n.begins_with("Card_")).size(), 2)
	assert_eq(names.filter(func(n: String) -> bool: return n.begins_with("Empty_")).size(), cards.size() - 2)


func test_nothing_found_leaves_every_spot_empty() -> void:
	var scene: RoundScene = await _round_scene()
	assert_eq(scene.board().pinned.size(), 0)
	assert_eq(scene.board().empty.size(), state.postcards().size())


func test_a_find_during_play_updates_the_board() -> void:
	var scene: RoundScene = await _round_scene()
	state.record_postcard_found(str(state.postcards()[1]["id"]))
	assert_eq(scene.board().pinned.size(), 1)
	assert_eq(scene.board().empty.size(), state.postcards().size() - 1)


func test_read_aloud_near_the_board_reads_each_found_sentence() -> void:
	var cards: Array = state.postcards()
	state.postcards_found.append(str(cards[0]["id"]))
	state.postcards_found.append(str(cards[1]["id"]))
	var scene: RoundScene = await _round_scene()
	scene._set_phase(RoundScene.Phase.FREE)
	scene.postman().global_position = scene.board().global_position
	_press(&"read_aloud", scene)
	assert_eq(spoken.size(), 1)
	assert_true(spoken[0].contains(str(cards[0]["text"])))
	assert_true(spoken[0].contains(str(cards[1]["text"])))
	assert_eq(scene.bubble_text(), spoken[0], "la phrase est écrite sur l'étiquette nette")


func test_interact_near_the_board_opens_the_album_and_interact_closes_it() -> void:
	var cards: Array = state.postcards()
	state.postcards_found.append(str(cards[2]["id"]))
	state.postcards_found.append(str(cards[0]["id"]))
	var scene: RoundScene = await _round_scene()
	scene._set_phase(RoundScene.Phase.FREE)
	scene.postman().global_position = scene.board().global_position
	_press(&"interact", scene)
	assert_true(scene.album().is_open())
	assert_eq(scene.album().listed, [cards[0]["id"], cards[2]["id"]] as Array[String])
	assert_eq(scene.album().text_labels()[0].text, cards[0]["text"])
	assert_eq(spoken.size(), 0, "l'album ne lit rien tout seul : le bouton de lecture lit l'étiquette visée")
	_press(&"read_aloud", scene)
	assert_eq(spoken.size(), 0, "la lecture du tableau laisse la main à l'album")
	_press(&"interact", scene)
	assert_false(scene.album().is_open())


func test_far_from_the_board_interact_opens_no_album() -> void:
	var scene: RoundScene = await _round_scene()
	scene._set_phase(RoundScene.Phase.FREE)
	scene.postman().global_position = scene.board().global_position + Vector3(30, 0, 0)
	_press(&"interact", scene)
	assert_false(scene.album().is_open())


func test_at_the_post_office_door_the_board_does_not_take_read_aloud() -> void:
	state.postcards_found.append(str(state.postcards()[0]["id"]))
	var scene: RoundScene = await _round_scene()
	scene._set_phase(RoundScene.Phase.FREE)
	scene.postman().global_position = scene.door_of("PostOffice")
	assert_true(scene.board().is_near(scene.postman().global_position), "la porte est dans la zone du tableau")
	_press(&"read_aloud", scene)
	assert_eq(scene.read_board(), "")
	assert_eq(spoken.size(), 0)


func test_during_a_walk_the_board_does_not_take_read_aloud() -> void:
	state.postcards_found.append(str(state.postcards()[0]["id"]))
	var scene: RoundScene = await _round_scene()
	scene.phase = RoundScene.Phase.WALK
	scene.postman().global_position = scene.board().global_position
	_press(&"read_aloud", scene)
	assert_eq(spoken.size(), 0)


func test_far_from_the_board_nothing_is_read() -> void:
	state.postcards_found.append(str(state.postcards()[0]["id"]))
	var scene: RoundScene = await _round_scene()
	scene._set_phase(RoundScene.Phase.FREE)
	scene.postman().global_position = scene.board().global_position + Vector3(30, 0, 0)
	_press(&"read_aloud", scene)
	assert_eq(spoken.size(), 0)


func test_open_album_sits_above_the_hud_and_the_return_screen() -> void:
	var scene: RoundScene = await _round_scene()
	var layer: CanvasLayer = scene.album().get_parent() as CanvasLayer
	assert_not_null(layer, "l'album est dans un calque à lui")
	assert_gt(layer.layer, (scene.get_node("HudLayer") as CanvasLayer).layer)
	assert_gt(layer.layer, (scene.get_node("ReturnLayer") as CanvasLayer).layer)


func test_the_postman_stays_still_while_the_album_is_open_and_is_freed_on_close() -> void:
	state.postcards_found.append(str(state.postcards()[0]["id"]))
	var scene: RoundScene = await _round_scene()
	scene._set_phase(RoundScene.Phase.FREE)
	scene.postman().global_position = scene.board().global_position
	_press(&"interact", scene)
	assert_true(scene.album().is_open())
	assert_false(scene.postman().controlled, "le stick ne commande plus le facteur")
	await wait_physics_frames(3)
	Input.action_press(&"move_right")
	var before: Vector3 = scene.postman().global_position
	await wait_physics_frames(3)
	Input.action_release(&"move_right")
	assert_eq(scene.postman().walk_direction, Vector3.ZERO)
	assert_eq(scene.postman().global_position, before, "le facteur n'a pas bougé")
	_press(&"interact", scene)
	assert_true(scene.postman().controlled, "l'album fermé, le facteur reprend la main")
