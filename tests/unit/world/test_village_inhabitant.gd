extends GutTest
## #192 : quand l'étape `inhabitant` de Léon est franchie, il emménage au bord de la rivière ; en
## temps libre, l'enfant s'approche et lit son bonjour et sa demande sur une étiquette nette.

const SCENE: PackedScene = preload("res://scenes/main/round.tscn")
const DIRECTOR := preload("res://scripts/core/session_director.gd")
const WORD_BANK := preload("res://scripts/core/word_bank.gd")
const PROGRESS := preload("res://scripts/core/progress.gd")
const GAME_STATE := preload("res://scripts/core/game_state.gd")
const WEEK_PATH: String = "res://tests/fixtures/week_ce2.json"
const LEON: String = "leon_pecheur"
const STEP: String = "arrivee_leon"

var round_scene: RoundScene
var state: Node
var director: Node
var save_dir: String = ""
var spoken: Array[String] = []


func before_each() -> void:
	save_dir = ProjectSettings.globalize_path("res://.godot/test_saves/leon_%d" % Time.get_ticks_usec())
	var bank: Node = autofree(WORD_BANK.new())
	bank.load_file(WEEK_PATH)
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
	if DirAccess.dir_exists_absolute(save_dir):
		for f: String in DirAccess.get_files_at(save_dir):
			DirAccess.remove_absolute(save_dir.path_join(f))
	DirAccess.remove_absolute(save_dir)


func _round_after(rounds: int) -> RoundScene:
	for i: int in rounds:
		var plan := SessionPlan.new()
		plan.date = "2026-12-%02d" % (i + 1)
		state.finish_round(plan, "2026-W52", [], 600.0, 0.0)
	round_scene = SCENE.instantiate() as RoundScene
	round_scene.autostart = false
	round_scene.fade_seconds = 0.0
	round_scene.director = director
	round_scene.speaker = func(text: String) -> void: spoken.append(text)
	round_scene.wait_for_speech = false
	add_child_autofree(round_scene)
	await wait_physics_frames(2)
	round_scene.start(1)
	return round_scene


func _unlock_round() -> int:
	for step: Dictionary in state.growth_steps():
		if step["id"] == STEP:
			return int(step["rounds"])
	return -1


func _walk_to_free_time() -> void:
	round_scene._set_phase(RoundScene.Phase.FREE)
	round_scene.postman().controlled = true


func test_nobody_lives_by_the_river_before_the_step_is_unlocked() -> void:
	var scene: RoundScene = await _round_after(_unlock_round() - 1)
	assert_false(state.unlocked_growth().has(STEP))
	assert_null(scene.villager(LEON))
	assert_eq(scene.villager_ids(), [] as Array[String])
	assert_null(scene.find_child("Villager_%s" % LEON, true, false))


func test_the_inhabitant_is_there_once_the_step_is_unlocked_and_stays_in_every_following_round() -> void:
	var rounds: int = _unlock_round()
	var scene: RoundScene = await _round_after(rounds)
	assert_not_null(scene.villager(LEON))
	assert_not_null(scene.find_child("Villager_%s" % LEON, true, false))
	scene.queue_free()
	await wait_physics_frames(2)
	# Les tournées suivantes (et un nouveau départ) : il est toujours là.
	var later: RoundScene = await _round_after(5)
	assert_not_null(later.villager(LEON))
	state.start_new_week()
	var after_week: RoundScene = await _round_after(0)
	assert_not_null(after_week.villager(LEON))


## #319 : sur la place, Léon est un personnage peint en pied (sa planche de trois vues), sans corps géométrique.
func test_on_the_square_he_is_a_full_body_painted_character_with_no_geometric_body() -> void:
	var scene: RoundScene = await _round_after(_unlock_round())
	var leon: Node3D = scene.villager(LEON)
	var painted: Array[Node] = leon.find_children("*", "PaintedSprite", true, false)
	assert_eq(painted.size(), 1, "une peinture")
	var data: Dictionary = ContextPicker.load_characters()[LEON]
	var figure: PaintedSprite = painted[0] as PaintedSprite
	assert_eq(figure.painting, InhabitantLook.sheet(data), "sa planche pleine hauteur")
	assert_not_null(figure.painting)
	assert_eq(leon.find_children("*", "MeshInstance3D", true, false).size(), 1, "aucun volume en plus de la peinture")
	assert_null(leon.get_node_or_null("Body"))
	assert_almost_eq(figure.global_position.y + figure.size.y * (0.5 - figure.ground), 0.0, 0.01, "les pieds touchent le sol")


func test_every_inhabitant_of_the_village_has_a_painted_three_view_sheet() -> void:
	var characters: Dictionary = ContextPicker.load_characters()
	for id: Variant in characters:
		var sheet: Texture2D = InhabitantLook.sheet(characters[id])
		assert_not_null(sheet, "%s : une planche" % id)
		assert_eq(sheet.get_width(), 2049, "%s : trois vues côte à côte" % id)


func test_the_view_shown_follows_where_he_faces() -> void:
	var scene: RoundScene = await _round_after(_unlock_round())
	var leon: Node3D = scene.villager(LEON)
	var figure: PaintedSprite = leon.get_node("Painting") as PaintedSprite
	var postman: Postman = scene.postman()
	var camera_basis: Basis = scene.get_viewport().get_camera_3d().global_basis if scene.get_viewport().get_camera_3d() != null else Basis.IDENTITY
	var toward_screen: Vector3 = Vector3(camera_basis.z.x, 0.0, camera_basis.z.z).normalized()
	var across_screen: Vector3 = Vector3(camera_basis.x.x, 0.0, camera_basis.x.z).normalized()
	postman.global_position = leon.global_position + toward_screen * 1.0
	scene._face_postman(leon)
	assert_eq(figure.region, Postman.SHEET_VIEWS[&"front"], "face au facteur venu vers l'écran")
	postman.global_position = leon.global_position - toward_screen * 1.0
	scene._face_postman(leon)
	assert_eq(figure.region, Postman.SHEET_VIEWS[&"back"], "de dos quand le facteur est derrière lui")
	postman.global_position = leon.global_position + across_screen * 1.0
	scene._face_postman(leon)
	assert_eq(figure.region, Postman.SHEET_VIEWS[&"side"])
	assert_false(figure.flip_h)
	postman.global_position = leon.global_position - across_screen * 1.0
	scene._face_postman(leon)
	assert_true(figure.flip_h, "profil retourné vers la gauche de l'écran")


func test_the_painted_cutout_drops_the_transparent_background_of_a_portrait() -> void:
	var code: String = (load("res://shaders/painted_cutout.gdshader") as Shader).code
	assert_true(code.contains("* t.a"), "l'alpha de l'image découpe le portrait : pas de carte carrée")


func test_every_inhabitant_stands_on_the_ground_as_a_painted_sheet_with_no_plain_body() -> void:
	var scene: RoundScene = await _round_after(_unlock_round())
	var characters: Dictionary = ContextPicker.load_characters()
	for id: Variant in characters:
		var data: Dictionary = characters[id]
		var standing: Node3D = scene._make_villager(data, Vector3.ZERO)
		add_child_autofree(standing)
		var figure: PaintedSprite = standing.get_node("Painting") as PaintedSprite
		assert_eq(figure.painting, InhabitantLook.sheet(data), "%s : sa planche" % id)
		assert_almost_eq(figure.global_position.y + figure.size.y * (0.5 - figure.ground), 0.0, 0.01, "%s : les pieds touchent le sol" % id)
		for mesh: Node in standing.find_children("*", "MeshInstance3D", true, false):
			assert_false((mesh as MeshInstance3D).mesh is CapsuleMesh or (mesh as MeshInstance3D).mesh is BoxMesh, "%s : aucun volume simple" % id)


func test_finishing_the_round_that_crosses_the_step_brings_him_in_at_once() -> void:
	var scene: RoundScene = await _round_after(_unlock_round() - 1)
	assert_null(scene.villager(LEON))
	var plan := SessionPlan.new()
	plan.date = "2026-12-30"
	state.finish_round(plan, "2026-W52", [], 600.0, 0.0)
	assert_not_null(scene.villager(LEON))


func test_walking_up_to_him_shows_his_words_on_a_clean_label_and_reads_them() -> void:
	var scene: RoundScene = await _round_after(_unlock_round())
	_walk_to_free_time()
	var postman: Postman = scene.postman()
	postman.global_position = scene.villager(LEON).global_position + Vector3(3.5, 0, 0)
	await wait_physics_frames(2)
	assert_eq(scene.villager_near_postman(), "")
	postman.global_position = scene.villager(LEON).global_position + Vector3(1.0, 0, 0)
	spoken.clear()
	await wait_physics_frames(2)
	var data: Dictionary = ContextPicker.load_characters()[LEON]
	var line: String = scene.villager_line(LEON)
	assert_string_contains(line, str(data["speech"]["greeting"]))
	assert_string_contains(line, str(data["speech"]["request"]))
	assert_eq(scene.bubble_text(), line)
	assert_eq(spoken, [line] as Array[String], "la bulle est dite à voix haute, une seule fois")
	# Invariant 3 : une étiquette blanche (WordLabel), cible du bouton de lecture.
	var bubble: WordLabel = scene.get_node("%Bubble") as WordLabel
	assert_true(bubble.is_in_group(WordLabel.TARGET_GROUP))
	assert_eq(bubble.read_text(), line)
	# `interact` répète ce qu'il a dit.
	spoken.clear()
	var press := InputEventAction.new()
	press.action = &"interact"
	press.pressed = true
	scene._unhandled_input(press)
	assert_eq(spoken, [line] as Array[String])
	# S'éloigner range la bulle.
	postman.global_position = scene.villager(LEON).global_position + Vector3(5, 0, 0)
	await wait_physics_frames(2)
	assert_eq(scene.bubble_text(), "")


func test_his_bubble_only_opens_in_free_time() -> void:
	var scene: RoundScene = await _round_after(_unlock_round())
	scene._set_phase(RoundScene.Phase.WALK)
	scene.postman().global_position = scene.villager(LEON).global_position + Vector3(1.0, 0, 0)
	spoken.clear()
	await wait_physics_frames(2)
	assert_eq(scene.bubble_text(), "")
	assert_eq(spoken, [] as Array[String])


func test_every_clip_of_his_words_is_a_round_text_so_it_has_a_voice() -> void:
	var fixture: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/round_texts.json"))
	var clips: Array = Array(RoundTexts.round_texts(fixture["week"])).map(func(c: String) -> String: return Speech.normalize(c))
	var data: Dictionary = ContextPicker.load_characters()[LEON]
	for text: String in [data["name"], data["speech"]["greeting"], data["speech"]["request"], data["speech"]["word"]["text"]]:
		for clip: String in Speech.split_clips(text):
			assert_true(clips.has(Speech.normalize(clip)), "pas de voix pour « %s »" % clip)


func test_every_word_he_says_has_a_syllable_split() -> void:
	var data: Dictionary = ContextPicker.load_characters()[LEON]
	var word: Dictionary = data["speech"]["word"]
	assert_eq("".join(PackedStringArray(word["syllables"])), word["text"], "le mot de sa demande a son découpage écrit")
	assert_string_contains(data["speech"]["request"], word["text"])
	for text: String in [data["name"], data["speech"]["greeting"], data["speech"]["request"]]:
		for token: String in text.split(" ", false):
			var piece: String = token.strip_edges().trim_prefix("«").trim_suffix(",").trim_suffix(".").trim_suffix("!").trim_suffix("?").trim_suffix(":")
			if piece == "" or not (piece.to_upper() != piece.to_lower()):
				continue
			var parts: PackedStringArray = Syllabifier.split(piece.get_slice("'", piece.get_slice_count("'") - 1))
			assert_false(parts.is_empty(), "« %s » n'a pas de syllabes" % piece)
	# La bulle colore ses syllabes avec le même découpage que le jeu.
	var label: WordLabel = autofree(preload("res://scenes/ui/word_label.tscn").instantiate())
	add_child(label)
	label.text = str(word["text"])
	label.syllables = PackedStringArray(word["syllables"])
	assert_eq(label.syllables_by_word(), [PackedStringArray(word["syllables"])] as Array[PackedStringArray])


func test_he_is_a_valid_character_file_standing_on_the_ground_of_the_village() -> void:
	var data: Dictionary = ContextPicker.load_characters()[LEON]
	assert_eq(data["place"], "Village")
	assert_eq(ContextPicker.character_of("HouseA", ContextPicker.load_characters()), "mme_farine", "il ne prend la maison de personne")
	var spot: Array = data["spot"]
	assert_between(float(spot[0]), 33.0, 37.0, "sur la rive ouest de la rivière")
	assert_between(float(spot[1]), -10.0, 12.0)
