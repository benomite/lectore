class_name DoorLeaf
extends RefCounted

const BACK: float = -0.05
const PAINTED_EDGE: float = 0.03
const RELIEF: float = 0.06


static func taken_out_of(house: Node3D, opening: Rect2, plane: float, depth: float) -> MeshInstance3D:
	var painted: MeshInstance3D = house.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var frame: Rect2 = opening.grow(PAINTED_EDGE)
	var leaf: MeshInstance3D = MeshInstance3D.new()
	leaf.name = "PaintedSide"
	leaf.mesh = ArrayMesh.new()
	leaf.transform = painted.global_transform
	var opened: ArrayMesh = ArrayMesh.new()
	for surface: int in painted.mesh.get_surface_count():
		var facade: PaintedFacets = PaintedFacets.of(painted.mesh, surface)
		var door: PaintedFacets = PaintedFacets.new()
		var wall: PaintedFacets = PaintedFacets.new()
		for facet: Array in facade.facets:
			var spots: Array = facet.map(func(corner: Dictionary) -> Vector3: return painted.global_transform * (corner["spot"] as Vector3))
			if not _crosses(spots, frame, plane, depth):
				wall.facets.append(facet)
				continue
			var inside: Array = PaintedFacets.cut_out(facet, spots, frame, wall.facets)
			if spots.all(func(spot: Vector3) -> bool: return spot.z < plane + RELIEF):
				door.facets.append_array(inside)
		door.add_to(leaf.mesh as ArrayMesh, painted.get_active_material(surface))
		wall.add_to(opened, painted.get_active_material(surface))
	painted.mesh = opened
	return leaf


static func back(size: Vector2) -> MeshInstance3D:
	var wood: Joinery = Joinery.of(Joinery.WOOD, Joinery.DARK_OAK)
	var planks: int = 5
	for i: int in planks:
		wood.board(Vector3(size.x / planks * 0.97, size.y, 0.04), Vector3((i + 0.5) * size.x / planks, size.y * 0.5, BACK))
	for height: float in [0.22, 0.78]:
		wood.board(Vector3(size.x * 0.94, 0.11, 0.035), Vector3(size.x * 0.5, size.y * height, BACK - 0.035))
	return wood.built("PlankSide")


static func _crosses(spots: Array, frame: Rect2, plane: float, depth: float) -> bool:
	var covered: Rect2 = Rect2(spots[0].x, spots[0].y, 0.0, 0.0)
	for spot: Vector3 in spots:
		if absf(spot.z - plane) > depth:
			return false
		covered = covered.expand(Vector2(spot.x, spot.y))
	return covered.intersects(frame)
