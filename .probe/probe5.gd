extends SceneTree

const BUILDINGS: Dictionary = {"PostOfficeZone": "PostOffice", "HouseAZone": "Houses/HouseA", "HouseBZone": "Houses/HouseB", "HouseCZone": "Houses/HouseC"}


func _initialize() -> void:
	var ui: Node = (load("res://scenes/main/round.tscn") as PackedScene).instantiate()
	(ui as RoundScene).autostart = false
	root.add_child(ui)
	for i: int in 10:
		await process_frame
	var world: Node3D = ui.find_child("PostOfficeSquare", true, false) as Node3D
	var postman: Postman = world.get_node("Postman") as Postman
	postman.controlled = false
	var cam: Camera3D = world.get_node("Camera") as Camera3D
	for node: Node in world.get_node("CameraZones").get_children():
		var zone: CameraZone = node as CameraZone
		var building: HeroBuilding = world.get_node(BUILDINGS[zone.name]) as HeroBuilding
		postman.global_position = zone.global_position
		for i: int in 120:
			await physics_frame
		var eye: Vector3 = cam.global_position
		var bounds: AABB = HeroBuilding.mesh_bounds(building.model_node())
		var targets: Array[Vector3] = []
		var x: float = building.global_position.x - 2.4
		while x <= building.global_position.x + 2.4:
			for z: float in [1.0, 2.0, 3.0, 4.0]:
				for y: float in [0.2, 1.6]:
					targets.append(Vector3(x, y, z))
			targets.append(Vector3(x, 2.0, 0.0))
			x += 0.4
		var hits: Dictionary = {}
		for m: Node in world.find_children("*", "VisualInstance3D", true, false):
			var mi: VisualInstance3D = m as VisualInstance3D
			if not mi.is_visible_in_tree() or mi is Light3D or postman.is_ancestor_of(mi) or building.is_ancestor_of(mi):
				continue
			var box: AABB = mi.global_transform * mi.get_aabb()
			if box.size.y < 0.06:
				continue
			for t: Vector3 in targets:
				if box.intersects_segment(eye, t) != null:
					hits[str(world.get_path_to(mi))] = "%s first %s" % [box, t]
					break
		print("== ", zone.name, " cam ", eye)
		for k: String in hits:
			print("  ", k, " ", hits[k])
	quit(0)
