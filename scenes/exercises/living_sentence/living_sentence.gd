extends "res://scenes/exercises/acted_sentence.gd"

var figure: LivingFigure = null


func _actor() -> PaintedPuppet:
	figure = LivingFigure.new()
	return figure


func _question(seed: int) -> Dictionary:
	var asked: Dictionary = LivingSentence.build(_item, seed)
	asked["prompt"] = _item["clue"]
	return asked


func _act_the_question() -> void:
	if figure != null:
		figure.stand_alone(_item["figure"])


func _act_the_mistake() -> void:
	_write_the_sentence(_chosen)
	if figure != null:
		figure.become(LivingSentence.verb_of(_item, _chosen))


func _act_the_answer() -> void:
	if figure != null:
		figure.become(_item["infinitive"])


func _act_with_joy() -> void:
	if figure != null:
		figure.become_with_joy(_item["infinitive"])


func _items_of(rule: Dictionary) -> Array[Dictionary]:
	return LivingSentence.items_from_rule(rule)


func _template_id() -> String:
	return LivingSentence.TEMPLATE
