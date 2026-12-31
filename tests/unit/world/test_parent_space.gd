extends GutTest
## #58 : le parent saisit la semaine depuis le jeu, sans toucher à un fichier : verrou, mots collés,
## règle, Préparer, correction d'une coupure d'un clic, Valider ; la semaine repart en tournée 1 et
## les mots d'avant partent en révision.

const SPACE: PackedScene = preload("res://scenes/parent/parent_space.tscn")
const MAIN: PackedScene = preload("res://scenes/main/main.tscn")
const SPEECH := preload("res://scripts/core/speech.gd")
const WORD_BANK := preload("res://scripts/core/word_bank.gd")
const PROGRESS := preload("res://scripts/core/progress.gd")
const GAME_STATE := preload("res://scripts/core/game_state.gd")
const DIRECTOR := preload("res://scripts/core/session_director.gd")
const WEEK: String = "chapeau\ngâteau\ncheval\nbateau\noiseau\nle château\nbeaucoup\ntoujours\nil faut\nla maison"

var root_dir: String = ""
var bank: Node
var state: Node
var progress: Node
var space: ParentSpace
## Les voix (#142) : un Speech et un réseau simulés, jamais le vrai ElevenLabs ni le vrai cache.
var speech: Node
var voices: VoiceGenerator
var requested: Array[String] = []


func before_each() -> void:
	# Sous .godot/ (ignoré par git) : inscriptible même dans le bac à sable d'un agent.
	root_dir = ProjectSettings.globalize_path("res://.godot/test_saves/parent_%d" % Time.get_ticks_usec())
	bank = autofree(WORD_BANK.new())
	bank.weeks_dir = root_dir.path_join("weeks")
	progress = autofree(PROGRESS.new())
	state = autofree(GAME_STATE.new())
	state.save_dir = root_dir.path_join("save")
	state.progress = progress
	speech = autofree(SPEECH.new())
	speech.cache_dir = root_dir.path_join("voice")
	add_child(speech)
	speech.config = {"voice_id": "voiceX", "model": "eleven_v4", "language": "fr", "stability": 0.5, "similarity": 0.75}
	requested.clear()
	voices = autofree(VoiceGenerator.new())
	voices.speech = speech
	voices.fetcher = func(text: String, _api_key: String) -> Dictionary:
		requested.append(text)
		return {"ok": false, "error": "pas de réseau (test)"}
	space = SPACE.instantiate() as ParentSpace
	space.voice_generator = voices
	space.word_bank = bank
	space.game_state = state
	space.lock_number = 47
	space.week_id = "2026-W52"
	add_child_autofree(space)
	await wait_process_frames(1)


func after_each() -> void:
	_remove_tree(root_dir)


func _remove_tree(path: String) -> void:
	if not DirAccess.dir_exists_absolute(path):
		return
	for dir: String in DirAccess.get_directories_at(path):
		_remove_tree(path.path_join(dir))
	for f: String in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(f))
	DirAccess.remove_absolute(path)


func _open() -> void:
	assert_true(space.answer_lock("47"))


func test_title_screen_has_a_discreet_parent_entry() -> void:
	var main: Main = MAIN.instantiate() as Main
	main.autostart_round = false
	(main.get_node("Title") as TitleScreen).takes_its_time = false
	add_child_autofree(main)
	await wait_process_frames(2)
	var title: TitleScreen = main.title()
	var play: WordLabel = title.mill_button()
	var entry: WordLabel = title.parent_button()
	assert_eq(entry.text, "Espace parent")
	assert_eq(entry.modulate, Color.WHITE, "pas grisée : elle a l'air disponible")
	assert_lt(entry.font_size(), title.quit_button().font_size(), "discrète : plus petite que les autres")
	assert_lt(entry.size.y, play.size.y / 2.0)
	entry.gui_input.emit(_click())
	assert_not_null(main.parent_space, "l'entrée ouvre l'espace parent")
	assert_false(title.visible)
	assert_eq(main.parent_space.page, ParentSpace.Page.LOCK, "derrière le verrou")
	main.parent_space.closed.emit()
	assert_null(main.parent_space)
	assert_true(title.visible, "Retour ramène au titre")
	assert_null(main.round_scene)


static func _click() -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	return event


func test_the_space_opens_only_behind_the_lock() -> void:
	assert_eq(space.page, ParentSpace.Page.LOCK)
	assert_false(space.answer_lock("48"))
	assert_false(space.answer_lock(""))
	assert_eq(space.page, ParentSpace.Page.LOCK, "une mauvaise réponse ne fait rien")
	assert_true(space.answer_lock(" 47 "))
	assert_eq(space.page, ParentSpace.Page.ENTRY)


func test_the_parent_types_the_childs_first_name_once_and_the_game_keeps_it() -> void:
	_open()
	assert_eq(space._first_name.text, "", "sans prénom, le champ est vide")
	space._first_name.text_changed.emit("Mina")
	assert_eq(state.first_name, "Mina")
	assert_eq(PostmanName.first_name, "Mina", "le jeu s'en sert tout de suite")
	var next_launch: Node = autofree(GAME_STATE.new())
	next_launch.save_dir = state.save_dir
	next_launch.load_all()
	assert_eq(next_launch.first_name, "Mina", "gardé pour la prochaine fois")
	PostmanName.first_name = ""


func test_the_rule_list_explains_each_rule_in_a_sentence() -> void:
	_open()
	space.select_rule("pluriel_s_x")
	assert_eq(space.selected_rule_id(), "pluriel_s_x")
	assert_eq(space.rule_explanation(), "Quand il y en a plusieurs, on ajoute un s. Les mots en -eau prennent un x.")
	space.select_rule("")
	assert_eq(space.selected_rule_id(), "")


func test_prepare_shows_each_word_in_syllables() -> void:
	_open()
	space.set_words_text(WEEK)
	assert_true(space.prepare())
	assert_eq(space.page, ParentSpace.Page.REVIEW)
	assert_eq(space.entries.size(), 10)
	assert_eq(space.editor(0).syllables, ["cha", "peau"])
	assert_eq(space.editor(0).letters(), "chapeau")


func test_prepare_refuses_an_empty_field() -> void:
	_open()
	space.set_words_text("   \n")
	assert_false(space.prepare())
	assert_eq(space.page, ParentSpace.Page.ENTRY)


func test_clicking_between_letters_fixes_a_wrong_split() -> void:
	_open()
	space.set_words_text("chapeau")
	space.prepare()
	var editor: SyllableEditor = space.editor(0)
	# Le vrai bouton entre « cha » et « peau », pas un appel direct à la logique.
	editor.gap(3).pressed.emit()
	assert_eq(editor.syllables, ["chapeau"], "la coupure en trop est retirée")
	editor.gap(2).pressed.emit()
	assert_eq(editor.syllables, ["ch", "apeau"])
	assert_eq(space.entries[0]["syllables"], ["ch", "apeau"], "la correction est gardée pour Valider")


func test_validate_writes_the_week_and_makes_it_active() -> void:
	_open()
	space.set_words_text(WEEK)
	space.select_rule("pluriel_s_x")
	space.prepare()
	space.editor(0).gap(3).pressed.emit()
	space.editor(0).gap(2).pressed.emit()
	assert_true(space.validate())
	assert_eq(space.page, ParentSpace.Page.DONE)
	assert_eq(bank.week, "2026-W52")
	assert_eq(bank.rule_id, "pluriel_s_x")
	assert_eq(bank.words.size(), 10)
	assert_eq(bank.words[0]["syllables"], ["ch", "apeau"], "la correction du parent est dans la liste jouée")
	assert_true(FileAccess.file_exists(root_dir.path_join("weeks/2026-W52.json")))


func test_validate_restarts_the_week_at_round_one() -> void:
	# Deux tournées déjà jouées cette semaine-là (même identifiant de semaine que la nouvelle liste).
	bank.week = "2026-W52"
	var plan := SessionPlan.new()
	for i in 2:
		SaveStore.append_round(state.save_dir, SaveStore.round_entry(plan, "2026-W52", [], 1.0, 0.0))
	assert_eq(state.rounds_in_week("2026-W52"), 2)
	_open()
	space.set_words_text(WEEK)
	space.prepare()
	assert_true(space.validate())
	assert_eq(state.rounds_in_week("2026-W52"), 0, "la semaine repart à zéro")
	var director: Node = autofree(DIRECTOR.new())
	director.word_bank = bank
	director.progress = progress
	director.game_state = state
	director.start_round(7, "2026-12-22")
	assert_eq(director.plan.role, "discover", "tournée 1 de la semaine")
	# Et l'historique garde tout.
	assert_eq(state.history().size(), 2)


func test_the_next_round_uses_the_new_words() -> void:
	_open()
	space.set_words_text(WEEK)
	space.prepare()
	space.validate()
	var director: Node = autofree(DIRECTOR.new())
	director.word_bank = bank
	director.progress = progress
	director.game_state = state
	director.start_round(7, "2026-12-22")
	var ids: Array[String] = []
	for delivery: Dictionary in director.plan.deliveries:
		for id: String in delivery["items"]:
			ids.append(id)
	assert_gt(ids.size(), 0)
	for id: String in ids:
		assert_false(bank.get_word(id).is_empty(), "mot de la nouvelle liste : %s" % id)


func test_previous_words_go_to_revision() -> void:
	_open()
	space.set_words_text("chapeau\ngâteau")
	space.prepare()
	space.validate()
	assert_eq(bank.revision_words.size(), 0, "première liste : rien à réviser")
	# La semaine suivante : d'autres mots ; les deux premiers partent en révision.
	var next_space: ParentSpace = SPACE.instantiate() as ParentSpace
	next_space.word_bank = bank
	next_space.game_state = state
	next_space.lock_number = 47
	next_space.week_id = "2026-W53"
	add_child_autofree(next_space)
	await wait_process_frames(1)
	next_space.answer_lock("47")
	next_space.set_words_text("cheval\nbateau\ngâteau")
	next_space.prepare()
	next_space.validate()
	assert_eq(bank.week, "2026-W53")
	var ids: Array[String] = []
	for w: Dictionary in bank.revision_words:
		ids.append(w["id"])
	assert_eq(ids, ["chapeau"] as Array[String], "« gâteau » est dans la nouvelle liste : pas de doublon")
	# Un mot de révision dû revient dans une tournée qui n'est plus la découverte.
	progress.words["chapeau"] = WordProgress.new_record("2026-12-01")
	var director: Node = autofree(DIRECTOR.new())
	director.word_bank = bank
	director.progress = progress
	director.game_state = state
	var plan_words: Array = director._revision_words(bank, "practice", progress.words, "2026-12-22")
	assert_eq(plan_words.size(), 1)
	assert_eq(plan_words[0]["id"], "chapeau")
	assert_eq(director._revision_words(bank, "discover", progress.words, "2026-12-22").size(), 0, "jamais le jour de la découverte")


func test_a_second_list_the_same_week_keeps_the_first() -> void:
	_open()
	space.set_words_text("chapeau\ngâteau")
	space.prepare()
	space.validate()
	bank.save_week(WeekEntry.build(WeekEntry.prepare("cheval"), "", "2026-W52", "2026-12-23T09:00:00"))
	assert_true(FileAccess.file_exists(root_dir.path_join("weeks/2026-W52.json")), "la première est gardée")
	assert_true(FileAccess.file_exists(root_dir.path_join("weeks/2026-W52_02.json")))
	assert_eq(bank.words[0]["id"], "cheval", "la dernière est la liste active")
	assert_eq(bank.revision_words.size(), 2)


# --- #142 : les voix de la semaine, depuis l'espace parent ---


func _save_week(text: String) -> void:
	_open()
	space.set_words_text(text)
	space.prepare()
	space.validate()
	await wait_for_signal(space.voices_finished, 20)


## Un vrai MP3 (quelques images MPEG-1 couche 3 de silence) : Speech peut le jouer sans erreur du moteur.
func _silent_mp3() -> PackedByteArray:
	var frame := PackedByteArray([0xFF, 0xFB, 0x90, 0x00])
	frame.resize(417)
	var out := PackedByteArray()
	for i: int in 8:
		out.append_array(frame)
	return out


func _network_ok(text: String, _api_key: String) -> Dictionary:
	requested.append(text)
	return {"ok": true, "bytes": _silent_mp3()}


func test_saving_with_a_key_creates_the_missing_clips_and_the_next_round_plays_them() -> void:
	voices.key = "sk_test"
	voices.fetcher = _network_ok
	await _save_week("chapeau\ngâteau")
	assert_true(speech.has_cached("chapeau"))
	assert_true(speech.has_cached("gâteau"))
	assert_eq(speech.speak("chapeau"), "cache")
	assert_eq(speech.last_mode, "cache")
	assert_string_contains(space.voice_message, "prêtes")


func test_clips_already_in_the_cache_are_not_requested_again_on_save() -> void:
	voices.key = "sk_test"
	voices.fetcher = _network_ok
	DirAccess.make_dir_recursive_absolute(speech.cache_dir)
	var f: FileAccess = FileAccess.open(speech.cache_path("chapeau"), FileAccess.WRITE)
	f.store_buffer(PackedByteArray([9]))
	f.close()
	await _save_week("chapeau\ngâteau")
	assert_false(requested.has("chapeau"), "déjà en cache : jamais redemandé")
	assert_eq(requested.count("gâteau"), 1)


func test_without_a_key_the_week_still_saves_and_the_parent_is_told_about_the_system_voice() -> void:
	if OS.get_environment(VoiceGenerator.KEY_ENV) != "":
		pending("ELEVENLABS_API_KEY défini sur cette machine")
		return
	voices.fetcher = Callable()
	voices.key_home = root_dir.path_join("no_home")
	await _save_week("chapeau\ngâteau")
	assert_true(FileAccess.file_exists(root_dir.path_join("weeks/2026-W52.json")))
	assert_eq(space.page, ParentSpace.Page.DONE)
	assert_string_contains(space.voice_message, "voix du système")
	assert_eq(requested.size(), 0)


func test_a_network_failure_never_blocks_saving_the_week() -> void:
	voices.key = "sk_test"
	await _save_week("chapeau\ngâteau")
	assert_true(FileAccess.file_exists(root_dir.path_join("weeks/2026-W52.json")))
	assert_eq(bank.words.size(), 2)
	assert_string_contains(space.voice_message, "voix du système")
