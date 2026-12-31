class_name MillScene
extends Control

signal kept
signal left
signal pause_requested

const PUSHES_THE_DOOR_FOR: float = 0.22
const BENDS_FOR: float = 0.7
const FAR_BELL_SECONDS: float = 5.0
const FADE_COLOR: Color = Color("#F7F0E1")
const THROUGH_THE_GATE: float = 21.0
const ARRIVAL_YAW: float = 0.12
const RIVER_CARRIES: float = 14.0
const WHEEL_CARRIES: float = 18.0
const LOUISE_CALLS_FROM: float = 6.5
const LOUISE_WAITS_FOR_THE_LETTER: float = 2.5
const SWAY: float = 0.13
const SWAY_SECONDS: float = 48.0
const RIVER_FROM_AFAR: float = 0.35
const DRAWS_NEAR_IN: float = 1.9
const DUCKS_NEED: float = 0.9
const DUCKS_CLEAR_THE_ISLAND_BY: float = 1.0

var works: MillWorks = MillWorks.new()
var story: MillStory = MillStory.new()
var bank: MillBank
var indoors: MillIndoors
var louise: Louise
var curiosities: MillCuriosities
var loose: LooseThings
var hand: PlayingHand
var front_door: FrontDoor
var page: ReadingPage
var bag: Satchel
var save_dir: String = "user://save"
var waits_on_the_title: bool = false

var _dreamt_for: float = 0.0
var _after_her_words: Callable = Callable()
var _beside_louise_for: float = 0.0
var _letter: LetterInHand
var _is_crossing: bool = false
var _pushes_the_door_since: float = 0.0
var _fade: ColorRect
var _bag_tag: BagTag
var _ducks: PondDucks

@onready var _world: SubViewport = $WorldView/World
@onready var _postman: Postman = $WorldView/World/Postman
@onready var _camera: FreeCamera = $WorldView/World/Camera


func _ready() -> void:
	_remember()
	_build_the_place()
	_welcome_the_postman()
	bank.cabin.guest = _postman
	_lay_the_papers()
	works.pond_filled.connect(story.louise_notices.bind("pond_full"))
	works.basket_arrived.connect(_hear_the_basket_arrive)
	works.wheel_started.connect(story.louise_notices.bind("wheel"))
	works.wheel_held.connect(story.louise_notices.bind("wheel_held"))
	works.water_missing.connect(story.louise_notices.bind("water_missing"))
	story.read_for_the_first_time.connect(func(_text_id: String) -> void: keep())
	if waits_on_the_title:
		_pose_for_the_painting()
	else:
		wake()


func wake() -> void:
	waits_on_the_title = false
	_postman.controlled = true
	_bag_tag.visible = not story.in_the_bag(works).is_empty()
	_camera.draw_near(DRAWS_NEAR_IN)
	ReadAloud.set_instruction("")
	capture_the_mouse()


func view() -> SubViewport:
	return _world


func _pose_for_the_painting() -> void:
	_postman.controlled = false
	_bag_tag.visible = false
	_camera.framing = FreeCamera.FROM_AFAR
	_sway(0.0)
	_camera.arrive()


func _sway(delta: float) -> void:
	_dreamt_for += delta
	_camera.look_from(ARRIVAL_YAW + SWAY * sin(_dreamt_for * TAU / SWAY_SECONDS), FreeCamera.FROM_AFAR["tilt"])


func _process(delta: float) -> void:
	works.advance(delta)
	var walker: Vector3 = _postman.global_position
	louise.live_beside(walker, delta)
	_ducks.visible = works.pond_level > DUCKS_NEED
	_ducks.position.y = works.pond_level
	if waits_on_the_title:
		_sway(delta)
		Sound.set_river_gain(RIVER_FROM_AFAR)
		return
	bank.let_nobody_climb_the_dry_island(walker)
	_let_louise_exclaim(walker)
	_let_louise_reach_for_the_letter(walker, delta)
	_hold_the_letters()
	_open_the_way_home()
	_look_at_what_is_at_hand()
	_let_the_door_give_way(walker, delta)
	_frame(Vector2(walker.x, walker.z))
	_let_the_place_sound(walker)
	if _goes_out_by_the_gate(walker) and is_free():
		leave_for_the_village()


func _goes_out_by_the_gate(walker: Vector3) -> bool:
	return walker.z > THROUGH_THE_GATE and bank.enclosure.gates[0].is_open() and not MillIndoors.is_indoors(Vector2(walker.x, walker.z))


func _open_the_way_home() -> void:
	if story.has(&"reply") and not bank.enclosure.gates[0].is_open():
		bank.enclosure.gates[0].open()


func _unhandled_input(event: InputEvent) -> void:
	if waits_on_the_title:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_camera.turn_with_the_mouse((event as InputEventMouseMotion).relative)
	elif event.is_action_pressed(&"interact") or is_click(event):
		act()
	elif event.is_action_pressed(&"map"):
		open_the_bag()
	elif event.is_action_pressed(&"cancel"):
		get_viewport().set_input_as_handled()
		pause_requested.emit()


static func is_click(event: InputEvent) -> bool:
	return event is InputEventMouseButton and event.pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT


func postman() -> Postman:
	return _postman


func is_free() -> bool:
	return not page.visible and not bag.visible and not _is_crossing and not bank.boat.is_stepping and not hand.is_busy


func act() -> void:
	if not is_free():
		return
	if _after_her_words.is_valid():
		_hear_the_end()
	elif bank.boat.is_boarded():
		bank.boat.leave()
	elif bank.swing.rider != null:
		bank.swing.let_go()
	elif _postman.seated:
		_postman.stand_up()
	else:
		_reach_out()


func _reach_out() -> void:
	var near: Curiosity = curiosities.at_hand(_postman.global_position)
	var is_worth_more_than_play: bool = near != null and not near.gives_way
	if not is_worth_more_than_play and hand.use():
		return
	if near != null:
		near.touch(_postman)


func read(text_id: String) -> void:
	story.read(text_id)
	_open(MillStory.pages_of(text_id))


func open_the_bag() -> void:
	if is_free():
		_hold_still()
		sound(&"rustle")
		bag.open(story.in_the_bag(works))


func look_in_the_bag_for(thing: StringName) -> void:
	if thing in story.in_the_bag(works):
		open_the_bag()
	else:
		sound(&"knock")


func pick_up(thing: StringName) -> void:
	story.note(thing)
	keep()
	await get_tree().create_timer(BENDS_FOR).timeout
	if is_free():
		_hold_still()
		bag.receive(thing, story.in_the_bag(works))


func use_from_the_bag(thing: StringName) -> void:
	var near: Curiosity = curiosities.at_hand(_postman.global_position)
	if thing == &"notebook":
		bag.close()
		open_the_notebook()
	elif near != null and curiosities.use(thing, near):
		bag.close()
	else:
		bag.fidget()


func open_the_notebook() -> void:
	var written: Array[Dictionary] = []
	var last: int = 0
	for text_id: String in story.already_read:
		last = written.size()
		written.append_array(MillStory.pages_of(text_id))
	_open(written, last)


func talk_to_louise() -> void:
	var had_the_letter: bool = story.has(&"letter_given")
	var had_replied: bool = story.has(&"reply")
	louise.say(story.louise_answers(works))
	if not had_the_letter:
		_after_her_words = read.bind("noe_letter")
	elif story.has(&"reply") and not had_replied:
		_after_her_words = read.bind("louise_letter")
	keep()


func board_the_boat(by: Postman) -> void:
	bank.boat.board(by)
	story.louise_notices("boat")


func ride_the_swing(by: Postman) -> void:
	hand.drop()
	bank.swing.carry(by)


func go_in() -> void:
	await _pass_the_door(front_door.go_in)


func go_out() -> void:
	await _pass_the_door(front_door.go_out)


func _pass_the_door(crossing: Callable) -> void:
	_is_crossing = true
	await crossing.call()
	_is_crossing = false


func _let_the_door_give_way(walker: Vector3, delta: float) -> void:
	var is_pushing: bool = is_free() and _postman.controlled and front_door.is_pushed_by(walker, _postman.walk_direction)
	_pushes_the_door_since = _pushes_the_door_since + delta if is_pushing else 0.0
	if _pushes_the_door_since > PUSHES_THE_DOOR_FOR:
		_pushes_the_door_since = 0.0
		if MillIndoors.is_indoors(Vector2(walker.x, walker.z)):
			go_out()
		else:
			go_in()


func leave_for_the_village() -> void:
	_is_crossing = true
	_postman.controlled = false
	_postman.walk_direction = Vector3.BACK
	keep()
	var dusk: Tween = create_tween()
	dusk.tween_property(_fade, "color:a", 1.0, 2.5)
	dusk.tween_callback(sound.bind(&"far_bell"))
	dusk.tween_interval(FAR_BELL_SECONDS)
	dusk.tween_callback(left.emit)


func keep() -> void:
	kept.emit()
	if save_dir != "":
		SaveStore.write_json(save_dir, MillStory.SAVE_FILE, {"story": story.to_dict(), "works": works.to_dict()})


func sound(noise: StringName) -> void:
	Sound.play_sfx(noise)


func capture_the_mouse() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _exit_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Speech.villager = Speech.READER
	Sound.stop_ambience()
	Sound.set_wheel_gain(0.0)
	Sound.hush_the_music(false)


func _remember() -> void:
	if save_dir == "":
		return
	var saved: Dictionary = SaveStore.read_json(save_dir, MillStory.SAVE_FILE)
	story.from_dict(saved.get("story", {}))
	works.from_dict(saved.get("works", {}))


func _build_the_place() -> void:
	bank = MillBank.new(works, story, ($WorldView/World/Camera/InkLines as MeshInstance3D).mesh.surface_get_material(0) as ShaderMaterial)
	bank.name = "Bank"
	_world.add_child(bank)
	indoors = MillIndoors.new(works, story)
	indoors.name = "Indoors"
	indoors.guest = _postman
	_world.add_child(indoors)
	_hang_the_front_door()
	_world.add_child(MillDaylight.new(story, $WorldView/World/Sun as DirectionalLight3D, ($WorldView/World/Environment as WorldEnvironment).environment))
	louise = Louise.new()
	louise.name = "Louise"
	louise.speech = Speech
	louise.may_wander = func() -> bool: return story.has(&"letter_given")
	if story.has(&"letter_given"):
		_send_louise_to_the_pond()
	else:
		louise.stand_at(MillRelief.on_ground(MillPlan.spot("louise_waits")), MillRelief.on_ground(MillPlan.spot("arrival")))
	_world.add_child(louise)
	_ducks = PondDucks.new()
	_ducks.name = "Ducks"
	_ducks.path = _around_the_island
	_ducks.keeps_clear = _clear_of_the_boat
	_world.add_child(_ducks)
	curiosities = MillCuriosities.new()
	curiosities.name = "Curiosities"
	_world.add_child(curiosities)
	curiosities.build(self)
	_scatter_the_small_things()


func _scatter_the_small_things() -> void:
	loose = LooseThings.new(LoosePlace.new(bank.waters), _postman)
	loose.name = "Loose"
	_world.add_child(loose)
	hand = PlayingHand.of(_postman, _camera, loose)
	hand.took.connect(func(_thing: LooseThing) -> void: sound(&"pickup"))
	var answers: LivingAnswers = LivingAnswers.around(self, loose)
	add_child(answers)
	_ducks.lure = answers.lure_for
	_ducks.came_to_see.connect(sound.bind(&"quack"))


func _hang_the_front_door() -> void:
	front_door = FrontDoor.new()
	front_door.indoors = indoors
	front_door.postman = _postman
	front_door.camera = _camera
	_world.add_child(front_door)
	front_door.hang(bank.get_node("House") as Node3D)
	front_door.crossed.connect(func() -> void:
		if story.has(&"letter_given"):
			_send_louise_to_the_pond())


func _walk_height_at(spot: Vector2) -> float:
	if MillIndoors.is_indoors(spot):
		return MillIndoors.floor_at(spot, _postman.global_position.y)
	return MillRelief.walk_height_at(spot) + FrontDoor.step_at(spot)


func _surface_at(spot: Vector2) -> float:
	if MillIndoors.is_indoors(spot):
		return MillStairs.RISE if _postman.global_position.y > MillStairs.RISE * 0.95 else 0.0
	return MillRelief.walk_height_at(spot) + bank.waters.depth_at(spot)


func _send_louise_to_the_pond() -> void:
	louise.stand_at(MillRelief.on_ground(MillPlan.spot("louise")), Vector3(MillPlan.island.x, 0.0, MillPlan.island.y))


func _welcome_the_postman() -> void:
	_postman.walk_height = _walk_height_at
	_postman.water_depth = func(spot: Vector2) -> float: return 0.0 if MillIndoors.is_indoors(spot) else bank.waters.depth_at(spot)
	_postman.rippled.connect(bank.waters.ripple_from)
	bank.boat.rippled.connect(bank.waters.ripple_from)
	bank.boat.stroked.connect(sound.bind(&"stroke"))
	_postman.splashed.connect(func() -> void: Stirring.shower(bank, _postman.global_position, SplashDroplets.WATER_BLUE, true))
	_postman.global_position = MillRelief.on_ground(MillPlan.spot("arrival"))
	_postman.character().face_at_once(Vector3.FORWARD)
	bank.flock.set_postman(_postman)
	_camera.target = _postman
	_camera.surface_at = _surface_at
	_camera.look_from(ARRIVAL_YAW, 0.16)
	_camera.arrive()
	_letter = LetterInHand.held_by(_postman.character())


func _lay_the_papers() -> void:
	page = ReadingPage.new()
	page.name = "Page"
	page.closed.connect(_go_on)
	add_child(page)
	bag = Satchel.new()
	bag.closed.connect(_go_on)
	bag.chosen.connect(use_from_the_bag)
	add_child(bag)
	_bag_tag = BagTag.new()
	add_child(_bag_tag)
	_fade = ColorRect.new()
	_fade.name = "Fade"
	_fade.color = Color(FADE_COLOR, 0.0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_fade)


func _open(written: Array[Dictionary], first: int = 0) -> void:
	_hold_still()
	sound(&"page")
	page.open(written, first)


func _hold_still() -> void:
	_postman.controlled = false
	_postman.walk_direction = Vector3.ZERO
	_camera.is_held = true


func _go_on() -> void:
	_camera.is_held = false
	_postman.controlled = not bank.boat.is_boarded() and bank.swing.rider == null
	_bag_tag.visible = not story.in_the_bag(works).is_empty()


func _hear_the_basket_arrive() -> void:
	if MillIndoors.is_indoors(Vector2(_postman.global_position.x, _postman.global_position.z)):
		sound(&"knock")


func _hear_the_end() -> void:
	var next: Callable = _after_her_words
	_after_her_words = Callable()
	next.call()


func _let_louise_exclaim(walker: Vector3) -> void:
	if _after_her_words.is_valid():
		if not louise.is_talking() and is_free():
			_hear_the_end()
	elif not story.has_met_louise() and walker.distance_to(louise.position) < LOUISE_CALLS_FROM:
		louise.say([story.louise_greets()])
	elif story.has_something_to_exclaim() and louise.hears(walker) and not louise.is_talking() and is_free():
		louise.say([story.exclaims()])
		keep()


func _let_louise_reach_for_the_letter(walker: Vector3, delta: float) -> void:
	var is_offered: bool = story.has_met_louise() and not story.has(&"letter_given") and not louise.is_talking() and is_free() and _postman.controlled
	var is_beside_her: bool = curiosities.of_kind(&"louise").is_at_hand(walker)
	_beside_louise_for = _beside_louise_for + delta if is_offered and is_beside_her else 0.0
	if _beside_louise_for > LOUISE_WAITS_FOR_THE_LETTER:
		talk_to_louise()


func _hold_the_letters() -> void:
	_letter.visible = (not story.has(&"letter_given") or story.has(&"reply")) and not bank.boat.is_boarded()
	louise.letter.visible = story.has(&"letter_given")


func _look_at_what_is_at_hand() -> void:
	var near: Curiosity = curiosities.at_hand(_postman.global_position) if is_free() and _postman.controlled and not _postman.seated else null
	var small: LooseThing = hand.worth_a_look() if near == null or near.gives_way else null
	if small != null:
		_postman.character().look_toward(small.global_position)
	elif near != null:
		_postman.character().look_toward(near.global_position)
	else:
		_postman.character().look_ahead()


func _frame(spot: Vector2) -> void:
	indoors.visible = MillIndoors.is_indoors(spot) or _is_crossing
	if MillIndoors.is_on_the_stairs(_postman.global_position):
		_camera.framing = FreeCamera.ON_THE_STAIRS
	elif MillIndoors.is_indoors(spot):
		_camera.framing = FreeCamera.INDOORS
	elif bank.boat.is_boarded() or _postman.seated:
		_camera.framing = FreeCamera.CONTEMPLATING
	elif bank.garden.is_under_a_willow(spot):
		_camera.framing = FreeCamera.UNDER_BRANCHES
	else:
		_camera.framing = FreeCamera.WALKING


func _let_the_place_sound(walker: Vector3) -> void:
	var spot: Vector2 = Vector2(walker.x, walker.z)
	var is_inside: bool = MillIndoors.is_indoors(spot)
	var river: float = 0.25 if is_inside else clampf(1.0 - minf(MillPlan.distance_to_river(spot), MillPlan.distance_to_spillway(spot) if works.flood > 0.5 else INF) / RIVER_CARRIES, 0.12, 1.0)
	Sound.start_ambience()
	Sound.set_river_gain(river)
	var closeness: float = 0.8 if is_inside else clampf(1.0 - spot.distance_to(MillPlan.spot("wheel")) / WHEEL_CARRIES, 0.0, 1.0)
	Sound.set_wheel_gain(closeness * works.wheel_speed / MillWorks.FULL_SPEED)
	Sound.hush_the_music(not story.has(&"last_word"))


func _around_the_island(share: float, when: float) -> Vector3:
	var spot: Vector2 = _island() + Vector2.from_angle(share * TAU + when * 0.12) * (MillPlan.island.z + 1.7 + share * 0.5)
	return Vector3(spot.x, 0.0, spot.y)


func _clear_of_the_boat(duck: Vector3, seconds: float) -> Vector3:
	var here: Vector2 = Vector2(duck.x, duck.z)
	var spot: Vector2 = bank.boat.let_pass(here, _island().direction_to(here), seconds)
	var shore_of_the_island: float = MillPlan.island.z + DUCKS_CLEAR_THE_ISLAND_BY
	if _island().distance_to(spot) < shore_of_the_island:
		spot = _island() + (_island().direction_to(spot) + _island().direction_to(spot).orthogonal() * seconds).normalized() * shore_of_the_island
	return Vector3(spot.x, duck.y, spot.y)


func _island() -> Vector2:
	return Vector2(MillPlan.island.x, MillPlan.island.y)
