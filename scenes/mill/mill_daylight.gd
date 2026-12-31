class_name MillDaylight
extends Node

const MORNING: Dictionary = {
	"height": -30.0, "heading": 38.0, "sun": Color(1.0, 0.93, 0.8), "strength": 1.3,
	"shade": Color(0.56, 0.55, 0.77), "haze": Color(0.93, 0.93, 0.9), "sky": Color(1.0, 1.0, 1.0), "words": Color(1.0, 1.0, 1.0),
}
const EVENING: Dictionary = {
	"height": -18.0, "heading": 58.0, "sun": Color(1.0, 0.76, 0.5), "strength": 1.45,
	"shade": Color(0.6, 0.5, 0.74), "haze": Color(1.0, 0.84, 0.68), "sky": Color(1.0, 0.86, 0.72), "words": Color(1.0, 0.94, 0.8),
}
const AFTERNOON: float = 0.45
const WORDS: Array[String] = ["word_1", "word_2", "word_3", "word_4", "word_5", "word_6"]
const HOURS_PER_SECOND: float = 0.02

var story: MillStory
var hour: float = 0.0

var _sun: DirectionalLight3D
var _environment: Environment


func _init(mill_story: MillStory, sun: DirectionalLight3D, environment: Environment) -> void:
	name = "Daylight"
	story = mill_story
	_sun = sun
	_environment = environment
	hour = hour_of_the_story()


func _process(delta: float) -> void:
	hour = move_toward(hour, hour_of_the_story(), HOURS_PER_SECOND * delta)
	_shine()


func _exit_tree() -> void:
	RenderingServer.global_shader_parameter_set(WorldText.DAYLIGHT, MORNING["words"])


func hour_of_the_story() -> float:
	if story.has(&"last_word"):
		return 1.0
	var found: int = WORDS.filter(func(word: String) -> bool: return word in story.already_read).size()
	return AFTERNOON * found / WORDS.size()


func _shine() -> void:
	_sun.rotation_degrees = Vector3(_between("height"), _between("heading"), 0.0)
	_sun.light_color = _between("sun")
	_sun.light_energy = _between("strength")
	_environment.ambient_light_color = _between("shade")
	_environment.fog_light_color = _between("haze")
	RenderingServer.global_shader_parameter_set(WorldText.DAYLIGHT, _between("words"))
	(_environment.sky.sky_material as ShaderMaterial).set_shader_parameter(&"daylight", _between("sky"))


func _between(what: String) -> Variant:
	return lerp(MORNING[what], EVENING[what], smoothstep(0.0, 1.0, hour))
