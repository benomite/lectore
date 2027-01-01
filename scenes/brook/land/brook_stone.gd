class_name BrookStone
extends Node3D

const OUTSIDE: Vector3 = Vector3(0.84, 0.46, 0.76)
const SITS: float = 0.17
const FALLS: float = 7.0
const SHINE: Color = Color(1.0, 0.95, 0.78, 0.3)

var spot: Vector2
var base: float = 0.0
var is_held: bool = false

var _rock: MeshInstance3D

static var _shine: StandardMaterial3D


static func shaped(chance: int) -> BrookStone:
	var stone: BrookStone = BrookStone.new()
	stone.name = "Stone%d" % chance
	stone._rock = SteppingStones.boulder(chance)
	var rough: AABB = stone._rock.mesh.get_aabb()
	var cut: Basis = Basis(Vector3.UP, chance * 2.4) * Basis.from_scale(OUTSIDE * (1.0 + 0.12 * sin(chance * 1.7)) / rough.size)
	stone._rock.transform = Transform3D(cut, -(cut * rough.get_center()))
	stone.add_child(stone._rock)
	return stone


func _process(delta: float) -> void:
	if not is_held:
		position = position.lerp(rest(), 1.0 - exp(-FALLS * delta))


func rest() -> Vector3:
	return Vector3(spot.x, base + SITS, spot.y)


func shine(is_chosen: bool) -> void:
	if _shine == null:
		_shine = StandardMaterial3D.new()
		_shine.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_shine.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_shine.albedo_color = SHINE
	_rock.material_overlay = _shine if is_chosen else null
