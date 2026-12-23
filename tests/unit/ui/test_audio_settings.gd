extends GutTest
## #64 : le parent règle le volume de la musique et celui des effets, dans l'espace parent.

const SCENE: PackedScene = preload("res://scenes/parent/audio_settings.tscn")
const SOUND := preload("res://scripts/core/sound.gd")

var sound: Node
var panel: AudioSettings


func before_each() -> void:
	sound = SOUND.new()
	sound.autoload_assets = false
	sound.game_state = autofree(Node.new())  # sans sauvegarde : seuls les volumes comptent ici
	add_child_autofree(sound)
	panel = SCENE.instantiate() as AudioSettings
	panel.sound = sound
	add_child_autofree(panel)


func test_two_sliders_start_at_the_current_volumes() -> void:
	assert_almost_eq(panel.music_slider.value, sound.music_volume, 0.001)
	assert_almost_eq(panel.sfx_slider.value, sound.sfx_volume, 0.001)


func test_each_slider_sets_its_own_volume() -> void:
	panel.music_slider.value = 0.25
	assert_almost_eq(sound.music_volume, 0.25, 0.001, "le curseur de la musique règle la musique")
	panel.sfx_slider.value = 0.5
	assert_almost_eq(sound.sfx_volume, 0.5, 0.001, "le curseur des effets règle les effets")
	assert_almost_eq(sound.music_volume, 0.25, 0.001, "sans toucher à l'autre")


func test_letting_go_of_the_effects_slider_plays_a_sample() -> void:
	panel.sfx_slider.drag_ended.emit(true)
	assert_eq(sound.played, [&"right"] as Array[StringName], "un effet pour juger le volume")


func test_both_titles_can_be_read_aloud() -> void:
	var titles: Array[String] = []
	for label: Node in panel.get_children():
		if label is WordLabel:
			titles.append((label as WordLabel).read_text())
	assert_eq(titles, [AudioSettings.MUSIC_TITLE, AudioSettings.SFX_TITLE] as Array[String])
