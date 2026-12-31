class_name Keepsakes
extends CanvasLayer

signal closed

const OVER_THE_PAUSE: int = 21
const LINES_PATH: String = "res://data/round.json"
const VILLAGE_WORLD: PackedScene = preload("res://scenes/world/post_office_square.tscn")

var village_map: VillageMap
var album: PostcardAlbum
var stamp_album: StampAlbum

var _profile: Node
var _lines: Dictionary


func _init(profile: Node) -> void:
	name = "Keepsakes"
	layer = OVER_THE_PAUSE
	process_mode = Node.PROCESS_MODE_ALWAYS
	_profile = profile
	_lines = JSON.parse_string(FileAccess.get_file_as_string(LINES_PATH))["lines"]


func open_map() -> void:
	village_map = VillageMap.new()
	village_map.name = "Map"
	village_map.show_postman = false
	village_map.names = _lines["places"]
	var world: Node = VILLAGE_WORLD.instantiate()
	village_map.places = VillageMap.places_of(world)
	world.free()
	village_map.closed.connect(closed.emit)
	add_child(village_map)
	village_map.layer = layer
	village_map.open(_profile.known_places(), Vector2.ZERO)


func open_album() -> void:
	album = PostcardAlbum.new()
	album.name = "Album"
	album.closed.connect(closed.emit)
	add_child(album)
	album.set_texts(_lines["keepsakes_album"], _lines["album_back"])
	album.open(_profile.postcards_found, _profile.postcards())


func open_stamp_album() -> void:
	stamp_album = StampAlbum.new()
	stamp_album.name = "StampAlbum"
	stamp_album.closed.connect(closed.emit)
	add_child(stamp_album)
	stamp_album.set_texts(_lines["keepsakes_stamps"], _lines["album_objects"], _lines["album_back"])
	stamp_album.open(_profile.rewards, _profile.reward_catalogue())
