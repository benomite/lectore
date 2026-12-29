class_name LivingFigure
extends PaintedPuppet

const PAINTING_PATH: String = "res://assets/art/phrases/%s_%s_v1.png"
const ALONE: String = "seul"
const PAINTED_VERBS: Dictionary = {"avoir": "avoir", "être": "etre"}

var figure: String = ""
var shown: String = ""


func stand_alone(who: String) -> void:
	if who == figure and shown == ALONE:
		return
	figure = who
	_change_to(ALONE)


func become(verb: String) -> void:
	_change_to(PAINTED_VERBS[verb])
	_paint_burst.restart()


func become_with_joy(verb: String) -> void:
	become(verb)
	_hop_with_joy()


func _change_to(state: String) -> void:
	shown = state
	_pop_into(load(PAINTING_PATH % [figure, state]) as Texture2D)
