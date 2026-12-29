extends GutTest
## #147 : la page « Parler à l'assistant » de l'espace parent, avec un fournisseur simulé (jamais le
## réseau) : en attente, brouillon, correction, acceptée, sans clé, en erreur ; et ses critères
## (syllabes, règle nouvelle signalée, « ok » = règle + semaine + voix, semaine de conjugaison).

const SPACE: PackedScene = preload("res://scenes/parent/parent_space.tscn")
const SPEECH := preload("res://scripts/core/speech.gd")
const WORD_BANK := preload("res://scripts/core/word_bank.gd")
const PROGRESS := preload("res://scripts/core/progress.gd")
const GAME_STATE := preload("res://scripts/core/game_state.gd")


## Un LlmClient qui n'ouvre aucune connexion : il rend les réponses qu'on lui donne, dans l'ordre,
## et garde ce qu'on lui a envoyé. `gate` : la réponse n'arrive que quand le test dit `release`.
class StubLlm:
	extends LlmClient
	signal release
	var available: bool = true
	var replies: Array = []
	var sent: Array = []
	var gate: bool = false
	var fail: String = ""

	func is_available() -> bool:
		return available

	func chat(messages: Array, _system: String = "") -> Dictionary:
		sent.append(messages.duplicate(true))
		if gate:
			await release
		if fail != "":
			return {"ok": false, "text": "", "error": fail}
		return {"ok": true, "text": str(replies[mini(sent.size() - 1, replies.size() - 1)]), "error": ""}


var root_dir: String = ""
var bank: Node
var state: Node
var speech: Node
var voices: VoiceGenerator
var llm_stub: StubLlm
var space: ParentSpace
var requested: Array[String] = []


func before_each() -> void:
	root_dir = ProjectSettings.globalize_path("res://.godot/test_saves/chat_%d" % Time.get_ticks_usec())
	bank = autofree(WORD_BANK.new())
	bank.weeks_dir = root_dir.path_join("weeks")
	state = autofree(GAME_STATE.new())
	state.save_dir = root_dir.path_join("save")
	state.progress = autofree(PROGRESS.new())
	speech = autofree(SPEECH.new())
	speech.cache_dir = root_dir.path_join("voice")
	add_child(speech)
	speech.config = {"voice_id": "voiceX", "model": "eleven_v4", "language": "fr", "stability": 0.5, "similarity": 0.75}
	requested.clear()
	voices = autofree(VoiceGenerator.new())
	voices.speech = speech
	voices.key = "sk_test"
	voices.fetcher = _network_ok
	llm_stub = StubLlm.new()
	space = SPACE.instantiate() as ParentSpace
	space.llm = llm_stub
	space.voice_generator = voices
	space.word_bank = bank
	space.game_state = state
	space.rules_dir = root_dir.path_join("rules")
	space.lock_number = 47
	space.week_id = "2026-W52"
	add_child_autofree(space)
	await wait_process_frames(1)
	assert_true(space.answer_lock("47"))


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


func _reply(message: String, draft: Dictionary = {}) -> String:
	var body: Dictionary = {"message": message}
	if not draft.is_empty():
		body["draft"] = draft
	return "Voici.\n```json\n%s\n```\n" % JSON.stringify(body)


func _word(text: String, syllables: Array) -> Dictionary:
	return {"text": text, "syllables": syllables}


func _five_words() -> Array:
	return [
		_word("chapeau", ["cha", "peau"]), _word("gâteau", ["gâ", "teau"]), _word("cheval", ["che", "val"]),
		_word("château", ["châ", "teau"]), _word("bateau", ["ba", "teau"]),
	]


func _plural_rule() -> Dictionary:
	var items: Array = []
	for pair: Array in [["chapeau", "chapeaux"], ["gâteau", "gâteaux"], ["bateau", "bateaux"], ["château", "châteaux"], ["cadeau", "cadeaux"],
			["oiseau", "oiseaux"], ["tuyau", "tuyaux"], ["noyau", "noyaux"], ["journal", "journaux"], ["cheval", "chevaux"]]:
		items.append({"singular": "un " + pair[0], "plural": "des " + pair[1]})
	return {
		"version": 1, "id": "pluriel_au_eau_aux", "title": "Le pluriel en -au, -eau, -aux", "domain": "accords_gn",
		"templates": ["parcel_count"], "explanation": "Les mots en -au et -eau prennent un x au pluriel.", "items": items,
	}


func _open(replies: Array) -> void:
	llm_stub.replies = replies
	space.open_chat()


# --- Sans clé ---


func test_without_a_key_the_page_says_so_and_the_typed_list_still_works() -> void:
	llm_stub.available = false
	_open([])
	assert_eq(space.page, ParentSpace.Page.CHAT)
	assert_eq(space.chat_state, ParentSpace.ChatState.NO_KEY)
	assert_string_contains(space.chat_status(), "pas de clé")
	assert_string_contains(space.chat_status(), "Liste à taper")
	await space.say("cette semaine : chapeau")
	assert_eq(llm_stub.sent.size(), 0, "rien n'est envoyé sans clé")
	# La liste à taper marche comme avant.
	space.set_words_text("chapeau\ngâteau")
	assert_true(space.prepare())
	assert_true(space.validate())
	assert_eq(bank.words.size(), 2)
	await wait_process_frames(3)


# --- En attente, brouillon ---


func test_waiting_state_while_the_request_runs_then_the_draft() -> void:
	llm_stub.gate = true
	_open([_reply("Voilà, c'est juste ?", {"words": _five_words()})])
	assert_eq(space.chat_state, ParentSpace.ChatState.IDLE)
	space.say("cette semaine on travaille : chapeau, gâteau, cheval, château, bateau")
	assert_eq(space.chat_state, ParentSpace.ChatState.WAITING)
	assert_string_contains(space.chat_status(), "un instant")
	assert_eq(space.page, ParentSpace.Page.CHAT, "l'écran reste vivant pendant la requête")
	llm_stub.release.emit()
	await wait_process_frames(1)
	assert_eq(space.chat_state, ParentSpace.ChatState.DRAFT)
	assert_string_contains(space.chat_status(), "c'est bon")


func test_the_draft_shows_the_syllables_and_asks_whether_it_is_right() -> void:
	_open([_reply("C'est bien ça ?", {"words": _five_words()})])
	await space.say("this week: chapeau, gâteau, cheval, château, bateau")
	var lines: PackedStringArray = space.draft_lines()
	assert_true(lines.has("chapeau   →   cha · peau"), str(lines))
	assert_true(lines.has("château   →   châ · teau"))
	assert_eq(space.chat_state, ParentSpace.ChatState.DRAFT)
	assert_string_contains(space.chat_status(), "ok")
	assert_eq(space.chat_message_count(), 2, "ce que le parent a dit, ce que l'assistant répond")
	assert_eq(bank.words.size(), 0, "rien n'est enregistré avant « ok »")


func test_a_new_rule_is_shown_with_examples_and_flagged_as_outside_the_catalogue() -> void:
	_open([_reply("Voici la règle et dix mots.", {"words": _five_words(), "new_rule": _plural_rule()})])
	await space.say("plurals in -au, -eau, -aux")
	var text: String = "\n".join(space.draft_lines())
	assert_string_contains(text, "Règle : Le pluriel en -au, -eau, -aux")
	assert_string_contains(text, "un chapeau → des chapeaux")
	assert_string_contains(text, "pas dans le catalogue")
	assert_string_contains(text, "rédigée par l'assistant")


func test_an_answer_outside_the_formats_is_asked_again_never_shown() -> void:
	_open(["n'importe quoi", _reply("Voilà.", {"words": _five_words()})])
	await space.say("des mots")
	assert_eq(llm_stub.sent.size(), 2, "la réponse refusée est renvoyée au LLM")
	assert_eq(space.chat_state, ParentSpace.ChatState.DRAFT)
	assert_eq(space.draft_lines().size(), 7, "le titre, 5 mots, « pas de règle »")


# --- Correction ---


func test_a_correction_goes_back_to_the_llm_with_the_whole_conversation() -> void:
	var corrected: Array = _five_words()
	corrected[3] = _word("oiseaux", ["oi", "seaux"])
	_open([_reply("Voici.", {"words": _five_words()}), _reply("Je remplace château par oiseaux.", {"words": corrected})])
	await space.say("chapeau, gâteau, cheval, château, bateau")
	llm_stub.gate = true
	space.say("not that one, use oiseaux")
	assert_eq(space.chat_state, ParentSpace.ChatState.CORRECTION)
	assert_gt(space.draft_lines().size(), 0, "le brouillon reste affiché pendant la correction")
	llm_stub.release.emit()
	await wait_process_frames(1)
	assert_eq(space.chat_state, ParentSpace.ChatState.DRAFT)
	assert_true(space.draft_lines().has("oiseaux   →   oi · seaux"), str(space.draft_lines()))
	assert_false(space.draft_lines().has("château   →   châ · teau"))
	var sent: Array = llm_stub.sent.back()
	assert_eq(sent.back()["content"], "not that one, use oiseaux")
	assert_eq(sent.size(), 3, "la demande, le premier brouillon, la correction")


func test_a_network_error_is_said_in_words_and_retry_asks_again() -> void:
	llm_stub.fail = "network"
	_open([_reply("Voici.", {"words": _five_words()})])
	await space.say("chapeau")
	assert_eq(space.chat_state, ParentSpace.ChatState.ERROR)
	assert_string_contains(space.chat_status(), "n'arrive pas à joindre")
	assert_eq(bank.words.size(), 0)
	llm_stub.fail = ""
	await space.retry()
	assert_eq(space.chat_state, ParentSpace.ChatState.DRAFT)
	assert_eq(llm_stub.sent.back().size(), 1, "la même demande, sans doublon")


# --- « ok » : la semaine est prête ---


func test_ok_saves_the_week_and_makes_the_voices_without_asking_the_llm() -> void:
	_open([_reply("Voici.", {"words": _five_words()})])
	await space.say("chapeau, gâteau, cheval, château, bateau")
	await space.say("ok")
	assert_eq(llm_stub.sent.size(), 1, "« ok » n'est pas envoyé au LLM")
	assert_eq(space.chat_state, ParentSpace.ChatState.ACCEPTED)
	assert_eq(bank.week, "2026-W52")
	assert_eq(bank.words.size(), 5)
	assert_eq(bank.words[0]["syllables"], ["cha", "peau"])
	assert_true(FileAccess.file_exists(root_dir.path_join("weeks/2026-W52.json")))
	assert_true(speech.has_cached("chapeau"), "la voix ElevenLabs est faite, sans ligne de commande")
	assert_true(speech.has_cached("château"))
	assert_string_contains(space.voice_message, "prêtes")
	assert_string_contains(space.chat_status(), "C'est prêt")


func test_voice_progress_is_shown_as_text_on_the_page() -> void:
	_open([_reply("Voici.", {"words": _five_words()})])
	await space.say("chapeau")
	var seen: Array[String] = []
	voices.progress.connect(func(message: String) -> void: seen.append(message))
	await space.say("ok")
	assert_gt(seen.size(), 0)
	assert_string_contains(seen[0], "Voix : 1 sur")
	assert_eq(space._chat_voice.text, space.voice_message, "le dernier message de voix est sur la page")
	assert_string_contains(space._chat_voice.text, "prêtes")


func test_ok_saves_a_new_rule_first_and_the_week_plays_it() -> void:
	_open([_reply("Voici.", {"words": _five_words(), "new_rule": _plural_rule()})])
	await space.say("plurals in -au, -eau, -aux")
	await space.say("C'est bon !")
	assert_eq(space.chat_state, ParentSpace.ChatState.ACCEPTED)
	var rule: Dictionary = RuleCatalog.load_rule("pluriel_au_eau_aux", RuleCatalog.DIR, space.rules_dir)
	assert_eq(rule["origin"], RuleCatalog.ORIGIN_LLM, "enregistrée, et signalée comme écrite par l'assistant")
	assert_eq(bank.rule_id, "pluriel_au_eau_aux")
	assert_eq(RuleCatalog.templates_of("pluriel_au_eau_aux", RuleCatalog.DIR, space.rules_dir), PackedStringArray(["parcel_count"]))
	assert_true(speech.has_cached("chapeaux"), "les formes de la règle ont leur voix")


func test_a_conjugation_week_uses_the_wet_letter_rule() -> void:
	var words: Array = [_word("finir", ["fi", "nir"]), _word("choisir", ["choi", "sir"]), _word("grandir", ["gran", "dir"])]
	_open([_reply("Une semaine de conjugaison.", {"words": words, "rule_id": "imparfait_2e_groupe"})])
	await space.say("2nd-group verbs in the imparfait")
	assert_string_contains("\n".join(space.draft_lines()), "Les verbes du 2e groupe à l'imparfait")
	assert_eq("\n".join(space.draft_lines()).contains("pas dans le catalogue"), false, "une règle du catalogue n'est pas signalée")
	await space.say("ok")
	assert_eq(bank.rule_id, "imparfait_2e_groupe")
	assert_eq(RuleCatalog.templates_of("imparfait_2e_groupe"), PackedStringArray(["wet_letter"]))
	assert_eq(DirAccess.dir_exists_absolute(space.rules_dir), false, "rien à enregistrer : la règle est du jeu")


func test_ok_without_a_draft_is_just_a_message() -> void:
	_open([_reply("Dis-moi les mots.")])
	await space.say("ok")
	assert_eq(llm_stub.sent.size(), 1)
	assert_eq(space.chat_state, ParentSpace.ChatState.IDLE)
	assert_eq(bank.words.size(), 0)


func test_the_ways_to_say_ok() -> void:
	for yes: String in ["ok", "OK", "Ok !", " oui ", "c'est bon.", "d'accord"]:
		assert_true(ParentSpace.is_ok(yes), yes)
	for no: String in ["pas ok", "ok mais pas oiseau", "chapeau", ""]:
		assert_false(ParentSpace.is_ok(no), no)


func test_the_entry_page_offers_the_conversation_beside_the_typed_list() -> void:
	var found: Array[String] = []
	for button: Node in space.find_children("*", "Button", true, false):
		found.append((button as Button).text)
	assert_true(found.has("Parler à l'assistant"))
	assert_true(found.has("Préparer"), "la liste à taper reste là")
