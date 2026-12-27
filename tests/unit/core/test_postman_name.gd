extends GutTest
## #302 : le prénom de l'enfant est tapé par le parent ; aucune donnée du dépôt ne l'écrit, les
## répliques portent `{prenom}` et se lisent naturellement sans prénom (« le facteur »).

const GAME_STATE := preload("res://scripts/core/game_state.gd")

var save_dir: String = ""


func before_each() -> void:
	PostmanName.first_name = ""
	save_dir = ProjectSettings.globalize_path("res://.godot/test_saves/postman_%d" % Time.get_ticks_usec())


func after_each() -> void:
	PostmanName.first_name = ""
	DirAccess.remove_absolute(save_dir.path_join("profile.json"))
	DirAccess.remove_absolute(save_dir)


func test_without_a_name_the_placeholder_reads_le_facteur() -> void:
	assert_eq(PostmanName.fill("Salut {prenom} !"), "Salut le facteur !")
	assert_eq(PostmanName.fill("Léon et {prenom} ___ un seau."), "Léon et le facteur ___ un seau.")


func test_at_the_start_of_a_sentence_the_fallback_has_a_capital() -> void:
	assert_eq(PostmanName.fill("{prenom}, un colis pour moi ?"), "Le facteur, un colis pour moi ?")
	assert_eq(PostmanName.fill("Tout est trié ! {prenom} part en tournée."), "Tout est trié ! Le facteur part en tournée.")


func test_with_a_name_the_placeholder_becomes_the_name() -> void:
	PostmanName.first_name = "  Mina "
	assert_eq(PostmanName.fill("{prenom}, un colis pour moi ?"), "Mina, un colis pour moi ?")
	assert_eq(PostmanName.fill("Léon et {prenom} ___ un seau."), "Léon et Mina ___ un seau.")


func test_fill_data_reaches_strings_inside_lists_and_dictionaries() -> void:
	PostmanName.first_name = "Mina"
	var filled: Dictionary = PostmanName.fill_data({"lines": {"success": ["Super {prenom} !"]}, "id": "x"})
	assert_eq(filled, {"lines": {"success": ["Super Mina !"]}, "id": "x"})


func test_the_inhabitants_greet_the_postman_by_the_name_set_by_the_parent() -> void:
	PostmanName.first_name = "Mina"
	var greetings: Array[String] = []
	for context: Dictionary in ContextPicker.load_contexts():
		greetings.append(str((context["lines"] as Dictionary).get("greeting", "")))
	assert_true(greetings.any(func(line: String) -> bool: return line.contains("Mina")))
	assert_false(greetings.any(func(line: String) -> bool: return line.contains("{prenom}")))
	var leon: Dictionary = ContextPicker.load_characters()["leon_pecheur"]
	assert_string_contains(str((leon["speech"] as Dictionary)["greeting"]), "Mina")


func test_without_a_name_the_inhabitants_say_le_facteur() -> void:
	var leon: Dictionary = ContextPicker.load_characters()["leon_pecheur"]
	assert_eq((leon["speech"] as Dictionary)["greeting"], "Bonjour le facteur ! Moi, c'est Léon, le pêcheur.")


func test_the_missing_word_sentences_name_the_postman_with_the_name_or_le_facteur() -> void:
	var rule: Dictionary = RuleCatalog.load_rule("etre_avoir_present")
	var without: Array = MissingWord.items_from_rule(rule).map(func(item: Dictionary) -> String: return item["text"])
	assert_true(without.has("Le facteur ___ un vélo rouge."))
	PostmanName.first_name = "Mina"
	var with_name: Array = MissingWord.items_from_rule(rule).map(func(item: Dictionary) -> String: return item["text"])
	assert_true(with_name.has("Mina ___ un vélo rouge."))


func test_a_sentence_keeps_its_id_whatever_the_name() -> void:
	var rule: Dictionary = RuleCatalog.load_rule("etre_avoir_present")
	var ids_without: Array = MissingWord.items_from_rule(rule).map(func(item: Dictionary) -> String: return item["id"])
	PostmanName.first_name = "Mina"
	var ids_with: Array = MissingWord.items_from_rule(rule).map(func(item: Dictionary) -> String: return item["id"])
	assert_eq(ids_with, ids_without)


func test_the_voice_clips_to_prepare_use_the_name() -> void:
	PostmanName.first_name = "Mina"
	var clips: PackedStringArray = RoundTexts.round_texts({"words": []})
	assert_true(clips.has("Mina a un vélo rouge"))
	assert_false(clips.has("Le facteur a un vélo rouge"))


func test_the_name_is_kept_for_the_next_launch() -> void:
	var state: Node = autofree(GAME_STATE.new())
	state.save_dir = save_dir
	state.set_first_name("  Mina ")
	assert_eq(PostmanName.first_name, "Mina")
	PostmanName.first_name = ""
	var next_launch: Node = autofree(GAME_STATE.new())
	next_launch.save_dir = save_dir
	next_launch.load_all()
	assert_eq(next_launch.first_name, "Mina")
	assert_eq(PostmanName.first_name, "Mina")


func test_a_new_game_has_no_name_and_the_sort_mail_line_says_le_facteur() -> void:
	var state: Node = autofree(GAME_STATE.new())
	state.save_dir = save_dir
	state.load_all()
	assert_eq(PostmanName.first_name, "")
	assert_eq(SortMail._load_lines(null)["done"], "Tout le courrier est trié ! Le facteur part en tournée.")


func test_the_sort_mail_line_names_the_child() -> void:
	PostmanName.first_name = "Mina"
	assert_eq(SortMail._load_lines(null)["done"], "Tout le courrier est trié ! Mina part en tournée.")
