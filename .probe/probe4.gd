extends SceneTree

func _hit_z(meshes: Array[MeshInstance3D], tris: Array, x: float, y: float) -> float:
	var best: float = -INF
	for i: int in meshes.size():
		var inv: Transform3D = meshes[i].global_transform.affine_inverse()
		var from: Vector3 = inv * Vector3(x, y, 5.0)
		var to: Vector3 = inv * Vector3(x, y, -6.0)
		var hit: Dictionary = (tris[i] as TriangleMesh).intersect_segment(from, to)
		if hit.is_empty():
			continue
		var p: Vector3 = meshes[i].global_transform * (hit["position"] as Vector3)
		best = maxf(best, p.z)
	return best


func _initialize() -> void:
	var ui: Node = (load("res://scenes/main/round.tscn") as PackedScene).instantiate()
	(ui as RoundScene).autostart = false
	root.add_child(ui)
	for i: int in 10:
		await process_frame
	var world: Node3D = ui.find_child("PostOfficeSquare", true, false) as Node3D
	for path: String in ["PostOffice", "Houses/HouseA", "Houses/HouseB", "Houses/HouseC"]:
		var b: HeroBuilding = world.get_node(path) as HeroBuilding
		var meshes: Array[MeshInstance3D] = KitModel.meshes(b.model_node())
		var tris: Array = []
		for mi: MeshInstance3D in meshes:
			tris.append(mi.mesh.generate_triangle_mesh())
		print("== ", path, " door ", b.door().global_position)
		var line: String = ""
		var x: float = b.global_position.x - 2.6
		while x <= b.global_position.x + 2.6:
			var front: float = maxf(_hit_z(meshes, tris, x, 0.1), maxf(_hit_z(meshes, tris, x, 0.35), _hit_z(meshes, tris, x, 0.65)))
			line += "%.1f:%.2f  " % [x, front]
			x += 0.1
		print(line)
	quit(0)
