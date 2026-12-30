class_name MillScene
extends Control

var works: MillWorks = MillWorks.new()
var story: MillStory = MillStory.new()
var bank: MillBank

@onready var _world: SubViewport = $WorldView/World
@onready var _postman: Postman = $WorldView/World/Postman
@onready var _camera: FreeCamera = $WorldView/World/Camera


func _ready() -> void:
	var ink: ShaderMaterial = ($WorldView/World/Camera/InkLines as MeshInstance3D).mesh.surface_get_material(0) as ShaderMaterial
	bank = MillBank.new(works, story, ink)
	bank.name = "Bank"
	_world.add_child(bank)
	_postman.walk_height = MillRelief.walk_height_at
	_postman.water_depth = bank.waters.depth_at
	_postman.rippled.connect(bank.waters.ripple_from)
	_postman.global_position = MillRelief.on_ground(MillPlan.spot("arrival"))
	_camera.target = _postman
	_camera.arrive()


func _process(delta: float) -> void:
	works.advance(delta)
	bank.let_nobody_climb_the_dry_island(_postman.global_position)
