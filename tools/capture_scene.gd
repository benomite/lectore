extends SceneTree
## Prend une capture PNG d'une scène, rendue avec une vraie fenêtre (pas en --headless).
## Usage : godot --path . --resolution 1280x720 -s res://tools/capture_scene.gd -- <scène> <sortie.png>


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() < 2:
		push_error("capture_scene : il faut <scène> <sortie.png>")
		quit(1)
		return
	var scene: PackedScene = load(args[0])
	root.add_child(scene.instantiate())
	for i: int in 30:
		await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	var err: Error = img.save_png(args[1])
	print("capture_scene : ", args[1], " ", img.get_size(), " err=", err)
	quit(err)
