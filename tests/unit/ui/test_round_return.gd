extends GutTest
## P1-14 : le retour au bureau est une récompense. Le tampon se pose avec un petit carillon, la
## récompense est montrée en grand sur une étiquette nette et lue à voix haute.

const SCENE: PackedScene = preload("res://scenes/ui/round_return.tscn")

var screen: RoundReturn
var spoken: Array[String] = []


func before_each() -> void:
	spoken.clear()
	screen = SCENE.instantiate() as RoundReturn
	screen.speaker = func(text: String) -> void: spoken.append(text)
	add_child_autofree(screen)
	await wait_process_frames(1)


func _lines() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/round.json"))["lines"]


func _make_summary(reward: Dictionary, stamps: int = 1) -> Dictionary:
	return {"stamps": stamps, "reward": reward, "errors": 0}


func test_the_reward_is_shown_big_with_its_name_and_read_aloud() -> void:
	var reward: Dictionary = {"id": "timbre_moulin", "kind": "stamp", "text": "un timbre du moulin"}
	screen.open(_make_summary(reward), _lines())
	assert_eq(screen.reward_name_text(), "Un timbre du moulin", "son nom sur une étiquette")
	var name_label: WordLabel = screen.get_node("%RewardName") as WordLabel
	assert_eq(name_label.get_node("Text").get_theme_font_size(&"font_size"), RoundReturn.REWARD_NAME_FONT_SIZE, "en grand")
	assert_gt(RoundReturn.REWARD_NAME_FONT_SIZE, 48, "plus grand que les autres étiquettes")
	assert_true(name_label.is_in_group(WordLabel.TARGET_GROUP), "le bouton de lecture la lit")
	assert_eq(spoken.size(), 1)
	assert_string_contains(spoken[0], "un timbre du moulin")
	var icon: Panel = screen.get_node("%Icon") as Panel
	assert_gte(icon.custom_minimum_size.x, 100.0, "une grande icône")


func test_each_kind_of_reward_has_its_own_color() -> void:
	var colors: Dictionary = {}
	for kind: String in ["stamp", "decoration", "bike_part"]:
		screen.open(_make_summary({"id": kind, "kind": kind, "text": "un objet"}), _lines())
		var style: StyleBoxFlat = (screen.get_node("%Icon") as Panel).get_theme_stylebox(&"panel") as StyleBoxFlat
		colors[style.bg_color] = true
	assert_eq(colors.size(), 3)


func test_the_stamp_lands_with_a_happy_sound() -> void:
	screen.open(_make_summary({"id": "a", "kind": "stamp", "text": "un timbre"}), _lines())
	assert_eq(screen.chimes_played, 0, "pas de son avant que le tampon se pose")
	watch_signals(screen)
	await wait_seconds(1.0)
	assert_signal_emit_count(screen, "stamp_landed", 1)
	assert_eq(screen.chimes_played, 1, "le carillon joue une fois")
	var stream: AudioStreamWAV = Chime.make()
	assert_gt(stream.data.size(), 1000, "un vrai son")
	assert_gt(stream.get_length(), 0.3)


func test_the_chime_is_a_soft_rising_sound() -> void:
	var stream: AudioStreamWAV = Chime.make()
	var peak: int = 0
	for i: int in range(0, stream.data.size() - 1, 2):
		peak = maxi(peak, absi(stream.data.decode_s16(i)))
	assert_gt(peak, 3000, "audible")
	assert_lt(peak, 32000, "jamais saturé ni agressif")
	assert_eq(Chime.NOTES_HZ, [523.25, 659.25, 783.99] as Array[float], "do, mi, sol : une montée joyeuse")


func test_no_reward_shows_no_reward_box() -> void:
	screen.open(_make_summary({}), _lines())
	assert_eq(screen.reward_name_text(), "")
	assert_false((screen.get_node("%Reward") as Control).visible)
