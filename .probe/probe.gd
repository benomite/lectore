extends SceneTree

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
		postman.global_position = zone.global_position
		for i: int in 120:
			await physics_frame
		print("== ", zone.name, " cam ", cam.global_position, " fov ", cam.fov, " vp ", cam.get_viewport().get_visible_rect().size)
		var vp: Vector2 = cam.get_viewport().get_visible_rect().size
		var rows: Array = []
		for m: Node in world.find_children("*", "VisualInstance3D", true, false):
			var mi: VisualInstance3D = m as VisualInstance3D
			if not mi.is_visible_in_tree() or mi is Light3D:
				continue
			var box: AABB = mi.global_transform * mi.get_aabb()
			var minp := Vector2(INF, INF)
			var maxp := Vector2(-INF, -INF)
			var near: float = INF
			for c: int in 8:
				var p: Vector3 = box.get_endpoint(c)
				if cam.is_position_behind(p):
					continue
				var s: Vector2 = cam.unproject_position(p)
				minp = minp.min(s)
				maxp = maxp.max(s)
				near = minf(near, cam.global_position.distance_to(p))
			if minp.x == INF:
				continue
			var a: Vector2 = minp.clamp(Vector2.ZERO, vp)
			var b: Vector2 = maxp.clamp(Vector2.ZERO, vp)
			var area: float = maxf(0, b.x - a.x) * maxf(0, b.y - a.y) / (vp.x * vp.y)
			if area > 0.01 and near < 10.5:
				rows.append([area, near, str(world.get_path_to(mi)), "%s..%s" % [a.round(), b.round()]])
		rows.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
		for r: Array in rows.slice(0, 15):
			print("  %.2f d=%.1f %s %s" % r)
	quit(0)
