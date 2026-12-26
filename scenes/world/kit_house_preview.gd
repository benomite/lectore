extends Node3D
## Aperçu des maisons du kit : au moins cinq variantes visiblement différentes, alignées face à la caméra
## (l'outil de capture rend cette scène). Chaque variante est un `KitHouse` réglé par ses paramètres.

const HOUSE_SCENE: PackedScene = preload("res://scenes/world/kit_house.tscn")
const GAP: float = 1.6

## Les variantes : largeur, profondeur, étages, mur, toit, couleur du toit, porte, cheminée, balcon.
const VARIANTS: Array[Dictionary] = [
	{"name": "Cottage", "width": 3, "depth": 2, "floors": 1, "wall": KitHouse.Wall.PLASTER, "roof": "roof", "roof_color": Color.WHITE, "door": 1, "chimney": true, "balcony": false},
	{"name": "Stone house", "width": 3, "depth": 3, "floors": 2, "wall": KitHouse.Wall.STONE, "roof": "roof-high", "roof_color": Color(0.85, 0.9, 1.0), "door": 0, "chimney": true, "balcony": false},
	{"name": "Timber house", "width": 4, "depth": 2, "floors": 2, "wall": KitHouse.Wall.WOOD, "roof": "roof", "roof_color": Color(0.9, 0.8, 0.7), "door": 2, "chimney": false, "balcony": true},
	{"name": "Narrow tower", "width": 2, "depth": 2, "floors": 3, "wall": KitHouse.Wall.PLASTER, "roof": "roof-high", "roof_color": Color(1.0, 0.85, 0.8), "door": 1, "chimney": true, "balcony": true},
	{"name": "Long barn", "width": 5, "depth": 3, "floors": 1, "wall": KitHouse.Wall.WOOD, "roof": "roof-high", "roof_color": Color(0.8, 0.85, 0.75), "door": 3, "chimney": false, "balcony": false},
	{"name": "Inn", "width": 4, "depth": 3, "floors": 2, "wall": KitHouse.Wall.STONE, "roof": "roof", "roof_color": Color(1.0, 0.9, 0.75), "door": 1, "chimney": true, "balcony": true},
]

var houses: Array[KitHouse] = []
var camera: Camera3D


func _ready() -> void:
	var total: float = 0.0
	for variant: Dictionary in VARIANTS:
		total += (variant["width"] as int) + GAP
	total -= GAP
	var x: float = -total * 0.5
	for variant: Dictionary in VARIANTS:
		var house: KitHouse = HOUSE_SCENE.instantiate() as KitHouse
		house.name = variant["name"] as String
		house.width = variant["width"] as int
		house.depth = variant["depth"] as int
		house.floors = variant["floors"] as int
		house.wall = variant["wall"] as KitHouse.Wall
		house.roof_model = variant["roof"] as String
		house.roof_color = variant["roof_color"] as Color
		house.door_column = variant["door"] as int
		house.chimney = variant["chimney"] as bool
		house.balcony = variant["balcony"] as bool
		house.position = Vector3(x + (variant["width"] as int) * 0.5, 0.0, 0.0)
		x += (variant["width"] as int) + GAP
		add_child(house)
		houses.append(house)
	_add_ground()
	_add_light()
	camera = Camera3D.new()
	camera.name = "Camera"
	add_child(camera)
	camera.position = Vector3(0.0, 6.5, 17.0)
	camera.look_at(Vector3(0.0, 1.5, -1.0))
	camera.current = true


func _add_ground() -> void:
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(60.0, 30.0)
	var ground: MeshInstance3D = MeshInstance3D.new()
	ground.name = "Ground"
	ground.mesh = plane
	ground.position = Vector3(0.0, -0.01, -3.0)
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = Color(0.72, 0.68, 0.55)
	ground.material_override = material
	add_child(ground)


func _add_light() -> void:
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-50.0, -30.0, 0.0)
	sun.shadow_enabled = true
	add_child(sun)
	var environment: WorldEnvironment = WorldEnvironment.new()
	environment.name = "Environment"
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color(0.85, 0.9, 0.95)
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color(0.8, 0.82, 0.9)
	environment.environment.ambient_light_energy = 0.6
	add_child(environment)
