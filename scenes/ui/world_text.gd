class_name WorldText
extends Node3D
## Texte « dans le monde » (enseigne, panneau). Pas de Label3D : le nœud projette sa position
## à l'écran et affiche un WordLabel dans la couche UI (groupe `world_text_layer`), donc au-dessus
## du post-traitement aquarelle (docs/04, invariant n°3). Avec `board`, la feuille tient sur la planche,
## à la taille de la perspective, et s'efface dès que le facteur, un mur ou un arbre passe devant.

const LAYER_GROUP: StringName = &"world_text_layer"
const WORD_LABEL: PackedScene = preload("res://scenes/ui/word_label.tscn")
const LOOK_ACROSS: Array[float] = [-0.45, 0.0, 0.45]
const LARGEST_SCALE: float = 1.0
const SEEN_FROM_THE_SIDE: float = 0.4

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

@export var board: Vector2 = Vector2.ZERO

var aimable: bool = true:
	set(value):
		aimable = value
		if _label != null and value != _label.is_in_group(WordLabel.TARGET_GROUP):
			if value:
				_label.add_to_group(WordLabel.TARGET_GROUP)
			else:
				_label.remove_from_group(WordLabel.TARGET_GROUP)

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
	_label.visible = camera != null and is_visible_in_tree() and not camera.is_position_behind(global_position) and _is_in_sight_of(camera)
	if _label.visible:
		# Le SubViewport 3D et la couche UI peuvent avoir des tailles différentes : on passe par le ratio.
		var ratio: Vector2 = _layer.size / Vector2(get_viewport().get_visible_rect().size)
		_label.scale = Vector2.ONE * _scale_on_board(camera, ratio)
		_label.position = (camera.unproject_position(global_position) * ratio - _label.size * _label.scale / 2.0).round()


func _scale_on_board(camera: Camera3D, ratio: Vector2) -> float:
	if board == Vector2.ZERO:
		return 1.0
	var here: Vector2 = camera.unproject_position(global_position)
	var along_board: float = here.distance_to(camera.unproject_position(global_position + global_basis.x.normalized())) * ratio.x
	var up_board: float = here.distance_to(camera.unproject_position(global_position + camera.global_basis.y)) * ratio.y
	var room: Vector2 = board * Vector2(along_board, up_board) / _label.size
	return minf(LARGEST_SCALE, minf(room.x, room.y))


func _is_in_sight_of(camera: Camera3D) -> bool:
	if board == Vector2.ZERO:
		return true
	if absf(camera.global_position.direction_to(global_position).dot(global_basis.z.normalized())) < SEEN_FROM_THE_SIDE:
		return false
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	for across: float in LOOK_ACROSS:
		var from: Vector3 = global_transform * Vector3(board.x * across, 0.0, 0.0)
		var look: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, camera.global_position, Solids.WALLS | Solids.POSTMAN | Solids.FOLIAGE)
		if not space.intersect_ray(look).is_empty():
			return false
	return true
