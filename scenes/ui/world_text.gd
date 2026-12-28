class_name WorldText
extends Node3D
## Texte « dans le monde » (enseigne, panneau). Pas de Label3D : le nœud projette sa position
## à l'écran et affiche un WordLabel dans la couche UI (groupe `world_text_layer`), donc au-dessus
## du post-traitement aquarelle (docs/04, invariant n°3).

const LAYER_GROUP: StringName = &"world_text_layer"
const WORD_LABEL: PackedScene = preload("res://scenes/ui/word_label.tscn")

@export var text: String = "":
	set(value):
		text = value
		if _label != null:
			_label.text = value

## Ce que le bouton de lecture dit quand ce n'est pas le texte affiché (« → Le Pain » se lit « Le Pain »).
@export var spoken_text: String = ""

## Taille du texte de l'étiquette ; 0 garde celle de WordLabel.
@export var font_size: int = 0

## Largeur de l'étiquette au-delà de laquelle le texte passe à la ligne ; 0 garde celle de WordLabel.
@export var max_width: float = 0.0

var _label: WordLabel
var _layer: Control


func _ready() -> void:
	_layer = get_tree().get_first_node_in_group(LAYER_GROUP) as Control
	if _layer == null:
		push_warning("WorldText : aucune couche UI dans le groupe %s" % LAYER_GROUP)
		return
	_label = WORD_LABEL.instantiate() as WordLabel
	_label.shape = PaperLabel.Shape.SIGN
	_label.text = text
	_label.spoken_text = spoken_text
	_label.world_anchored = true
	_label.max_width = max_width
	_layer.add_child(_label)
	if font_size > 0:
		_label.set_font_size(font_size)


func _exit_tree() -> void:
	if _label != null and is_instance_valid(_label):
		_label.queue_free()


func _process(_delta: float) -> void:
	if _label == null:
		return
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null or not is_visible_in_tree() or camera.is_position_behind(global_position):
		_label.visible = false
		return
	_label.visible = true
	# Le SubViewport 3D et la couche UI peuvent avoir des tailles différentes : on passe par le ratio.
	var ratio: Vector2 = _layer.size / Vector2(get_viewport().get_visible_rect().size)
	var screen: Vector2 = camera.unproject_position(global_position) * ratio
	_label.position = (screen - _label.size / 2.0).round()
