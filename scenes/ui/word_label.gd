class_name WordLabel
extends PanelContainer
## Mot net sur étiquette blanche (docs/03). Aucun matériau, aucun shader : il se dessine
## au-dessus du rendu aquarelle, jamais dedans (invariant n°3).

@export var text: String = "":
	set(value):
		text = value
		if is_node_ready():
			_label.text = value

@onready var _label: Label = $Text


func _ready() -> void:
	_label.text = text
	_label.add_theme_color_override("font_color", Palette.TEXT)
