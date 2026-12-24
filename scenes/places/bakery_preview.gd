extends Node3D
## Aperçu de la boulangerie pendant un exercice (#158) : ce que voit l'enfant chez Mme Farine.
## `bakery.tscn` seule n'a pas de caméra ; cette scène la pose sur `Shot` (même `fov`) et ancre un
## vrai exercice (`parcel_count`) dans `exercise_frame`, comme `round.gd` le fait en jeu. L'outil
## `capture` rend toutes les scènes de `scenes/` : celle-ci donne la capture sous `docs/captures/158/`.

const BAKERY: PackedScene = preload("res://scenes/places/bakery.tscn")
const EXERCISE: PackedScene = preload("res://scenes/exercises/parcel_count/parcel_count.tscn")

var bakery: PlaceSet = null
var camera: Camera3D = null
var host: Control = null
var exercise: Node = null
var screen: Control = null


func _ready() -> void:
	bakery = BAKERY.instantiate() as PlaceSet
	add_child(bakery)
	camera = Camera3D.new()
	camera.name = "Camera"
	add_child(camera)
	camera.global_transform = bakery.shot()
	camera.fov = bakery.fov
	camera.current = true
	var layer := CanvasLayer.new()
	layer.name = "Hud"
	layer.layer = 10
	add_child(layer)
	host = Control.new()
	host.name = "ExerciseHost"
	host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.set_anchors_preset(Control.PRESET_FULL_RECT)
	var frame: Rect2 = bakery.exercise_frame
	host.anchor_left = frame.position.x
	host.anchor_top = frame.position.y
	host.anchor_right = frame.end.x
	host.anchor_bottom = frame.end.y
	layer.add_child(host)
	exercise = EXERCISE.instantiate()
	add_child(exercise)
	# L'interface de l'exercice vit dans un `CanvasLayer` : on pose son écran dans le cadre.
	screen = exercise.get_node("UI/Screen") as Control
	screen.reparent(host, false)
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	exercise.call_deferred("_start_demo")
