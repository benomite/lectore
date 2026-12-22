class_name Main
extends Node
## La scène de lancement : l'écran titre, d'où l'on joue une tournée ou d'où le parent
## ouvre son espace (docs/06).

const TITLE: PackedScene = preload("res://scenes/main/title.tscn")
const ROUND: PackedScene = preload("res://scenes/main/round.tscn")
const PARENT_SPACE: PackedScene = preload("res://scenes/parent/parent_space.tscn")

var current: Node = null


func _ready() -> void:
	show_title()


func show_title() -> void:
	var title: TitleScreen = _switch_to(TITLE) as TitleScreen
	title.play_requested.connect(play)
	title.parent_requested.connect(open_parent_space)


func play() -> void:
	_switch_to(ROUND)


func open_parent_space() -> void:
	var space: ParentSpace = _switch_to(PARENT_SPACE) as ParentSpace
	space.closed.connect(show_title)


func _switch_to(scene: PackedScene) -> Node:
	if current != null:
		remove_child(current)
		current.queue_free()
	current = scene.instantiate()
	add_child(current)
	return current
