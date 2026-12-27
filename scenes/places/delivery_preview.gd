extends Control
## Aperçu d'une livraison telle qu'en tournée (#158, #259) : le village (`test_village.tscn`, filtre
## aquarelle compris), le lieu de `building` posé là où la tournée le pose (`PlaceSets.ORIGIN`), la caméra
## du village sur son plan, et un vrai exercice (sa démo) dans le cadre du lieu, comme `round.gd` l'y pose.
## L'outil `capture` rend toutes les scènes de `scenes/` : chaque aperçu donne la capture d'un lieu.

const VILLAGE: PackedScene = preload("res://scenes/world/test_village.tscn")

## Le bâtiment livré (`HouseA`…), qui donne son lieu (`PlaceSets.BY_BUILDING`).
@export var building: String = "HouseA"
@export var exercise_scene: PackedScene

var place: PlaceSet = null
var camera: GuidedCamera = null
var host: Control = null
var exercise: Exercise = null


func _ready() -> void:
	var village: Control = VILLAGE.instantiate() as Control
	add_child(village)
	var world: Node3D = village.get_node("WorldView/World/PostOfficeSquare") as Node3D
	place = PlaceSets.scene_for(building).instantiate() as PlaceSet
	world.add_child(place)
	place.place_at(PlaceSets.ORIGIN)
	camera = world.get_node("Camera") as GuidedCamera
	camera.enter_set(place.shot(), place.fov)
	camera.global_transform = place.shot()
	camera.fov = place.fov
	var layer := CanvasLayer.new()
	layer.name = "Hud"
	layer.layer = 11
	add_child(layer)
	host = Control.new()
	host.name = "ExerciseHost"
	host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(host)
	ExerciseFrame.anchor_to(host, place.exercise_frame)
	exercise = exercise_scene.instantiate() as Exercise
	host.add_child(exercise)
	ExerciseFrame.fit_layers(exercise, place.exercise_frame)
	_start_demo.call_deferred()


func _start_demo() -> void:
	exercise.call(&"_start_demo")
	ExerciseFrame.fit_page(exercise, host)
