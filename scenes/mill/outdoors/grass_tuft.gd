class_name GrassTuft
extends RefCounted

const BLADES: int = 9
const TALL: float = 0.3
const WIDE: float = 0.022
const SPREAD: float = 0.16
const WIND: float = 0.05
const FOLIAGE: Texture2D = preload("res://assets/art/faces/ground_grass_v1.png")
const SUMMER_GREEN: Color = Color(0.86, 0.95, 0.62)


static func meadow(spots: Array[Vector3], chance: RandomNumberGenerator) -> PaintedGroup:
	var stands: Array[Transform3D] = []
	for spot: Vector3 in spots:
		stands.append(Transform3D(Basis(Vector3.UP, chance.randf() * TAU).scaled(Vector3.ONE * chance.randf_range(0.6, 1.35)), spot))
	var group: PaintedGroup = PaintedGroup.standing(_tuft(chance), spots, stands, Transform3D.IDENTITY)
	group.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return group


static func _tuft(chance: RandomNumberGenerator) -> ArrayMesh:
	var brush: SurfaceTool = SurfaceTool.new()
	brush.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in BLADES:
		var out: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, TAU * i / BLADES + chance.randf())
		var foot: Vector3 = out * chance.randf() * SPREAD * 0.6
		var tip: Vector3 = foot + out * SPREAD * chance.randf_range(0.4, 1.0) + Vector3.UP * TALL * chance.randf_range(0.6, 1.0)
		var side: Vector3 = out.cross(Vector3.UP) * WIDE
		brush.set_normal((Vector3.UP + out * 0.25).normalized())
		for corner: Vector3 in [foot - side, tip, foot + side]:
			brush.add_vertex(corner)
	var paint: ShaderMaterial = KitPainter.material(KitPainter.FOLIAGE)
	paint.set_shader_parameter(&"painting", FOLIAGE)
	paint.set_shader_parameter(&"palette_mix", 0.0)
	paint.set_shader_parameter(&"tint", SUMMER_GREEN)
	paint.set_shader_parameter(&"strength", WIND)
	paint.set_shader_parameter(&"reach", TALL)
	brush.set_material(paint)
	return brush.commit()
