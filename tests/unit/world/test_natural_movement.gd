extends GutTest

const FARINE: PackedScene = preload("res://assets/models/meshy/personnages/mme_farine.glb")
const POSTMAN: PackedScene = preload("res://assets/models/meshy/personnages/facteur.glb")
const HEN: PackedScene = preload("res://assets/models/meshy/animaux/poule.glb")
const FRAME: float = 1.0 / 30.0


func _standing(model: PackedScene) -> PaintedCharacter:
	var character: PaintedCharacter = PaintedCharacter.named(model, 1.6)
	add_child_autofree(character)
	return character


func _head_turn(character: PaintedCharacter) -> Vector3:
	var paint: ShaderMaterial = KitModel.meshes(character.figure)[0].get_active_material(0) as ShaderMaterial
	return paint.get_shader_parameter(&"head_turn")


func test_an_inhabitant_who_talks_nods_and_keeps_the_same_body() -> void:
	for model: PackedScene in [FARINE, POSTMAN]:
		var character: PaintedCharacter = _standing(model)
		for i: int in 60:
			character.talk(FRAME)
			character._process(FRAME)
			assert_eq(character.scale, Vector3.ONE)
			assert_eq(character.figure.scale, Vector3.ONE * character.figure.scale.x)


func test_a_talking_head_nods_then_rests() -> void:
	var farine: PaintedCharacter = _standing(FARINE)
	var deepest: float = 0.0
	for i: int in 30:
		farine.talk(FRAME)
		farine._process(FRAME)
		(farine.get_node("StandingBody") as StandingBody).live(FRAME)
		deepest = maxf(deepest, absf(_head_turn(farine).x))
	assert_gt(deepest, 0.03, "la tête accompagne la voix")
	farine._process(1.0)
	(farine.get_node("StandingBody") as StandingBody).live(FRAME)
	assert_almost_eq(_head_turn(farine).x, 0.0, 0.001)


func test_someone_waiting_looks_around_without_breaking_the_neck() -> void:
	var body: StandingBody = _standing(FARINE).get_node("StandingBody") as StandingBody
	var sides: Array[float] = []
	for i: int in 900:
		body.live(FRAME)
		sides.append(body.glance())
	assert_gt(sides.max() - sides.min(), 0.15)
	assert_lte(sides.max(), StandingBody.FARTHEST_GLANCE)
	assert_gte(sides.min(), -StandingBody.FARTHEST_GLANCE)


func test_two_people_of_the_same_model_do_not_move_as_one() -> void:
	var first: PaintedCharacter = _standing(FARINE)
	var second: PaintedCharacter = _standing(FARINE)
	assert_ne(KitModel.meshes(first.figure)[0].get_active_material(0), KitModel.meshes(second.figure)[0].get_active_material(0))


func test_a_sparrow_opens_its_wings_to_fly_and_folds_them_when_it_lands() -> void:
	var bird: Bird = Bird.new()
	add_child_autofree(bird)
	var wings: BirdWings = bird.find_child("Wings", true, false) as BirdWings
	assert_false(wings.visible, "posé, les ailes peintes sur le corps suffisent")
	bird.fly_to(Vector3(6.0, 0.0, 0.0), true)
	var widest: float = 0.0
	while bird.state == Bird.State.FLYING:
		bird.step(FRAME)
		widest = maxf(widest, wings.openness)
		assert_eq((wings.get_parent() as Node3D).scale, Vector3.ONE, "son corps ne se tasse pas")
	assert_gt(widest, 0.9)
	for i: int in 30:
		bird.step(FRAME)
	assert_false(wings.visible)


func test_both_wings_beat_together_and_in_mirror() -> void:
	var model: PaintedModel = PaintedModel.of(Bird.SPARROW, 0.3)
	add_child_autofree(model)
	var wings: BirdWings = BirdWings.on(model, BirdWings.SPARROW)
	var raised: Array[float] = []
	for i: int in 60:
		wings.move(FRAME, BirdWings.Flight.BEATING)
		var left: Node3D = wings.get_child(0) as Node3D
		var right: Node3D = wings.get_child(1) as Node3D
		assert_almost_eq(left.rotation.z, -right.rotation.z, 0.0001)
		raised.append(left.rotation.z)
	assert_gt(raised.max(), 0.6)
	assert_lt(raised.min(), -0.4)


func test_a_hen_that_hops_beats_real_wings_and_keeps_its_shape() -> void:
	var hen: Critter = Critter.winged(HEN, 0.45, BirdWings.HEN)
	add_child_autofree(hen)
	var wings: BirdWings = hen.find_child("Wings", true, false) as BirdWings
	hen.hop()
	hen.advance(0.2)
	assert_true(wings.visible)
	assert_eq((wings.get_parent() as Node3D).scale, Vector3.ONE)


func test_a_new_painting_is_painted_on_the_easel_instead_of_being_squeezed() -> void:
	var figure: LivingFigure = LivingFigure.new()
	add_child_autofree(figure)
	figure.stand_alone("basile_leon")
	figure.become("être")
	for i: int in 20:
		await wait_process_frames(1)
		assert_eq(figure.card().scale, Vector3.ONE)
	var paint: ShaderMaterial = (figure.card().mesh as QuadMesh).material as ShaderMaterial
	assert_eq(paint.get_shader_parameter(&"wind_reach"), 0.0, "un tableau sur un chevalet ne plie pas au vent")


func test_an_inhabitant_arrives_without_copying_a_heavy_mesh_so_the_picture_never_freezes() -> void:
	var model: PackedScene = preload("res://assets/models/meshy/personnages/mme_farine.glb")
	var first: PaintedCharacter = PaintedCharacter.named(model, 1.6)
	var second: PaintedCharacter = PaintedCharacter.named(model, 1.6)
	add_child_autofree(first)
	add_child_autofree(second)
	var one: MeshInstance3D = KitModel.meshes(first.figure)[0]
	var other: MeshInstance3D = KitModel.meshes(second.figure)[0]
	assert_eq(one.mesh, other.mesh)
	assert_ne(one.get_active_material(0), other.get_active_material(0))
