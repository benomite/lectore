class_name GardenView
extends Node3D
## Un bassin et son jardin : la terre reverdit depuis le bassin, une fleur apres l'autre.

signal flowered(index: int)

const PETALS: Array[Color] = [Color("e0785a"), Color("f2c14e"), Color("f7efe0"), Color("b58bc9"), Color("e79aa8"), Color("7f9fd6")]
const STONES: int = 14
const SOIL_SHADER: String = "shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
uniform float grown = 0.0;
uniform float radius = 5.0;
varying vec2 spot;
void vertex() { spot = VERTEX.xz; }
void fragment() {
	float edge = grown * radius * 1.12 + 0.35 * sin(spot.x * 2.3 + sin(spot.y * 1.7)) - 0.35;
	float green = grown <= 0.0 ? 0.0 : smoothstep(edge + 0.5, edge - 0.5, length(spot));
	vec3 dry = mix(vec3(0.62, 0.44, 0.27), vec3(0.70, 0.52, 0.34), step(0.5, fract(spot.y * 0.8)));
	ALBEDO = mix(dry, vec3(0.42, 0.58, 0.24), green);
	ROUGHNESS = 1.0;
}"

var basin: Basin
var radius: float = 5.0
var centre: Vector3

var _soil: ShaderMaterial
var _surface: MeshInstance3D
var _plants: Array[Node3D] = []
var _awake: int = 0


static func of(shown: Basin, middle: Vector3, wide: float, plants: int) -> GardenView:
	var view: GardenView = GardenView.new()
	view.basin = shown
	view.centre = middle
	view.radius = wide
	view.set_meta("plants", plants)
	return view


func _ready() -> void:
	for i: int in STONES:
		var angle: float = TAU * i / STONES
		var stone: MeshInstance3D = Craft.box(self, Vector3(0.3, Basin.RIM + 0.15, 0.56), basin.at + Vector3(cos(angle), 0.0, sin(angle)) * Basin.RADIUS + Vector3.UP * (Basin.RIM * 0.5 - 0.075), Craft.STONE.darkened(0.08 * (i % 3)))
		stone.rotation.y = -angle
	_surface = Craft.tube(self, basin.at, basin.at + Vector3.UP * 0.04, Basin.RADIUS - 0.05, Craft.WATER)
	if basin.thirst > 0.0:
		_lay_the_soil()
		_plant(get_meta("plants"))


func _process(_delta: float) -> void:
	_surface.visible = basin.volume > 0.05
	_surface.position.y = basin.at.y + 0.04 + (Basin.RIM - 0.1) * basin.volume / Basin.HOLDS
	if basin.thirst <= 0.0:
		return
	_soil.set_shader_parameter("grown", lerpf(_soil.get_shader_parameter("grown"), basin.bloom(), 0.05))
	var due: int = int(basin.bloom() * _plants.size() + 0.001)
	if _awake < due:
		_wake(_plants[_awake])
		flowered.emit(_awake)
		_awake += 1


func _wake(plant: Node3D) -> void:
	plant.visible = true
	var full: Vector3 = plant.get_meta("size")
	plant.scale = Vector3.ONE * 0.02
	create_tween().tween_property(plant, "scale", full, 1.1).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _lay_the_soil() -> void:
	var disc: CylinderMesh = CylinderMesh.new()
	disc.top_radius = radius
	disc.bottom_radius = radius + 0.3
	disc.height = 0.16
	disc.radial_segments = 48
	var bed: MeshInstance3D = MeshInstance3D.new()
	bed.mesh = disc
	bed.position = centre + Vector3.UP * 0.02
	_soil = ShaderMaterial.new()
	_soil.shader = Shader.new()
	_soil.shader.code = SOIL_SHADER
	_soil.set_shader_parameter("grown", 0.0)
	_soil.set_shader_parameter("radius", radius)
	bed.material_override = _soil
	add_child(bed)


func _plant(count: int) -> void:
	var dice: RandomNumberGenerator = RandomNumberGenerator.new()
	dice.seed = count
	var spots: Array[Vector3] = []
	while spots.size() < count:
		var out: Vector2 = Vector2.from_angle(dice.randf() * TAU) * sqrt(dice.randf()) * (radius - 0.4)
		var spot: Vector3 = centre + Vector3(out.x, 0.1, out.y)
		if Vector2(spot.x - basin.at.x, spot.z - basin.at.z).length() > Basin.RADIUS + 0.45:
			spots.append(spot)
	spots.sort_custom(func(one: Vector3, other: Vector3) -> bool: return one.distance_to(basin.at) < other.distance_to(basin.at))
	for i: int in count:
		var plant: Node3D = Node3D.new()
		plant.position = spots[i]
		plant.rotation.y = dice.randf() * TAU
		plant.set_meta("size", Vector3.ONE * dice.randf_range(0.8, 1.3))
		plant.visible = false
		add_child(plant)
		if i % 17 == 16:
			_bush(plant)
		else:
			_flower(plant, PETALS[dice.randi() % PETALS.size()], dice)
		_plants.append(plant)


func _flower(plant: Node3D, petal: Color, dice: RandomNumberGenerator) -> void:
	for i: int in 3:
		var top: Vector3 = Vector3(dice.randf_range(-0.22, 0.22), dice.randf_range(0.3, 0.6), dice.randf_range(-0.22, 0.22))
		Craft.tube(plant, Vector3(top.x * 0.3, 0.0, top.z * 0.3), top, 0.02, Color("6f8f43"))
		Craft.ball(plant, 0.1, top, petal, 0.7)
	Craft.ball(plant, 0.2, Vector3(0.0, 0.05, 0.0), Color("7fa04c"), 0.6)


func _bush(plant: Node3D) -> void:
	Craft.tube(plant, Vector3.ZERO, Vector3.UP * 0.9, 0.09, Craft.DARK_WOOD)
	Craft.ball(plant, 0.6, Vector3.UP * 1.3, Color("7d9f4d"))
	for i: int in 6:
		Craft.ball(plant, 0.09, Vector3.UP * 1.3 + Vector3.UP.rotated(Vector3.RIGHT, 0.9).rotated(Vector3.UP, i * 1.05) * 0.6, Color("e0785a"))
