class_name RiddleCreature
extends PaintedPuppet

const PAINTING_PATH: String = "res://assets/art/devinettes/%s_v1.png"

var creature: String = ""
var painted: float = IN_INK


func hide_in_ink(who: String, painted_share: float) -> void:
	_show(who, painted_share)


func appear_by_mistake(who: String) -> void:
	_show(who, WHOLE)
	_paint_burst.restart()


func let_the_paint_climb(share: float) -> void:
	_restart_tween()
	painted = share
	_let_the_paint_climb_to(share)


func appear_with_joy() -> void:
	let_the_paint_climb(WHOLE)
	_paint_burst.restart()
	_hop_with_joy()


func _show(who: String, painted_share: float) -> void:
	if who == creature and painted == painted_share:
		return
	creature = who
	painted = painted_share
	_paint(load(PAINTING_PATH % who) as Texture2D, painted_share)
