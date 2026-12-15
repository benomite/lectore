extends Exercise
## Faux gabarit pour les tests : note chaque crochet joué, dans l'ordre.

var calls: PackedStringArray = []


func _on_start() -> void:
	calls.append("start")


func _react_to_error(item_id: String) -> void:
	calls.append("react:" + item_id)


func _reread(item_id: String) -> void:
	calls.append("reread:" + item_id)


func _give_hint(item_id: String, attempt: int) -> String:
	calls.append("hint:%s:%d" % [item_id, attempt])
	return "colored_syllables" if attempt == 1 else "first_letter"


func _retry(item_id: String) -> void:
	calls.append("retry:" + item_id)


func _show_answer(item_id: String) -> void:
	calls.append("show_answer:" + item_id)


func _ask_confirmation(item_id: String) -> void:
	calls.append("confirm?:" + item_id)


func _on_item_done(item_id: String) -> void:
	calls.append("done:" + item_id)
