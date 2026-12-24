extends Node3D
## Aperçu déterministe de la vie sur la place (#173) : un habitant qui suit un chemin en faisant des
## pauses, une volée d'oiseaux qui arrive, se pose, puis s'envole quand le facteur approche. Personne
## ne touche aux commandes : le facteur est conduit par ce script. Le temps avance d'un pas fixe par
## image, pour que deux rendus montrent la même image (l'outil de capture rend cette scène).

const STEP: float = 1.0 / 60.0
## À partir de quand le facteur marche vers les oiseaux, et quand il s'arrête.
const POSTMAN_STARTS: float = 8.0
const POSTMAN_STOPS: float = 12.5

var _time: float = 0.0
var _villager: Villager
var _flock: BirdFlock
var _postman: Postman


func _ready() -> void:
	_build_ground_and_light()
	_build_path()
	_villager = Villager.new()
	_villager.name = "Villager"
	_villager.path_node = NodePath("../Path")
	_villager.speed = 1.6
	_villager.pause_offsets = PackedFloat32Array([5.0, 14.0])
	_villager.auto_step = false
	add_child(_villager)
	_postman = (load("res://scenes/player/postman.tscn") as PackedScene).instantiate() as Postman
	_postman.controlled = false
	_postman.position = Vector3(-4.0, 0.0, 3.0)
	add_child(_postman)
	_flock = _build_flock()
	_flock.set_postman(_postman)
	var camera: Camera3D = Camera3D.new()
	camera.position = Vector3(0.0, 7.0, 11.0)
	camera.rotation_degrees = Vector3(-32.0, 0.0, 0.0)
	add_child(camera)
	camera.make_current()


func _physics_process(_delta: float) -> void:
	_time += STEP
	_villager.step(STEP)
	_flock.step(STEP)
	var walking: bool = _time >= POSTMAN_STARTS and _time < POSTMAN_STOPS
	_postman.walk_direction = Vector3(1.0, 0.0, -0.45) if walking else Vector3.ZERO


func _build_path() -> Path3D:
	var path: Path3D = Path3D.new()
	path.name = "Path"
	var curve: Curve3D = Curve3D.new()
	for point: Vector3 in [Vector3(-7.0, 0.0, -1.0), Vector3(-2.0, 0.0, -2.5), Vector3(3.0, 0.0, -1.0), Vector3(7.0, 0.0, -3.0)]:
		curve.add_point(point)
	path.curve = curve
	add_child(path)
	return path


func _build_flock() -> BirdFlock:
	var flock: BirdFlock = BirdFlock.new()
	flock.name = "Flock"
	flock.count = 4
	flock.scare_distance = 3.0
	flock.rest_seconds = 6.0
	flock.auto_step = false
	var perches: Node3D = Node3D.new()
	perches.name = "Perches"
	flock.add_child(perches)
	for spot: Vector3 in [Vector3(1.0, 0.0, 1.0), Vector3(2.5, 0.0, 2.0), Vector3(4.0, 0.0, 0.5), Vector3(5.5, 0.0, 1.8), Vector3(-6.0, 0.0, 0.5), Vector3(-7.5, 0.0, 1.5)]:
		var marker: Node3D = Node3D.new()
		marker.position = spot
		perches.add_child(marker)
	add_child(flock)
	return flock


func _build_ground_and_light() -> void:
	var ground: MeshInstance3D = MeshInstance3D.new()
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(30.0, 20.0)
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = Color("#bcd6a0")
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	plane.material = material
	ground.mesh = plane
	add_child(ground)
	var environment: Environment = Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#e9eef2")
	var world: WorldEnvironment = WorldEnvironment.new()
	world.environment = environment
	add_child(world)
