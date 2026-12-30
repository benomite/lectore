class_name SteppingStones
extends Node3D

const COUNT: int = 6
const STONE: Texture2D = preload("res://assets/art/faces/wall_stone_v1.png")
const ROCK_GREY: Color = Color(0.86, 0.85, 0.88)
const WIDEST: Vector3 = Vector3(1.24, 1.0, 1.5)
const RINGS: int = 9
const SEGMENTS: int = 18
const FLAT_ABOVE: float = 0.3
const RUGGED: float = 0.13
const STAGGER: float = 0.14


static func across(crossing: RiverCrossing) -> SteppingStones:
	var stones: SteppingStones = SteppingStones.new()
	stones.name = "SteppingStones"
	stones.transform = crossing.stand(RiverCrossing.STONE_TOP)
	var reach: float = RiverCrossing.HALF_SIZES[RiverCrossing.STONES].x
	for i: int in COUNT:
		var stone: MeshInstance3D = boulder(i)
		stone.position = Vector3(lerpf(-reach, reach, (i + 0.5) / COUNT), -FLAT_ABOVE, STAGGER * (1.0 if i % 2 == 0 else -1.0))
		stones.add_child(stone)
	return stones


static func boulder(chance: int) -> MeshInstance3D:
	var stone: MeshInstance3D = MeshInstance3D.new()
	stone.mesh = _worn_rock(chance)
	return stone


static func _worn_rock(chance: int) -> ArrayMesh:
	var bumps: FastNoiseLite = FastNoiseLite.new()
	bumps.seed = chance
	bumps.frequency = 0.9
	var brush: SurfaceTool = SurfaceTool.new()
	brush.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring: int in RINGS + 1:
		for segment: int in SEGMENTS:
			brush.add_vertex(_worn(Vector3.UP.rotated(Vector3.RIGHT, PI * ring / RINGS).rotated(Vector3.UP, TAU * segment / SEGMENTS), bumps))
	for ring: int in RINGS:
		for segment: int in SEGMENTS:
			var here: int = ring * SEGMENTS + segment
			var beside: int = ring * SEGMENTS + (segment + 1) % SEGMENTS
			for corner: int in [here, beside, here + SEGMENTS, beside, beside + SEGMENTS, here + SEGMENTS]:
				brush.add_index(corner)
	brush.generate_normals()
	var rock: ArrayMesh = brush.commit()
	var paint: ShaderMaterial = PaintedFace.material(PaintedFace.WALL, STONE)
	paint.set_shader_parameter(&"tint", ROCK_GREY)
	rock.surface_set_material(0, paint)
	return rock


static func _worn(outward: Vector3, bumps: FastNoiseLite) -> Vector3:
	var skin: Vector3 = outward * WIDEST * 0.5 * (1.0 + bumps.get_noise_3dv(outward) * RUGGED * 2.0)
	return Vector3(skin.x, minf(skin.y, FLAT_ABOVE + skin.y * 0.04), skin.z)
