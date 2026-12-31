class_name MillPainting
extends LivingPainting

const VIEW: PackedScene = preload("res://scenes/mill/mill_view.tscn")
const FROM_AFAR: Dictionary = {"distance": 12.5, "fov": 46.0}
const TILT: float = 0.17
const SWAY: float = 0.13
const SWAY_SECONDS: float = 48.0
const RIVER_FROM_AFAR: float = 0.35

var works: MillWorks = MillWorks.new()
var story: MillStory = MillStory.new()

var _view: Control = VIEW.instantiate()
var _postman: Postman
var _clock: float = 0.0


func _init(save_dir: String) -> void:
	super()
	name = "MillPainting"
	var saved: Dictionary = SaveStore.read_json(save_dir, MillStory.SAVE_FILE)
	story.from_dict(saved.get("story", {}))
	works.from_dict(saved.get("works", {}))


func _ready() -> void:
	var world: SubViewport = _view.get_node("World")
	world.own_world_3d = true
	add_child(_view)
	camera = world.get_node("Camera") as FreeCamera
	var bank: MillBank = MillBank.new(works, story, (camera.get_node("InkLines") as MeshInstance3D).mesh.surface_get_material(0) as ShaderMaterial)
	world.add_child(bank)
	world.add_child(MillDaylight.new(story, world.get_node("Sun") as DirectionalLight3D, (world.get_node("Environment") as WorldEnvironment).environment))
	_stand_the_postman_on_the_road(world.get_node("Postman") as Postman, bank)


func bring_out() -> void:
	super()
	_postman.global_position = MillRelief.on_ground(MillPlan.spot("arrival"))
	_postman.character().face_at_once(Vector3.FORWARD)
	(camera as FreeCamera).framing = FROM_AFAR
	_sway()
	(camera as FreeCamera).arrive()
	Sound.start_ambience()
	Sound.set_river_gain(RIVER_FROM_AFAR)


func _process(delta: float) -> void:
	works.advance(delta)
	_clock += delta
	_sway()


func _sway() -> void:
	(camera as FreeCamera).look_from(MillScene.ARRIVAL_YAW + SWAY * sin(_clock * TAU / SWAY_SECONDS), TILT)


func _stand_the_postman_on_the_road(postman: Postman, bank: MillBank) -> void:
	_postman = postman
	_postman.controlled = false
	_postman.walk_height = MillRelief.walk_height_at
	_postman.water_depth = bank.waters.depth_at
	bank.flock.set_postman(_postman)
	(camera as FreeCamera).target = _postman
