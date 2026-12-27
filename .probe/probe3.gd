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
	for node: Node in world.get_node("CameraZones").get_children():
		var zone: CameraZone = node as CameraZone
		postman.global_position = zone.global_position
		for i: int in 120:
			await physics_frame
		print("== ", zone.name)
		for c: Node in ui.find_children("*", "CanvasItem", true, false):
			var item: CanvasItem = c as CanvasItem
			if not item.is_visible_in_tree():
				continue
			if item is Control:
				var r: Rect2 = (item as Control).get_global_rect()
				if r.get_area() > 20000:
					var color: String = str((item as ColorRect).color) if item is ColorRect else ""
					print("  ", ui.get_path_to(item), " ", item.get_class(), " ", r, " ", color, " mod ", item.modulate)
	quit(0)
