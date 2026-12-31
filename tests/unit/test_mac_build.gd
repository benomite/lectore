extends GutTest
## #246 : le build Mac du workflow « Playtest build » s'ouvre d'un double clic sur l'écran titre.
## L'application est universelle (Intel et Apple Silicon) et signée ad hoc (sans signature, un Mac
## Apple Silicon refuse de la lancer) ; le workflow exporte et publie le fichier que le preset écrit ;
## aucun secret n'y entre ; le jeu démarre sur Main, qui ouvre l'écran titre.

const PRESETS_PATH: String = "res://export_presets.cfg"
const WORKFLOW_PATH: String = "res://.github/workflows/playtest-build.yml"
const EXPORT_SCRIPT_PATH: String = "res://tools/export.sh"
const MAC_BUILD: String = "build/mac/Lectore.zip"
const BUILT_IN_AD_HOC_SIGNATURE: int = 1

var presets := ConfigFile.new()
var mac: String = ""


func before_each() -> void:
	assert_eq(presets.load(PRESETS_PATH), OK)
	mac = ""
	for section: String in presets.get_sections():
		if presets.get_value(section, "platform", "") == "macOS":
			mac = section


func test_the_mac_preset_writes_a_universal_ad_hoc_signed_app_where_the_workflow_takes_it() -> void:
	assert_ne(mac, "", "un preset macOS")
	assert_eq(presets.get_value(mac, "export_path"), MAC_BUILD)
	assert_eq(presets.get_value(mac + ".options", "binary_format/architecture"), "universal")
	assert_eq(presets.get_value(mac + ".options", "codesign/codesign"), BUILT_IN_AD_HOC_SIGNATURE)
	assert_ne(str(presets.get_value(mac + ".options", "application/bundle_identifier", "")), "")
	var workflow: String = FileAccess.get_file_as_string(WORKFLOW_PATH)
	assert_string_contains(workflow, "workflow_dispatch")
	assert_string_contains(workflow, "bash tools/export.sh mac")
	assert_string_contains(workflow, "path: " + MAC_BUILD)
	assert_string_contains(FileAccess.get_file_as_string(EXPORT_SCRIPT_PATH), "export_one macOS " + MAC_BUILD)


func test_no_secret_and_no_development_file_enters_the_mac_build() -> void:
	var excluded: PackedStringArray = str(presets.get_value(mac, "exclude_filter", "")).split(", ")
	for pattern: String in ["*.key", ".env*", "tests/*", "tools/*", ".github/*", "assets/_inbox/*"]:
		assert_true(excluded.has(pattern), "« %s » reste hors du build" % pattern)


func test_the_game_opens_on_main_which_shows_the_title_screen() -> void:
	assert_eq(ProjectSettings.get_setting("application/run/main_scene"), "res://scenes/main/main.tscn")
	var main: Main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate() as Main
	main.autostart_round = false
	add_child_autofree(main)
	await wait_until(main.title().mill_button().has_focus, 5.0)
	assert_true(main.title().visible, "l'écran titre")
	assert_true(main.title().mill_button().has_focus(), "« Le moulin » a le focus")
	assert_false(main.is_playing(), "aucune tournée ne part seule")
