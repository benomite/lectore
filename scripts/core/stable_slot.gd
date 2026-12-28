class_name StableSlot
extends Control
## La place d'un texte qui apparaît, change ou disparaît (une bulle, un indice, un modèle) : elle est
## réservée d'avance à sa hauteur d'une ligne et n'a pas de largeur propre. Le texte s'y recentre à
## sa taille ; qu'il s'affiche, se cache ou change, ce qui l'entoure ne bouge pas.

const LINE_HEIGHT: float = 96.0


## Met `content` dans un emplacement réservé, à la place qu'il occupait chez son parent.
static func wrap(content: Control, reserved_height: float = LINE_HEIGHT) -> StableSlot:
	var parent: Node = content.get_parent()
	var index: int = content.get_index()
	var scene_owner: Node = content.owner
	var slot := StableSlot.new()
	slot.custom_minimum_size = Vector2(0.0, reserved_height)
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.remove_child(content)
	parent.add_child(slot)
	parent.move_child(slot, index)
	slot.add_child(content)
	content.owner = scene_owner
	content.minimum_size_changed.connect(slot._centre_content)
	slot.resized.connect(slot._centre_content)
	slot._centre_content()
	return slot


func _centre_content() -> void:
	var content: Control = get_child(0) as Control
	content.reset_size()
	content.position = Vector2((size.x - content.size.x) / 2.0, 0.0)
