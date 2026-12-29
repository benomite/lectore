extends "res://scenes/exercises/acted_sentence.gd"

const PAINTED_BEFORE_STEP: PackedFloat32Array = [0.0, 0.3, 0.6]

var creature: RiddleCreature = null


func _actor() -> PaintedPuppet:
	creature = RiddleCreature.new()
	return creature


func _question(seed: int) -> Dictionary:
	return Riddle.build(_item, seed)


func _what_to_read() -> String:
	return "%s %s" % [_item["clue"], question["prompt"]]


func _act_the_question() -> void:
	if creature != null:
		creature.hide_in_ink(_item["creature"], PAINTED_BEFORE_STEP[_item["step"]])


func _act_the_mistake() -> void:
	if not Riddle.is_guess(_item):
		return
	_write_the_sentence(_chosen)
	if creature != null:
		creature.appear_by_mistake(_item["painting_of"][_chosen])


func _act_the_answer() -> void:
	_act_the_question()


func _act_with_joy() -> void:
	if creature == null:
		return
	if Riddle.is_guess(_item):
		creature.appear_with_joy()
	else:
		creature.let_the_paint_climb(PAINTED_BEFORE_STEP[_item["step"] + 1])


func _items_of(rule: Dictionary) -> Array[Dictionary]:
	return Riddle.items_from_rule(rule)


func _template_id() -> String:
	return Riddle.TEMPLATE
