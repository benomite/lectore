extends SceneTree
## Capture d'un changement de zone de la caméra guidée : le facteur marche de la poste à la maison A
## et une image est prise tous les `STEP` pas de physique (la caméra glisse d'un plan à l'autre).
## Vraie fenêtre requise (pas de --headless).
## Usage : godot --path . --resolution 1280x720 -s res://tools/capture_zone_change.gd -- <dossier de sortie>

const SCENE: String = "res://scenes/world/test_village.tscn"
const FRAMES: int = 8
const STEP: int = 12
const MAX_PHYSICS_STEPS: int = 900


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.is_empty():
		push_error("capture_zone_change : il faut <dossier de sortie>")
		quit(1)
		return
	var out: String = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	var ui: Node = (load(SCENE) as PackedScene).instantiate()
	root.add_child(ui)
	for i: int in 10:
		await process_frame
	var world: Node3D = ui.get_node("WorldView/World/TestVillageWorld") as Node3D
	var postman: Postman = world.get_node("Postman") as Postman
	var goal: Vector3 = (world.get_node("CameraZones/HouseAZone") as Node3D).global_position
	postman.controlled = false
	var shot: int = 0
	for step: int in MAX_PHYSICS_STEPS:
		var to_goal: Vector3 = Vector3(goal.x - postman.global_position.x, 0.0, goal.z - postman.global_position.z)
		if to_goal.length() < 0.4:
			break
		postman.walk_direction = to_goal.normalized()
		await physics_frame
		if step % STEP == 0 and shot < FRAMES:
			await RenderingServer.frame_post_draw
			var img: Image = root.get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			img.save_png("%s/zone-change-%02d.png" % [out, shot])
			shot += 1
	print("capture_zone_change : ", shot, " images dans ", out)
	quit(0 if shot > 0 else 1)
