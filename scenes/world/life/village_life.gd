class_name VillageLife
extends Node3D

const CHIMNEY_OFFSET: Vector3 = Vector3(0.9, 0.0, -1.0)
const FLAG_BUILDING: String = "PostOffice"
const FLAG_OFFSET: Vector3 = Vector3(-1.2, 0.0, -1.0)
const WASHING_LINE_POSITION: Vector3 = Vector3(-21.5, 0.0, -4.0)
const DUCKS_POSITION: Vector3 = Vector3(38.0, 0.02, 3.0)
const DUCKS_SPOT: Vector3 = Vector3(36.0, 0.0, 6.5)
const BELL_POSITION: Vector3 = Vector3(9.5, 0.0, 2.2)
const SPOT_RADIUS: float = 2.4
const DUCKS_SPOT_RADIUS: float = 4.0
const SPLASH_HEIGHT: float = 0.7

var smokes: Array[ChimneySmoke] = []
var flag: WindFlag
var washing_line: WashingLine
var ducks: PondDucks
var bell_post: BellPost
var splash: SplashDroplets

var _spots: Dictionary = {}


func _ready() -> void:
	_spots = {
		&"fountain": {"position": SquareScenery.FOUNTAIN_POSITION, "radius": SPOT_RADIUS},
		&"bell_post": {"position": BELL_POSITION, "radius": SPOT_RADIUS},
		&"ducks": {"position": DUCKS_SPOT, "radius": DUCKS_SPOT_RADIUS},
	}
	for node: Node in get_parent().find_children("*", "", true, false):
		if node is HeroBuilding:
			_light_chimney(node as HeroBuilding)
	washing_line = _place(WashingLine.new(), "WashingLine", WASHING_LINE_POSITION) as WashingLine
	ducks = _place(PondDucks.new(), "Ducks", DUCKS_POSITION) as PondDucks
	bell_post = _place(BellPost.new(), "BellPost", BELL_POSITION) as BellPost
	splash = _place(SplashDroplets.new(), "Splash", SquareScenery.FOUNTAIN_POSITION + Vector3.UP * SPLASH_HEIGHT) as SplashDroplets


func spot_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	out.append_array(_spots.keys())
	return out


func spot_near(ground: Vector3) -> StringName:
	for id: StringName in _spots:
		var spot: Dictionary = _spots[id]
		var from_spot: Vector3 = ground - (spot["position"] as Vector3)
		if Vector2(from_spot.x, from_spot.z).length() <= float(spot["radius"]):
			return id
	return &""


func react(spot_id: StringName) -> void:
	match spot_id:
		&"fountain":
			splash.splash()
			_play(&"splash")
		&"bell_post":
			bell_post.ring()
			_play(&"bell_post")
		&"ducks":
			ducks.startle()
			_play(&"quack")


func _play(sound: StringName) -> void:
	var player: Node = get_node_or_null(^"/root/Sound")
	if player != null:
		player.call(&"play_sfx", sound)


func _light_chimney(building: HeroBuilding) -> void:
	var roof: Vector3 = Vector3.UP * building.height
	smokes.append(_place(ChimneySmoke.new(), "Smoke%s" % building.name, building.global_transform * (CHIMNEY_OFFSET + roof)) as ChimneySmoke)
	if building.name == FLAG_BUILDING:
		flag = _place(WindFlag.new(), "Flag", building.global_transform * (FLAG_OFFSET + roof)) as WindFlag


func _place(piece: Node3D, piece_name: String, at: Vector3) -> Node3D:
	piece.name = piece_name
	add_child(piece)
	piece.global_position = at
	return piece
