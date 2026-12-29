class_name LanternGlow
extends Node3D

const WARM: Color = Color(1.0, 0.78, 0.38)
const HALO_SIZE: float = 1.6
const FLAME_RADIUS: float = 0.13
const LIGHT_ENERGY: float = 0.8
const LIGHT_RANGE: float = 4.0


func _init() -> void:
	name = "Lantern"
	add_child(_halo())
	add_child(_flame())
	add_child(_lamp())


static func _halo() -> MeshInstance3D:
	var gradient: Gradient = Gradient.new()
	gradient.set_color(0, Color(WARM, 0.85))
	gradient.set_color(1, Color(WARM, 0.0))
	var glow: GradientTexture2D = GradientTexture2D.new()
	glow.fill = GradientTexture2D.FILL_RADIAL
	glow.fill_from = Vector2(0.5, 0.5)
	glow.fill_to = Vector2(1.0, 0.5)
	glow.width = 128
	glow.height = 128
	glow.gradient = gradient
	var light: StandardMaterial3D = FlatPaint.of(Color.WHITE)
	light.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	light.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	light.albedo_texture = glow
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE * HALO_SIZE
	return _shining("Halo", quad, light)


static func _flame() -> MeshInstance3D:
	var bead: SphereMesh = SphereMesh.new()
	bead.radius = FLAME_RADIUS
	bead.height = FLAME_RADIUS * 2.0
	return _shining("Flame", bead, FlatPaint.of(WARM.lerp(Color.WHITE, 0.3)))


static func _lamp() -> OmniLight3D:
	var lamp: OmniLight3D = OmniLight3D.new()
	lamp.name = "Lamp"
	lamp.light_color = WARM
	lamp.light_energy = LIGHT_ENERGY
	lamp.omni_range = LIGHT_RANGE
	return lamp


static func _shining(part_name: String, mesh: Mesh, light: StandardMaterial3D) -> MeshInstance3D:
	var part: MeshInstance3D = MeshInstance3D.new()
	part.name = part_name
	part.mesh = mesh
	part.material_override = light
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return part
