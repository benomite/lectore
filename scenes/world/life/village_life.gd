class_name VillageLife
extends Node3D

const CHIMNEY_OFFSET: Vector3 = Vector3(0.9, 0.0, -1.0)
const FLAG_BUILDING: String = "PostOffice"
const FLAG_OFFSET: Vector3 = Vector3(-1.2, 0.0, -1.0)
const WASHING_LINE_POSITION: Vector3 = Vector3(-27.2, 0.0, -9.6)
const BELL_POSITION: Vector3 = Vector3(-9.2, 0.0, -5.4)
const SPLASH_HEIGHT: float = 0.7

var smokes: Array[ChimneySmoke] = []
var flag: WindFlag
var washing_line: WashingLine
var ducks: PondDucks
var bell_post: BellPost
var splash: SplashDroplets


func _ready() -> void:
	for node: Node in get_parent().find_children("*", "", true, false):
		if node is HeroBuilding:
			_light_chimney(node as HeroBuilding)
	washing_line = _place(WashingLine.new(), "WashingLine", VillageRelief.on_ground(WASHING_LINE_POSITION)) as WashingLine
	var pond: Vector2 = VillagePlan.POND.get_center()
	ducks = _place(PondDucks.new(), "Ducks", Vector3(pond.x, VillageRelief.POND_LEVEL, pond.y)) as PondDucks
	bell_post = _place(BellPost.new(), "BellPost", VillageRelief.on_ground(BELL_POSITION)) as BellPost
	splash = _place(SplashDroplets.new(), "Splash", SquareScenery.FOUNTAIN_POSITION + Vector3.UP * SPLASH_HEIGHT) as SplashDroplets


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
