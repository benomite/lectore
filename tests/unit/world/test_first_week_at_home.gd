extends GutTest
## #246 : la première semaine à la maison, de bout en bout, comme le parent puis l'enfant la vivent.
## Depuis l'écran titre, le parent ouvre son espace, tape les 10 mots et demande « être et avoir au
## présent » à l'assistant (simulé, jamais le réseau), dit « ok » : la semaine est enregistrée et ses
## voix sont faites une fois, avec la clé de sa machine. L'enfant joue alors une tournée jusqu'au
## retour, chaque texte lu ayant sa voix. Le jeu fermé puis rouvert garde la semaine et les progrès,
## et les tournées 2 et 3 ne rejouent pas la première.

const MAIN: PackedScene = preload("res://scenes/main/main.tscn")
const SPEECH := preload("res://scripts/core/speech.gd")
const DIRECTOR := preload("res://scripts/core/session_director.gd")
const WORD_BANK := preload("res://scripts/core/word_bank.gd")
const PROGRESS := preload("res://scripts/core/progress.gd")
const GAME_STATE := preload("res://scripts/core/game_state.gd")
const RULE_ID: String = "etre_avoir_present"
const PARENT_KEY: String = "sk_parent_machine"
const WEEK_ID: String = "2026-W53"
const MAX_ACTIONS: int = 100
const WORDS: Array = [
	["chapeau", ["cha", "peau"]], ["gâteau", ["gâ", "teau"]], ["bateau", ["ba", "teau"]], ["oiseau", ["oi", "seau"]],
	["château", ["châ", "teau"]], ["cadeau", ["ca", "deau"]], ["maison", ["mai", "son"]], ["jardin", ["jar", "din"]],
	["lapin", ["la", "pin"]], ["cheval", ["che", "val"]],
]


## Un LlmClient qui n'ouvre aucune connexion : il rend la réponse qu'on lui donne.
class StubLlm:
	extends LlmClient
	var reply: String = ""
	var sent: int = 0

	func is_available() -> bool:
		return true

	func chat(_messages: Array, _system: String = "") -> Dictionary:
		sent += 1
		return {"ok": true, "text": reply, "error": ""}


var root_dir: String = ""
var main: Main
var speech: Node
var llm_stub: StubLlm
var fetched: Array[String] = []
var keys_used: Dictionary = {}
var spoken: Array[String] = []
var silent: PackedStringArray = []


func before_each() -> void:
	root_dir = ProjectSettings.globalize_path("res://.godot/test_saves/first_week_%d" % Time.get_ticks_usec())
	fetched.clear()
	keys_used.clear()
	spoken.clear()
	silent.clear()
	speech = autofree(SPEECH.new())
	speech.cache_dir = root_dir.path_join("voice")
	add_child(speech)
	speech.config = speech.load_config(SPEECH.VOICE_CONFIG)
	var home: String = root_dir.path_join("home")
	DirAccess.make_dir_recursive_absolute(home.path_join(VoiceGenerator.KEY_FILE).get_base_dir())
	var key_file: FileAccess = FileAccess.open(home.path_join(VoiceGenerator.KEY_FILE), FileAccess.WRITE)
	key_file.store_string(PARENT_KEY + "\n")
	key_file.close()
	llm_stub = StubLlm.new()
	llm_stub.reply = _draft_reply()
	main = MAIN.instantiate() as Main
	main.autostart_round = false
	main.quitter = func() -> void: pass
	add_child_autofree(main)
	await wait_process_frames(2)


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


func _draft_reply() -> String:
	var words: Array = []
	for pair: Array in WORDS:
		words.append({"text": pair[0], "syllables": pair[1]})
	var body: Dictionary = {"message": "Voici la semaine : 10 mots et être et avoir au présent.", "draft": {"words": words, "rule_id": RULE_ID}}
	return "```json\n%s\n```" % JSON.stringify(body)


func _silent_mp3() -> PackedByteArray:
	var frame := PackedByteArray([0xFF, 0xFB, 0x90, 0x00])
	frame.resize(417)
	var out := PackedByteArray()
	for i: int in 4:
		out.append_array(frame)
	return out


func _elevenlabs(text: String, api_key: String) -> Dictionary:
	fetched.append(text)
	keys_used[api_key] = true
	return {"ok": true, "bytes": _silent_mp3()}


func _record(text: String) -> void:
	spoken.append(text)
	speech.villager = get_node(^"/root/Speech").villager
	if speech.clip_paths(text).is_empty() and not silent.has(text):
		silent.append(text)


## Ce que le jeu du parent garde sur sa machine : listes, sauvegarde, progrès (rouvert à chaque appel).
func _machine() -> Dictionary:
	var bank: Node = autofree(WORD_BANK.new())
	bank.weeks_dir = root_dir.path_join("weeks")
	bank.load_active(bank.weeks_dir)
	var progress: Node = autofree(PROGRESS.new())
	var state: Node = autofree(GAME_STATE.new())
	state.save_dir = root_dir.path_join("save")
	state.progress = progress
	state.load_all()
	var director: Node = autofree(DIRECTOR.new())
	director.word_bank = bank
	director.progress = progress
	director.game_state = state
	return {"bank": bank, "progress": progress, "state": state, "director": director}


## Le parent, depuis le titre : verrou, un message, « ok ». Rend la liste de ce qu'il a tapé.
func _parent_prepares_the_week(machine: Dictionary) -> Array[String]:
	var typed: Array[String] = []
	main.title().parent_button().gui_input.emit(_click())
	var space: ParentSpace = main.parent_space
	assert_not_null(space, "le lien du titre ouvre l'espace parent")
	space.word_bank = machine["bank"]
	space.game_state = machine["state"]
	space.week_id = WEEK_ID
	space.rules_dir = root_dir.path_join("rules")
	space.llm = llm_stub
	var voices := VoiceGenerator.new()
	voices.speech = speech
	voices.key_home = root_dir.path_join("home")
	voices.fetcher = _elevenlabs
	space.voice_generator = voices
	typed.append(str(space.lock_number))
	assert_true(space.answer_lock(typed[-1]))
	space.open_chat()
	var words: PackedStringArray = []
	for pair: Array in WORDS:
		words.append(pair[0])
	typed.append("Cette semaine : %s. Et la règle : être et avoir au présent." % ", ".join(words))
	await space.say(typed[-1])
	assert_eq(space.chat_state, ParentSpace.ChatState.DRAFT, "l'assistant propose un brouillon")
	typed.append("ok")
	await space.say(typed[-1])
	assert_eq(space.chat_state, ParentSpace.ChatState.ACCEPTED, "« ok » enregistre la semaine")
	return typed


func _click() -> InputEventMouseButton:
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	return click


## L'enfant, depuis le titre : « Partir en tournée », puis la tournée jouée jusqu'au retour.
func _child_plays_a_round(machine: Dictionary) -> void:
	main.close_parent_space()
	assert_true(main.title().visible, "retour à l'écran titre")
	main.title().takes_its_time = false
	main.title().start_button().gui_input.emit(_click())
	var round_scene: RoundScene = main.round_scene
	assert_not_null(round_scene, "« Partir en tournée » lance la tournée")
	round_scene.director = machine["director"]
	round_scene.speaker = _record
	round_scene.wait_for_speech = false
	round_scene.fade_seconds = 0.0
	round_scene.exercise_opened.connect(func(exercise: Exercise) -> void: exercise.set(&"speaker", _record))
	await wait_physics_frames(2)
	round_scene.start(11)
	for action in MAX_ACTIONS:
		match round_scene.phase:
			RoundScene.Phase.LESSON:
				round_scene.lesson().advance()
			RoundScene.Phase.WALK:
				round_scene.postman().global_position = round_scene.door_of(round_scene.target) + Vector3(0, 0, 0.6)
				await wait_physics_frames(3)
			RoundScene.Phase.EXERCISE:
				var exercise: Exercise = round_scene.exercise
				for id: String in exercise.request.item_ids():
					await exercise.answer(id, true)
				await wait_process_frames(3)
			RoundScene.Phase.RETURN:
				break
	assert_eq(round_scene.phase, RoundScene.Phase.RETURN, "la tournée va jusqu'au retour")


func _templates(steps: Array[Dictionary]) -> Array[String]:
	var out: Array[String] = []
	for step: Dictionary in steps:
		if step["kind"] != RoundBuilder.KIND_RETURN:
			out.append(str(step["template"]))
	return out


func _week_texts(bank: Node) -> PackedStringArray:
	var week: Dictionary = {"week": bank.week, "rule_id": bank.rule_id, "words": bank.words}
	return RoundTexts.reader_texts(week, PackedStringArray([RuleCatalog.DIR]))


func _villager_texts(bank: Node) -> Dictionary:
	var week: Dictionary = {"week": bank.week, "rule_id": bank.rule_id, "words": bank.words}
	return RoundTexts.villager_texts(week, PackedStringArray([RuleCatalog.DIR]))


func _voices_from_the_key_file() -> bool:
	if OS.get_environment(VoiceGenerator.KEY_ENV) != "":
		pending("ELEVENLABS_API_KEY défini sur cette machine : la clé ne vient pas du fichier")
		return false
	return true


func _missing_voices(texts: PackedStringArray, who: String = "") -> PackedStringArray:
	var generator: VoiceGenerator = autofree(VoiceGenerator.new())
	generator.speech = speech
	return generator.missing(texts, who)


func test_the_parent_enters_the_week_by_the_conversation_in_three_inputs_and_the_voices_are_made_once() -> void:
	if not _voices_from_the_key_file():
		return
	var machine: Dictionary = _machine()
	var typed: Array[String] = await _parent_prepares_the_week(machine)
	assert_eq(typed.size(), 3, "verrou, un message, « ok » : %s" % [typed])
	assert_eq(llm_stub.sent, 1, "« ok » ne repart pas à l'assistant")
	var bank: Node = machine["bank"]
	assert_eq(bank.rule_id, RULE_ID)
	assert_eq(bank.words.size(), 10)
	assert_eq(keys_used.keys(), [PARENT_KEY], "la clé du fichier de la machine du parent")
	var texts: PackedStringArray = _week_texts(bank)
	var requests: int = texts.size()
	var by_villager: Dictionary = _villager_texts(bank)
	for who: String in by_villager:
		requests += by_villager[who].size()
		assert_eq(_missing_voices(by_villager[who], who), PackedStringArray(), "%s a sa voix pour chacune de ses phrases" % who)
	assert_eq(fetched.size(), requests, "une demande par texte et par voix")
	assert_eq(_missing_voices(texts), PackedStringArray(), "chaque texte de la semaine a sa voix")
	var count: int = fetched.size()
	await main.parent_space.voice_generator.generate(texts)
	assert_eq(fetched.size(), count, "rien n'est redemandé : les voix sont faites une fois")


func test_the_child_then_plays_a_round_from_the_title_to_the_return_with_a_voice_for_every_text() -> void:
	if not _voices_from_the_key_file():
		return
	var machine: Dictionary = _machine()
	await _parent_prepares_the_week(machine)
	var count: int = fetched.size()
	await _child_plays_a_round(machine)
	assert_eq(fetched.size(), count, "la tournée ne demande aucune voix")
	assert_gt(spoken.size(), 0)
	assert_eq(silent, PackedStringArray(), "textes lus sans voix")
	assert_eq((machine["state"] as Node).history().size(), 1, "la tournée compte pour la semaine")


func test_closing_and_reopening_keeps_the_week_and_the_progress_and_the_next_rounds_differ() -> void:
	if not _voices_from_the_key_file():
		return
	var first: Dictionary = _machine()
	await _parent_prepares_the_week(first)
	await _child_plays_a_round(first)
	var first_round: Array[String] = _templates((first["director"] as Node).steps)
	var reopened: Dictionary = _machine()
	var bank: Node = reopened["bank"]
	assert_eq(bank.week, WEEK_ID)
	assert_eq(bank.rule_id, RULE_ID)
	assert_eq(bank.words, (first["bank"] as Node).words)
	var played: Dictionary = (first["progress"] as Node).words
	assert_false(played.is_empty())
	assert_eq(JSON.stringify((reopened["progress"] as Node).words, "", true), JSON.stringify(JSON.parse_string(JSON.stringify(played)), "", true), "les progrès de la tournée 1")
	assert_eq((reopened["state"] as Node).history().size(), 1)
	assert_eq(_missing_voices(_week_texts(bank)), PackedStringArray(), "les voix sont restées sur la machine")
	var director: Node = reopened["director"]
	var rounds: Array = [first_round]
	for round_index: int in [1, 2]:
		director.start_round(20 + round_index)
		rounds.append(_templates(director.steps))
		while director.current_step()["kind"] != RoundBuilder.KIND_RETURN:
			var results: Array[ExerciseResult] = []
			for id: String in (director.current_step()["request"] as ExerciseRequest).item_ids():
				var result := ExerciseResult.new()
				result.item_id = id
				result.success = true
				result.attempts = 1
				results.append(result)
			director.complete_step(results)
		director.finish_round()
	assert_ne(rounds[1], rounds[0], "la tournée 2 ne rejoue pas la 1")
	assert_ne(rounds[2], rounds[0], "la tournée 3 ne rejoue pas la 1")
	assert_ne(rounds[2], rounds[1], "la tournée 3 ne rejoue pas la 2")
