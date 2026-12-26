extends SceneTree
## Une capture par plan de caméra de la place du bureau de poste (#169) : le facteur est posé au centre
## de chaque `CameraZone`, le plan se pose, l'image est prise. Vraie fenêtre requise (pas de --headless).
## Usage : godot --path . --resolution 1280x720 -s res://tools/capture_zones.gd -- <dossier de sortie> [<scène>]
## <scène> : res://scenes/world/test_village.tscn par défaut ; res://scenes/main/round.tscn montre la
## place telle qu'en tournée (#211 : tableaux du bureau de poste, flèche, vie), sans ouvrir le tri.

const SCENE: String = "res://scenes/world/test_village.tscn"
const SETTLE_FRAMES: int = 120


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.is_empty():
		push_error("capture_zones : il faut <dossier de sortie>")
		quit(1)
		return
	var out: String = args[0]
	var scene_path: String = args[1] if args.size() > 1 else SCENE
	DirAccess.make_dir_recursive_absolute(out)
	var ui: Node = (load(scene_path) as PackedScene).instantiate()
	# Une tournée ouverte seule lancerait le tri, qui couvre la place : on la laisse au temps de la marche.
	if ui is RoundScene:
		(ui as RoundScene).autostart = false
	root.add_child(ui)
	for i: int in 10:
		await process_frame
	var world: Node3D = ui.find_child("PostOfficeSquare", true, false) as Node3D
	if world == null:
		push_error("capture_zones : pas de place du bureau de poste dans %s" % scene_path)
		quit(1)
		return
	var postman: Postman = world.get_node("Postman") as Postman
	postman.controlled = false
	var shots: int = 0
	for node: Node in world.get_node("CameraZones").get_children():
		var zone: CameraZone = node as CameraZone
		postman.global_position = zone.global_position
		for i: int in SETTLE_FRAMES:
			await physics_frame
		await RenderingServer.frame_post_draw
		var img: Image = root.get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		img.save_png("%s/%s.png" % [out, zone.name])
		shots += 1
	print("capture_zones : ", shots, " images dans ", out)
	quit(0 if shots > 0 else 1)
