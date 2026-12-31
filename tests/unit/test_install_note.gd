extends GutTest
## #246 : la note du parent (docs/10) tient sur une page et nomme ce que le jeu attend vraiment :
## l'artefact du workflow, les fichiers de clés que le jeu lit, les boutons tels qu'ils s'affichent.
## Un bouton renommé ou une clé déplacée fait rougir ce test : corriger la note avec.

const NOTE_PATH: String = "res://docs/10-installer-a-la-maison.md"
const WORKFLOW_PATH: String = "res://.github/workflows/playtest-build.yml"
const MAX_LINES: int = 60

var note: String = ""


func before_each() -> void:
	note = FileAccess.get_file_as_string(NOTE_PATH)


func _says(text: String) -> void:
	assert_string_contains(note, text)


func test_the_note_fits_on_one_page() -> void:
	assert_ne(note, "")
	assert_lt(note.split("\n").size(), MAX_LINES)


func test_the_note_names_the_mac_build_the_workflow_publishes() -> void:
	_says("Playtest build")
	_says("Lectore-mac")
	assert_string_contains(FileAccess.get_file_as_string(WORKFLOW_PATH), "name: Lectore-mac")


func test_the_note_names_the_key_files_the_game_reads() -> void:
	var home: Dictionary = {"HOME": "~"}
	_says(VoiceGenerator.KEY_FILE)
	_says(LlmConfig.settings_path(home))
	_says(LlmConfig.key_file_path(home))


func test_the_note_names_the_buttons_as_the_game_shows_them() -> void:
	var lines: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TitleScreen.LINES_PATH))["lines"]
	_says(str(lines["title_parent"]))
	_says(str(lines["title_village"]))
	_says(str(RuleCatalog.load_rule("etre_avoir_present")["title"]))
	var parent_space: String = FileAccess.get_file_as_string("res://scenes/parent/parent_space.gd")
	for button: String in ["Ouvrir", "Parler à l'assistant", "Envoyer", "C'est bon (ok)", "Liste à taper", "Préparer", "Valider"]:
		assert_string_contains(parent_space, '_button("%s"' % button)
		_says(button)
