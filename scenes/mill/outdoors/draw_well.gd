class_name DrawWell
extends Node3D

const DRUM_HEIGHT: float = 1.6
const BUCKET_UP: float = 1.02
const BUCKET_DOWN: float = 0.2
const SECONDS_TO_DRAW: float = 2.4
const TURNS: float = 4.0

var story: MillStory
var is_drawn: bool = false

var _bucket: Node3D
var _cog: Node3D
var _drum: Node3D
var _drawn: float = 0.0


func _init(mill_story: MillStory) -> void:
	name = "Well"
	story = mill_story


func _ready() -> void:
	_build_the_curb_and_the_roof()
	_drum = Joinery.of(Joinery.WOOD, Joinery.DARK_OAK).pole(Vector3(-0.85, 0.0, 0.0), Vector3(0.85, 0.0, 0.0), 0.09) \
			.beam(Vector3(0.88, 0.0, 0.0), Vector3(0.88, -0.3, 0.0), 0.05).pole(Vector3(0.86, -0.3, 0.0), Vector3(1.08, -0.3, 0.0), 0.035).built("Drum")
	_drum.position.y = DRUM_HEIGHT
	add_child(_drum)
	_bucket = Node3D.new()
	_bucket.name = "Bucket"
	_bucket.add_child(Joinery.of(Joinery.WOOD, Joinery.PALE_WOOD).pole(Vector3.ZERO, Vector3(0.0, 0.3, 0.0), 0.17, 0.21).built("Staves"))
	_bucket.add_child(Joinery.of(Joinery.PLASTER, Color(0.75, 0.62, 0.45)).pole(Vector3(0.0, 0.3, 0.0), Vector3(0.0, 0.56, 0.0), 0.014).built("Rope"))
	_cog = MillLoft.cog()
	_cog.position = Vector3(0.0, 0.34, 0.0)
	_cog.rotation = Vector3(0.7, 0.4, 0.5)
	_bucket.add_child(_cog)
	add_child(_bucket)
	Solids.furniture(self, [Solids.post(0.95)])


func _process(delta: float) -> void:
	_drawn = move_toward(_drawn, 1.0 if is_drawn else 0.0, delta / SECONDS_TO_DRAW)
	_bucket.position.y = lerpf(BUCKET_DOWN, BUCKET_UP, _drawn)
	_drum.rotation.x = _drawn * TURNS * TAU
	_cog.visible = not story.has(&"cog")


func has_the_cog_at_hand() -> bool:
	return is_drawn and _drawn >= 1.0 and not story.has(&"cog")


func _build_the_curb_and_the_roof() -> void:
	var stone: Joinery = Joinery.of(Joinery.STONE, Joinery.CREAM, 1.8)
	for i: int in 12:
		var out: Vector3 = Vector3(0.0, 0.0, 0.72).rotated(Vector3.UP, TAU * i / 12)
		stone.board(Vector3(0.42, 0.85, 0.22), out + Vector3.UP * 0.4, Vector3(0.0, TAU * i / 12, 0.0))
	add_child(stone.built("Curb"))
	var wood: Joinery = Joinery.of(Joinery.WOOD, Joinery.DARK_OAK)
	for side: float in [-0.75, 0.75]:
		wood.pole(Vector3(side, 0.0, 0.0), Vector3(side, 2.0, 0.0), 0.06)
	add_child(wood.built("Posts"))
	var roof: Joinery = Joinery.of(Joinery.SHINGLES, Joinery.CREAM, 1.2)
	for side: float in [-1.0, 1.0]:
		roof.board(Vector3(2.0, 0.06, 0.85), Vector3(0.0, 2.15, side * 0.34), Vector3(side * 0.6, 0.0, 0.0))
	add_child(roof.built("Roof"))
	add_child(Joinery.of(Joinery.PLASTER, Color(0.16, 0.2, 0.28)).pole(Vector3(0.0, 0.5, 0.0), Vector3(0.0, 0.55, 0.0), 0.66).built("DarkWater"))
