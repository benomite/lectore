extends GutTest
## #259 : dans une vraie tournée, chaque livraison se joue dans le lieu peint de sa maison. Le plan de la
## caméra ne voit que ce lieu (jamais le sol ni les collines du village, jamais un vide), ses grandes
## surfaces sont peintes comme la place, et l'exercice tient dans son cadre, à côté de l'habitant peint
## sur sa carte (#260).

const SCENE: PackedScene = preload("res://scenes/main/round.tscn")
const DIRECTOR := preload("res://scripts/core/session_director.gd")
const WORD_BANK := preload("res://scripts/core/word_bank.gd")
const PROGRESS := preload("res://scripts/core/progress.gd")
const GAME_STATE := preload("res://scripts/core/game_state.gd")
const WEEK_PATH: String = "res://tests/fixtures/week_ce2.json"
const MAX_ACTIONS: int = 60
## La grille de rayons tirés depuis la caméra : un par case de l'écran.
const RAYS: Vector2i = Vector2i(16, 9)
## Part de l'image peinte avec les faces aquarelle du village, au moins.
const PAINTED_SHARE: float = 0.5
## Images de physique pour que la caméra glisse jusqu'au plan du décor et que l'exercice se mette en page.
const SETTLE_FRAMES: int = 120

var round_scene: RoundScene
var director: Node
var save_dir: String = ""


func before_each() -> void:
	save_dir = ProjectSettings.globalize_path("res://.godot/test_saves/places_%d" % Time.get_ticks_usec())
	var bank: Node = autofree(WORD_BANK.new())
	bank.load_file(WEEK_PATH)
	var progress: Node = autofree(PROGRESS.new())
	var state: Node = autofree(GAME_STATE.new())
	state.save_dir = save_dir
	state.progress = progress
	director = autofree(DIRECTOR.new())
	director.word_bank = bank
	director.progress = progress
	director.game_state = state
	round_scene = SCENE.instantiate() as RoundScene
	round_scene.autostart = false
	round_scene.fade_seconds = 0.0
	round_scene.director = director
	round_scene.speaker = _mute
	round_scene.wait_for_speech = false
	round_scene.exercise_opened.connect(func(exercise: Exercise) -> void: exercise.set(&"speaker", _mute))
	add_child_autofree(round_scene)
	await wait_physics_frames(2)


func after_each() -> void:
	if not DirAccess.dir_exists_absolute(save_dir):
		return
	for f: String in DirAccess.get_files_at(save_dir):
		DirAccess.remove_absolute(save_dir.path_join(f))
	DirAccess.remove_absolute(save_dir)


func _mute(_text: String) -> void:
	pass


func _camera() -> GuidedCamera:
	return round_scene.postman().get_parent().get_node("Camera") as GuidedCamera


## Joue la tournée en ratant tout ; à chaque livraison dans un décor, `check` reçoit le décor une fois la
## caméra posée sur son plan. Rend le nombre de décors vus.
func _play_round(seed: int, check: Callable) -> int:
	round_scene.start(seed)
	var seen: int = 0
	for action in MAX_ACTIONS:
		match round_scene.phase:
			RoundScene.Phase.WALK:
				round_scene.postman().global_position = round_scene.door_of(round_scene.target) + Vector3(0, 0, 0.6)
				await wait_physics_frames(3)
			RoundScene.Phase.EXERCISE:
				var exercise: Exercise = round_scene.exercise
				if round_scene.place_set() != null:
					await wait_physics_frames(SETTLE_FRAMES)
					await check.call(round_scene.place_set())
					seen += 1
				for id: String in exercise.request.item_ids():
					for attempt in RetryFlow.DEFAULT_MAX_ATTEMPTS:
						await exercise.answer(id, false)
					await exercise.confirm_answer(id)
				await wait_process_frames(3)
			_:
				break
	return seen


## Le maillage que l'on voit en premier le long du rayon, ou null si le rayon ne touche rien.
func _first_mesh_hit(world: Node3D, from: Vector3, direction: Vector3) -> MeshInstance3D:
	var best: float = INF
	var hit_mesh: MeshInstance3D = null
	for node: Node in world.find_children("*", "MeshInstance3D", true, false):
		var mesh: MeshInstance3D = node as MeshInstance3D
		if mesh.mesh == null or not mesh.is_visible_in_tree():
			continue
		var xf: Transform3D = mesh.global_transform
		var box: AABB = xf * mesh.get_aabb()
		if not box.has_point(from) and box.intersects_ray(from, direction) == null:
			continue
		var faces: PackedVector3Array = mesh.mesh.get_faces()
		for t: int in range(0, faces.size(), 3):
			var at: Variant = Geometry3D.ray_intersects_triangle(from, direction, xf * faces[t], xf * faces[t + 1], xf * faces[t + 2])
			if at != null and from.distance_to(at) < best:
				best = from.distance_to(at)
				hit_mesh = mesh
	return hit_mesh


func _is_painted(mesh: MeshInstance3D) -> bool:
	var material: ShaderMaterial = mesh.material_override as ShaderMaterial
	return material != null and material.shader == PaintedFace.SHADER


func _check_the_view_is_the_place(place: PlaceSet) -> void:
	var camera: GuidedCamera = _camera()
	assert_lt(camera.global_position.distance_to(place.shot().origin), 0.3, "la caméra est posée sur le plan de %s" % place.name)
	var world: Node3D = place.get_parent() as Node3D
	var size: Vector2 = camera.get_viewport().get_visible_rect().size
	var outside: Array[String] = []
	var painted: int = 0
	for y: int in RAYS.y:
		for x: int in RAYS.x:
			var pixel: Vector2 = Vector2((x + 0.5) / RAYS.x, (y + 0.5) / RAYS.y) * size
			var mesh: MeshInstance3D = _first_mesh_hit(world, camera.project_ray_origin(pixel), camera.project_ray_normal(pixel))
			if mesh == null:
				outside.append("rien")
			elif not place.is_ancestor_of(mesh):
				outside.append(str(world.get_path_to(mesh)))
			elif _is_painted(mesh):
				painted += 1
	assert_eq(outside, [] as Array[String], "%s : tout ce que voit le plan appartient au lieu (ni le village, ni un vide)" % place.name)
	assert_gte(float(painted) / float(RAYS.x * RAYS.y), PAINTED_SHARE, "%s : peint aux faces aquarelle du village, pas en aplats" % place.name)


func _check_the_exercise_sits_beside_the_inhabitant(place: PlaceSet) -> void:
	var screen: Vector2 = round_scene.get_viewport().get_visible_rect().size
	var frame: Rect2 = ExerciseFrame.frame_of(place, str(director.current_step()["kind"]), round_scene.exercise)
	var frame_px: Rect2 = Rect2(frame.position * screen, frame.size * screen).grow(1.0)
	var exercise: Exercise = round_scene.exercise
	var spilled: Array[String] = []
	for node: Node in exercise.find_children("*", "Control", true, false):
		var control: Control = node as Control
		var rect: Rect2 = control.get_global_rect()
		if control.is_visible_in_tree() and rect.has_area() and not frame_px.encloses(rect):
			spilled.append("%s %s" % [exercise.get_path_to(control), rect])
	assert_eq(spilled, [] as Array[String], "%s : l'exercice (%s) et son fond tiennent dans le cadre" % [place.name, exercise.request.template_id])
	var card: InhabitantCard = round_scene.inhabitant()
	if str(director.current_step()["kind"]) == RoundBuilder.KIND_DELIVERY:
		assert_true(card.has_portrait_art(), "%s : l'habitant est peint sur sa carte, pas un rond de couleur" % place.name)
	if not card.visible:
		return
	var portrait: Rect2 = (card.get_node("Frame") as Control).get_global_rect()
	assert_true(Rect2(Vector2.ZERO, screen).encloses(portrait), "%s : l'habitant est à l'écran (%s)" % [place.name, portrait])
	assert_lt(portrait.end.x, frame_px.position.x, "%s : l'habitant se voit à gauche du cadre" % place.name)
	assert_gte(portrait.size.y, screen.y * 0.35, "%s : assez grand pour lire son visage" % place.name)


func test_each_delivery_is_seen_inside_its_own_painted_place() -> void:
	assert_eq(await _play_round(5, _check_the_view_is_the_place), 3, "les trois livraisons ont leur lieu")


## Une tournée où `template` est le seul gabarit de mot : il se joue dans les trois lieux (les livraisons
## de règle gardent leurs gabarits). Tous les gabarits de mot passent ainsi par un décor.
func _only_word_template(template: String) -> ExerciseRegistry:
	var registry := ExerciseRegistry.new()
	for id: String in ExerciseRegistry.TEMPLATES:
		var stages: PackedStringArray = PackedStringArray(ExerciseRegistry.TEMPLATES[id]["stages"])
		if id == template:
			stages = PackedStringArray(["hear", "recognize", "rebuild", "write"])
		elif not stages.has("rule"):
			continue
		registry.register(id, ExerciseRegistry.TEMPLATES[id]["path"], stages)
	return registry


func test_each_exercise_stays_in_its_frame_beside_the_inhabitant(template: String = use_parameters(
	["find_address", "fix_label", "odd_one_out", "tricky_part", "letter_stamps", "syllable_typewriter", "typewriter"]
)) -> void:
	director.registry = _only_word_template(template)
	var played: Array[String] = []
	var check: Callable = func(place: PlaceSet) -> void:
		played.append(round_scene.exercise.request.template_id)
		await _check_the_exercise_sits_beside_the_inhabitant(place)
	assert_eq(await _play_round(5, check), 3, "trois livraisons, trois lieux")
	assert_has(played, template, "%s s'est joué dans un lieu" % template)


func test_the_dictated_letter_also_has_its_place() -> void:
	for seed: int in [1, 2]:
		director.start_round(seed)
		while director.current_step()["kind"] != RoundBuilder.KIND_RETURN:
			director.complete_step([])
		director.finish_round()
	var kinds: Array[String] = []
	var record: Callable = func(place: PlaceSet) -> void:
		kinds.append(str(director.current_step()["kind"]))
		await _check_the_view_is_the_place(place)
		await _check_the_exercise_sits_beside_the_inhabitant(place)
	assert_eq(await _play_round(3, record), 2, "la livraison de la règle puis la lettre dictée se jouent chacune dans un lieu")
	assert_eq(kinds, [RoundBuilder.KIND_DELIVERY, RoundBuilder.KIND_BIG] as Array[String], "la règle d'abord (#245), puis la grande livraison")
