extends Control
## Aperçu d'une livraison telle qu'en tournée (#158, #259) : le village (`test_village.tscn`, filtre
## aquarelle compris), le lieu de `building` posé là où la tournée le pose (`PlaceSets.ORIGIN`), la caméra
## du village sur son plan, un vrai exercice (sa démo) dans le cadre du lieu, comme `round.gd` l'y pose, et
## l'habitant de la maison peint sur sa carte, à gauche du cadre, à la place que lui donne la tournée (#260).
## L'outil `capture` rend toutes les scènes de `scenes/` : chaque aperçu donne la capture d'un lieu.

const VILLAGE: PackedScene = preload("res://scenes/world/test_village.tscn")
const CARD: PackedScene = preload("res://scenes/ui/inhabitant_card.tscn")

## Le bâtiment livré (`HouseA`…), qui donne son lieu (`PlaceSets.BY_BUILDING`).
@export var building: String = "HouseA"
@export var exercise_scene: PackedScene
## Vrai pour la lettre dictée : sa page prend l'écran sur le fond papier, comme en tournée.
@export var letter_page: bool = false

var place: PlaceSet = null
var camera: GuidedCamera = null
var host: Control = null
var exercise: Exercise = null
var card: InhabitantCard = null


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
	if letter_page:
		var paper := ColorRect.new()
		paper.color = Color(Palette.PAPER, Palette.EXERCISE_VEIL_ALPHA)
		paper.set_anchors_preset(Control.PRESET_FULL_RECT)
		paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(paper)
	host = Control.new()
	host.name = "ExerciseHost"
	host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(host)
	exercise = exercise_scene.instantiate() as Exercise
	var frame: Rect2 = ExerciseFrame.LETTER_PAGE if letter_page else exercise.frame_in(place)
	ExerciseFrame.anchor_to(host, frame)
	host.add_child(exercise)
	ExerciseFrame.fit_layers(exercise, frame)
	card = CARD.instantiate() as InhabitantCard
	layer.add_child(card)
	if exercise.performs_in(place):
		_start_demo.call_deferred()
		return
	var characters: Dictionary = ContextPicker.load_characters()
	card.show_inhabitant(characters.get(ContextPicker.character_of(building, characters), {}))
	_start_demo.call_deferred()


func _start_demo() -> void:
	exercise.call(&"_start_demo")
	if not letter_page:
		ExerciseFrame.fit_page(exercise, host)
