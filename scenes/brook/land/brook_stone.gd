class_name BrookStone
extends BrookPiece

const OUTSIDE: Vector3 = Vector3(0.84, 0.46, 0.76)


static func shaped(chance: int) -> BrookStone:
	var stone: BrookStone = BrookStone.new()
	stone.name = "Stone%d" % chance
	stone.tall = 0.34
	stone.thick = 0.5
	stone.sits = 0.17
	var rock: MeshInstance3D = SteppingStones.boulder(chance)
	var rough: AABB = rock.mesh.get_aabb()
	var cut: Basis = Basis(Vector3.UP, chance * 2.4) * Basis.from_scale(OUTSIDE * (1.0 + 0.12 * sin(chance * 1.7)) / rough.size)
	rock.transform = Transform3D(cut, -(cut * rough.get_center()))
	stone.add_child(rock)
	return stone
