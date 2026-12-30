extends Control
## Aperçu d'une livraison telle qu'en tournée (#158, #259) : le village (`test_village.tscn`, filtre
## aquarelle compris), la caméra du village sur le pas de porte de `building`, un vrai exercice (sa démo) dans son cadre, comme `round.gd` l'y pose, et
## l'habitant de la maison et le facteur debout devant la porte, à gauche du cadre, comme en tournée (#260).
## L'outil `capture` rend toutes les scènes de `scenes/` : chaque aperçu donne la capture d'un lieu.

const VILLAGE: PackedScene = preload("res://scenes/world/test_village.tscn")
const CARD: PackedScene = preload("res://scenes/ui/inhabitant_card.tscn")

@export var building: String = "HouseA"
@export var exercise_scene: PackedScene
## Vrai pour la lettre dictée : sa page prend l'écran sur le fond papier, comme en tournée.
@export var letter_page: bool = false

var doorstep: Doorstep = null
var camera: GuidedCamera = null
var host: Control = null
var exercise: Exercise = null
var card: InhabitantCard = null


func _ready() -> void:
	var village: Control = VILLAGE.instantiate() as Control
	add_child(village)
	var world: Node3D = village.get_node("WorldView/World/PostOfficeSquare") as Node3D
	doorstep = Doorstep.of(world.find_child(building, true, false) as Building)
	world.add_child(doorstep)
	camera = world.get_node("Camera") as GuidedCamera
	camera.enter_set(doorstep.shot(), Doorstep.FOV)
	camera.global_transform = doorstep.shot()
	camera.fov = Doorstep.FOV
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
	var frame: Rect2 = ExerciseFrame.LETTER_PAGE if letter_page else exercise.frame()
	ExerciseFrame.anchor_to(host, frame)
	host.add_child(exercise)
	ExerciseFrame.fit_layers(exercise, frame)
	var characters: Dictionary = ContextPicker.load_characters()
	var who: Dictionary = characters[ContextPicker.character_of(building, characters)]
	doorstep.welcome(PaintedCharacter.named(InhabitantLook.model(who), RoundScene.INHABITANT_HEIGHT), world.get_node("Postman") as Postman)
	doorstep.become_a_stage(exercise.performs_on(doorstep))
	card = CARD.instantiate() as InhabitantCard
	layer.add_child(card)
	if letter_page:
		card.show_inhabitant(who)
	_start_demo.call_deferred()


func _start_demo() -> void:
	exercise.call(&"_start_demo")
	if not letter_page:
		ExerciseFrame.fit_page(exercise, host)
