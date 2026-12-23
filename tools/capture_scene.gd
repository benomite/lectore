extends SceneTree
## Prend une capture PNG d'une scène, rendue avec une vraie fenêtre (pas en --headless).
## Usage : godot --path . --resolution 1280x720 -s res://tools/capture_scene.gd -- <scène> <sortie.png> [<octets max>]
## Si le PNG dépasse <octets max> (le contrat d'un outil de preuve : 1 Mo), l'image est réduite
## de 15 % à la fois jusqu'à y tenir. Même scène, mêmes réductions : mêmes octets des deux côtés.


const WATCHDOG_SECONDS := 10.0


func _on_watchdog() -> void:
	push_error("capture_scene : la scène n'a pas fini de dessiner en %d s" % int(WATCHDOG_SECONDS))
	quit(1)


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() < 2:
		push_error("capture_scene : il faut <scène> <sortie.png>")
		quit(1)
		return
	var max_bytes: int = int(args[2]) if args.size() > 2 else 1000000
	# Garde-fou : quoi qu'il arrive (scène qui ne dessine jamais), on sort en erreur au bout de 10 s.
	create_timer(WATCHDOG_SECONDS).timeout.connect(_on_watchdog)
	var scene: PackedScene = load(args[0]) as PackedScene
	if scene == null:
		push_error("capture_scene : %s ne se charge pas" % args[0])
		quit(1)
		return
	var instance: Node = scene.instantiate()
	if instance == null:
		push_error("capture_scene : %s ne s'instancie pas" % args[0])
		quit(1)
		return
	root.add_child(instance)
	for i: int in 30:
		await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	var err: Error = img.save_png(args[1])
	while err == OK and FileAccess.get_file_as_bytes(args[1]).size() > max_bytes and img.get_width() > 64:
		img.resize(int(img.get_width() * 0.85), int(img.get_height() * 0.85), Image.INTERPOLATE_LANCZOS)
		err = img.save_png(args[1])
	print("capture_scene : ", args[1], " ", img.get_size(), " err=", err)
	quit(err)
