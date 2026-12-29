class_name RiddleCreature
extends PaintedPuppet

const PAINTING_PATH: String = "res://assets/art/devinettes/%s_v1.png"
const HIDDEN: float = 0.0
const WHOLE: float = 1.0
const PAINT_CLIMB_SECONDS: float = 1.1

var creature: String = ""
var painted: float = HIDDEN


func hide_in_ink(who: String, painted_share: float) -> void:
	_show(who, painted_share)


func appear_by_mistake(who: String) -> void:
	_show(who, WHOLE)
	_paint_burst.restart()


func let_the_paint_climb(share: float) -> void:
	_restart_tween()
	_card.scale = Vector3.ONE
	_climb_to(share)


func appear_with_joy() -> void:
	let_the_paint_climb(WHOLE)
	_paint_burst.restart()
	_hop_with_joy()


func _show(who: String, painted_share: float) -> void:
	if who == creature and painted == painted_share:
		return
	creature = who
	painted = painted_share
	_pop_into(load(PAINTING_PATH % who) as Texture2D)


func _painted_card(painting: Texture2D) -> QuadMesh:
	var card: QuadMesh = super(painting)
	(card.material as ShaderMaterial).set_shader_parameter(&"painted_share", painted)
	return card


func _climb_to(share: float) -> void:
	painted = share
	_tween.tween_property(_card.mesh, "material:shader_parameter/painted_share", share, PAINT_CLIMB_SECONDS).set_trans(Tween.TRANS_SINE)
