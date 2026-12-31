class_name VillagePainting
extends LivingPainting

const VILLAGE: PackedScene = preload("res://scenes/world/test_village.tscn")
const WORLD: String = "WorldView/World/PostOfficeSquare"

var village: Control = VILLAGE.instantiate()


func _init() -> void:
	super()
	name = "VillagePainting"


func _ready() -> void:
	(village.get_node("WorldView/World") as SubViewport).own_world_3d = true
	add_child(village)
	(village.get_node("WorldView") as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	village.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(village.get_node(WORLD + "/Postman") as Postman).controlled = false
	camera = village.get_node("WorldView/World").get_camera_3d()
