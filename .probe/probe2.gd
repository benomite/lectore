extends SceneTree

func _initialize() -> void:
	var ui: Node = (load("res://scenes/main/round.tscn") as PackedScene).instantiate()
	(ui as RoundScene).autostart = false
	root.add_child(ui)
	for i: int in 10:
		await process_frame
	var world: Node3D = ui.find_child("PostOfficeSquare", true, false) as Node3D
	for path: String in ["PostOffice", "Houses/HouseA", "Houses/HouseB", "Houses/HouseC"]:
		var b: HeroBuilding = world.get_node(path) as HeroBuilding
		var bounds: AABB = AABB()
		var first := true
		for mi: MeshInstance3D in KitModel.meshes(b.model_node()):
			var box: AABB = mi.global_transform * mi.mesh.get_aabb()
			bounds = box if first else bounds.merge(box)
			first = false
		print(path, " bounds ", bounds, " door ", b.door().global_position)
	for n: Node in world.find_children("*", "", true, false):
		if n is Node3D and (n.name.begins_with("FlowerBox") or n.name.begins_with("Bench") or n.name.begins_with("Stool") or n.name.begins_with("Lantern")):
			var bb: AABB = AABB()
			var first := true
			for mi: MeshInstance3D in KitModel.meshes(n as Node3D):
				var box: AABB = mi.global_transform * mi.mesh.get_aabb()
				bb = box if first else bb.merge(box)
				first = false
			print(world.get_path_to(n), " ", (n as Node3D).global_position, " ", bb)
	for n: Node in world.get_children():
		print("child ", n.name, " ", n.get_class())
	for n: Node in world.get_node("PostOffice").get_children():
		print("post child ", n.name, " ", n.get_class(), " ", (n as Node3D).global_position if n is Node3D else "")
	quit(0)
