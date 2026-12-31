class_name BasketLift
extends Node3D

const WIDTH: float = 0.95
const DEPTH: float = 0.8
const SILL: float = 0.75
const OPENING: float = 0.95
const STOREY: float = MillStairs.RISE
const TOP: float = 2.85

var works: MillWorks
var story: MillStory
var is_upstairs: bool

var _basket: Node3D
var _last_word: Node3D


func _init(mill_works: MillWorks, mill_story: MillStory, upstairs: bool) -> void:
	works = mill_works
	story = mill_story
	is_upstairs = upstairs


func _ready() -> void:
	var planks: Joinery = Joinery.of(Joinery.WOOD, Joinery.OAK)
	var above: float = SILL + OPENING
	planks.board(Vector3(WIDTH, SILL, 0.05), Vector3(0.0, SILL * 0.5, DEPTH))
	planks.board(Vector3(WIDTH, TOP - above, 0.05), Vector3(0.0, (TOP + above) * 0.5, DEPTH))
	for side: float in [-0.5, 0.5]:
		planks.board(Vector3(0.06, TOP, DEPTH), Vector3(side * WIDTH, TOP * 0.5, DEPTH * 0.5))
	add_child(planks.built("Shaft"))
	add_child(Joinery.of(Joinery.WOOD, Joinery.DARK_OAK).board(Vector3(WIDTH + 0.16, 0.08, 0.14), Vector3(0.0, SILL, DEPTH + 0.03)) \
			.board(Vector3(WIDTH + 0.16, 0.08, 0.14), Vector3(0.0, above, DEPTH + 0.03)).board(Vector3(WIDTH - 0.04, OPENING, 0.02), Vector3(0.0, SILL + OPENING * 0.5, 0.03)).built("Frame"))
	_basket = Node3D.new()
	_basket.name = "Basket"
	var wicker: Joinery = Joinery.of(Joinery.WOOD, Color(1.12, 0.92, 0.6), 0.5)
	wicker.pole(Vector3(0.0, 0.0, 0.0), Vector3(0.0, 0.24, 0.0), 0.2, 0.28)
	for side: float in [-1.0, 1.0]:
		wicker.beam(Vector3(side * 0.27, 0.22, 0.0), Vector3(0.0, 0.62, 0.0), 0.025)
	wicker.pole(Vector3(0.0, 0.62, 0.0), Vector3(0.0, 6.0, 0.0), 0.015)
	_basket.add_child(wicker.built("Wicker"))
	_last_word = WrittenPaper.of(Vector2(0.3, 0.22), Palette.TERRACOTTA)
	_last_word.position = Vector3(0.0, 0.27, 0.02)
	_last_word.rotation = Vector3(0.45, 0.3, 0.0)
	_basket.add_child(_last_word)
	add_child(_basket)
	_process(0.0)


func _process(_delta: float) -> void:
	var climbed: float = works.basket - (1.0 if is_upstairs else 0.0)
	_basket.position = Vector3(0.0, SILL + 0.06 + climbed * STOREY, DEPTH * 0.55)
	_basket.visible = absf(climbed) < 0.45
	_last_word.visible = not story.has(&"last_word")


func is_here() -> bool:
	return works.basket_is_upstairs() if is_upstairs else works.basket_is_downstairs()
