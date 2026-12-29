extends SceneTree
## Mesure la fluidité de la tournée (#227) : le facteur fait le tour de la place, zone de caméra après zone
## de caméra, dans `scenes/main/round.tscn`, avec une vraie fenêtre (pas de --headless) ; l'outil note le temps
## de chaque image et écrit la moyenne d'images par seconde et le 1er centile (la seconde la plus lente sur
## cent : le 99e centile du temps d'image, en images par seconde).
## Usage : godot --path . --resolution 1280x720 -s res://tools/measure_round_fps.gd -- [secondes par zone, 6 par défaut]
## À lancer sur le Mac du chef ; le résultat va dans la PR. Rend un code de sortie 0.

const SCENE: String = "res://scenes/main/round.tscn"
const DEFAULT_SECONDS_PER_ZONE: float = 6.0
## Les premières images (chargement des ombres, des shaders) ne comptent pas.
const WARM_UP_FRAMES: int = 60


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var seconds_per_zone: float = float(args[0]) if args.size() > 0 else DEFAULT_SECONDS_PER_ZONE
	var ui: Node = (load(SCENE) as PackedScene).instantiate()
	if ui is RoundScene:
		(ui as RoundScene).autostart = false
	root.add_child(ui)
	for i: int in 10:
		await process_frame
	var world: Node3D = ui.find_child("PostOfficeSquare", true, false) as Node3D
	if world == null:
		push_error("measure_round_fps : pas de place du bureau de poste dans %s" % SCENE)
		quit(1)
		return
	var postman: Postman = world.get_node("Postman") as Postman
	postman.controlled = false
	var frame_times: Array[float] = []
	var zones: Array[Node] = world.get_node("CameraZones").get_children()
	for pass_index: int in 2:
		for node: Node in zones:
			var zone: CameraZone = node as CameraZone
			postman.global_position = zone.global_position
			var elapsed: float = 0.0
			var frames: int = 0
			while elapsed < seconds_per_zone:
				await process_frame
				var delta: float = root.get_process_delta_time()
				elapsed += delta
				frames += 1
				if pass_index == 1 and frames > WARM_UP_FRAMES:
					frame_times.append(delta)
	# Le premier tour chauffe (shaders, ombres) ; seul le second est mesuré.
	var result: Dictionary = FpsSummary.summarize(frame_times)
	print("measure_round_fps : %d images en %.1f s" % [result["frames"], result["seconds"]])
	print("measure_round_fps : moyenne %.1f i/s, 1er centile %.1f i/s" % [result["average_fps"], result["first_percentile_fps"]])
	quit(0)
