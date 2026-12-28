extends GutTest
## P1-14 : les décorations gagnées apparaissent dans le bureau de poste à la tournée suivante ;
## les timbres et les pièces de vélo n'y changent rien.

const SCENE: PackedScene = preload("res://scenes/main/round.tscn")
const DIRECTOR := preload("res://scripts/core/session_director.gd")
const WORD_BANK := preload("res://scripts/core/word_bank.gd")
const PROGRESS := preload("res://scripts/core/progress.gd")
const GAME_STATE := preload("res://scripts/core/game_state.gd")

var save_dir: String = ""
var state: Node
var director: Node


func before_each() -> void:
	save_dir = ProjectSettings.globalize_path("res://.godot/test_saves/decor_%d" % Time.get_ticks_usec())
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
	scene.speaker = func(_t: String) -> void: pass
	scene.wait_for_speech = false
	add_child_autofree(scene)
	await wait_physics_frames(2)
	scene.start(5)
	return scene


func test_an_empty_post_office_has_no_decoration() -> void:
	var scene: RoundScene = await _round_scene()
	assert_eq(scene.decor().shown.size(), 0)
	assert_eq(scene.decor().get_child_count(), 0)


func test_a_won_decoration_appears_at_the_next_round() -> void:
	state.add_reward("plante_guichet")
	var scene: RoundScene = await _round_scene()
	assert_eq(scene.decor().shown, ["plante_guichet"] as Array[String])
	assert_not_null(scene.decor().get_node_or_null("plante_guichet"), "la plante est posée")
	assert_true(scene.decor().get_parent() is Building, "elle est au bureau de poste")


func test_stamps_and_bike_parts_do_not_decorate_the_post_office() -> void:
	state.add_reward("timbre_moulin")
	state.add_reward("sonnette_velo")
	var scene: RoundScene = await _round_scene()
	assert_eq(scene.decor().shown.size(), 0)


func test_the_office_fills_up_with_every_decoration() -> void:
	state.add_reward("plante_guichet")
	state.add_reward("drapeau_poste")
	var scene: RoundScene = await _round_scene()
	assert_eq(scene.decor().shown.size(), 2)


func test_the_decoration_won_this_round_waits_for_the_next_one() -> void:
	var scene: RoundScene = await _round_scene()
	director.finish_round()
	# La récompense est dans le profil dès le retour ; elle se pose au bureau à la tournée suivante.
	state.add_reward("plante_guichet")
	assert_eq(scene.decor().shown.size(), 0, "pas de décor qui surgit pendant la tournée")
	var next: RoundScene = await _round_scene()
	assert_eq(next.decor().shown, ["plante_guichet"] as Array[String])


func test_every_decoration_reward_has_a_shape() -> void:
	for reward: Dictionary in director.all_rewards():
		if reward["kind"] == "decoration":
			assert_true(PostOfficeDecor.SPOTS.has(reward["id"]), "%s a une forme dans le bureau" % reward["id"])
