class_name StableSlot
extends Control
## La place de textes qui apparaissent, changent ou disparaissent à tour de rôle (une bulle, un indice,
## un modèle) : elle est réservée d'avance à une hauteur donnée et n'a pas de largeur propre. Chaque
## texte s'y recentre à sa taille ; qu'il s'affiche, se cache ou change, ce qui l'entoure ne bouge pas.

const LINE_HEIGHT: float = 96.0


## Met `contents` dans un seul emplacement réservé, à la place qu'occupait le premier chez son parent.
static func wrap(contents: Array[Control], reserved_height: float = LINE_HEIGHT) -> StableSlot:
	var parent: Node = contents[0].get_parent()
	var index: int = contents[0].get_index()
	var slot := StableSlot.new()
	slot.custom_minimum_size = Vector2(0.0, reserved_height)
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(slot)
	parent.move_child(slot, index)
	for content: Control in contents:
		var scene_owner: Node = content.owner
		content.get_parent().remove_child(content)
		slot.add_child(content)
		content.owner = scene_owner
		content.minimum_size_changed.connect(slot._centre_contents)
	slot.resized.connect(slot._centre_contents)
	slot._centre_contents()
	return slot


func _centre_contents() -> void:
	for child: Node in get_children():
		var content: Control = child as Control
		content.reset_size()
		content.position = Vector2((size.x - content.size.x) / 2.0, 0.0)
