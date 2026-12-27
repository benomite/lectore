extends SceneTree


func _initialize() -> void:
	var ui: Node = (load("res://scenes/main/round.tscn") as PackedScene).instantiate()
	(ui as RoundScene).autostart = false
	root.add_child(ui)
	for i: int in 10:
		await process_frame
	var world: Node3D = ui.find_child("PostOfficeSquare", true, false) as Node3D
	for path: String in ["Houses/HouseC", "Houses/HouseB", "Houses/HouseA", "PostOffice"]:
		var b: HeroBuilding = world.get_node(path) as HeroBuilding
		var meshes: Array[MeshInstance3D] = KitModel.meshes(b.model_node())
		var tris: Array = []
		for mi: MeshInstance3D in meshes:
			tris.append(mi.mesh.generate_triangle_mesh())
		var line: String = path + " west side x at z: "
		var line2: String = path + " east side x at z: "
		var z: float = 0.4
		while z >= -4.0:
			var west: float = INF
			var east: float = -INF
			for i: int in meshes.size():
				var inv: Transform3D = meshes[i].global_transform.affine_inverse()
				var cx: float = b.global_position.x
				var h1: Dictionary = (tris[i] as TriangleMesh).intersect_segment(inv * Vector3(cx - 4.0, 0.35, z), inv * Vector3(cx, 0.35, z))
				if not h1.is_empty():
					west = minf(west, (meshes[i].global_transform * (h1["position"] as Vector3)).x)
				var h2: Dictionary = (tris[i] as TriangleMesh).intersect_segment(inv * Vector3(cx + 4.0, 0.35, z), inv * Vector3(cx, 0.35, z))
				if not h2.is_empty():
					east = maxf(east, (meshes[i].global_transform * (h2["position"] as Vector3)).x)
			line += "%.1f:%.2f " % [z, west]
			line2 += "%.1f:%.2f " % [z, east]
			z -= 0.4
		print(line)
		print(line2)
	quit(0)
