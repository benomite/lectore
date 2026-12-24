extends Node3D
## Aperçu déterministe de la vie sur la place (#174) : un arbre qui se balance, des feuilles qui
## dérivent, une lumière qui bouge, sous le soleil chaud de la gauche et des ombres bleu-violet
## (docs/03). Le temps avance d'un pas fixe par image : deux rendus à la même image sont identiques.
## L'outil de capture rend cette scène ; elle sert aussi de modèle pour poser les trois pièces.

const STEP: float = 0.05

var sway: FoliageSway
var leaves: DriftingLeaves
var light: MovingLight


func _ready() -> void:
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.light_color = Color("#FFD9A0")
	sun.rotation_degrees = Vector3(-40.0, -75.0, 0.0)
	sun.shadow_enabled = true
	add_child(sun)

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Palette.PAPER
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#8F8FC4")
	env.ambient_light_energy = 0.8
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(16.0, 12.0)
	ground.mesh = plane
	ground.material_override = _flat(Palette.LINDEN.lightened(0.25))
	add_child(ground)

	var tree := Node3D.new()
	tree.name = "Tree"
	add_child(tree)
	var trunk := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.18
	cyl.bottom_radius = 0.25
	cyl.height = 1.8
	trunk.mesh = cyl
	trunk.position = Vector3(0.0, 0.9, 0.0)
	trunk.material_override = _flat(Palette.SEPIA)
	tree.add_child(trunk)
	var blobs: Array[MeshInstance3D] = []
	for offset: Vector3 in [Vector3(0.0, 2.4, 0.0), Vector3(-0.7, 1.9, 0.2), Vector3(0.7, 2.0, -0.2)]:
		var blob := MeshInstance3D.new()
		var ball := SphereMesh.new()
		ball.radius = 0.8
		ball.height = 1.6
		blob.mesh = ball
		blob.position = offset
		blob.material_override = _flat(Palette.LINDEN)
		tree.add_child(blob)
		blobs.append(blob)
	sway = FoliageSway.new()
	sway.name = "Sway"
	sway.targets = blobs
	sway.strength = 0.25
	sway.auto_advance = false
	tree.add_child(sway)

	leaves = DriftingLeaves.new()
	leaves.name = "Leaves"
	leaves.position = Vector3(0.0, 1.8, 0.5)
	leaves.auto_advance = false
	add_child(leaves)

	light = MovingLight.new()
	light.name = "Light"
	light.sun = sun
	light.auto_advance = false
	add_child(light)

	var cam := Camera3D.new()
	cam.position = Vector3(0.0, 2.4, 6.5)
	add_child(cam)
	cam.look_at(Vector3(0.0, 1.6, 0.0))


func _process(_delta: float) -> void:
	advance(STEP)


func advance(delta: float) -> void:
	sway.advance(delta)
	leaves.advance(delta)
	light.advance(delta)


func _flat(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 1.0
	return mat
