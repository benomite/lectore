class_name AudioSettings
extends VBoxContainer
## Réglage du son dans l'espace parent (docs/06 « Réglages ») : le volume de la musique et celui
## des effets (effets et ambiances). Chaque changement est appliqué tout de suite par l'autoload
## Sound, qui le fait garder par GameState ; lâcher le curseur des effets en joue un, pour juger.

const WORD_LABEL: PackedScene = preload("res://scenes/ui/word_label.tscn")
const MUSIC_TITLE: String = "Volume de la musique"
const SFX_TITLE: String = "Volume des effets"
const STEP: float = 0.05

## L'autoload Sound (injectable pour les tests).
var sound: Node = null

var music_slider: HSlider
var sfx_slider: HSlider


func _ready() -> void:
	if sound == null:
		sound = get_node_or_null(^"/root/Sound")
	add_theme_constant_override("separation", 16)
	music_slider = _add_row(MUSIC_TITLE, _volume(&"music_volume", AudioMix.DEFAULT_MUSIC))
	sfx_slider = _add_row(SFX_TITLE, _volume(&"sfx_volume", AudioMix.DEFAULT_SFX))
	music_slider.value_changed.connect(_on_music_changed)
	sfx_slider.value_changed.connect(_on_sfx_changed)
	sfx_slider.drag_ended.connect(_on_sfx_released)


func _add_row(title: String, value: float) -> HSlider:
	var label: WordLabel = WORD_LABEL.instantiate() as WordLabel
	label.text = title  # lisible à voix haute comme tout texte du jeu
	add_child(label)
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = STEP
	slider.value = value
	slider.custom_minimum_size = Vector2(480.0, 48.0)
	add_child(slider)
	return slider


func _volume(property: StringName, fallback: float) -> float:
	return AudioMix.sanitize(sound.get(property), fallback) if sound != null else fallback


func _on_music_changed(value: float) -> void:
	if sound != null:
		sound.call(&"set_music_volume", value)


func _on_sfx_changed(value: float) -> void:
	if sound != null:
		sound.call(&"set_sfx_volume", value)


func _on_sfx_released(_value_changed: bool) -> void:
	if sound != null:
		sound.call(&"play_sfx", &"right")
