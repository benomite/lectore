class_name Pompon
extends Node3D

const SHEET: Texture2D = preload("res://assets/art/perso/pompon_chat_sheet_v1.png")
const SIT: Texture2D = preload("res://assets/art/perso/pompon_chat_sit_v1.png")
const STANDING_SIZE: Vector2 = Vector2(1.17, 1.98)
const STANDING_GROUND: float = 1085.0 / 1152.0
const SITTING_SIZE: Vector2 = Vector2(0.607, 0.78)
const SITTING_GROUND: float = 0.94
const TROT_SPEED: float = 4.2
const STOP_SLACK: float = 0.5
const ARRIVAL_TOLERANCE: float = 0.05
const TROT_HOP: float = 0.06
const HOP_RATE: float = 14.0
const NEAR_RADIUS: float = 2.0
const PURR_SECONDS: float = 1.2
const PURR_SWAY: float = 0.12
const PURR_SWAY_RATE: float = 9.0
const HEAD_TILT: float = 0.3

var trotting: bool = false
var tilted: bool = false

var _purr_left: float = 0.0
var _time: float = 0.0
var _sprite: PaintedSprite


func _ready() -> void:
	_sprite = PaintedSprite.new()
	_sprite.name = "Painting"
	add_child(_sprite)
	_show_sitting()


func _process(delta: float) -> void:
	_time += delta
	var was_purring: bool = is_purring()
	_purr_left = maxf(0.0, _purr_left - delta)
	if was_purring and not is_purring():
		tilted = false
	_sprite.roll = (HEAD_TILT if tilted else 0.0) + (sin(_time * PURR_SWAY_RATE) * PURR_SWAY if is_purring() else 0.0)
	position.y = absf(sin(_time * HOP_RATE)) * TROT_HOP if trotting else 0.0


func trot_toward(goal: Vector3, keep: float, delta: float) -> void:
	var gap: Vector3 = Vector3(goal.x - global_position.x, 0.0, goal.z - global_position.z)
	var stop_at: float = keep + (ARRIVAL_TOLERANCE if trotting else STOP_SLACK)
	if gap.length() <= stop_at:
		_show_sitting()
		return
	var heading: Vector3 = gap.normalized()
	global_position += heading * minf(TROT_SPEED * delta, gap.length() - keep)
	_show_trotting(heading)


func is_near(ground: Vector3) -> bool:
	var to_cat: Vector3 = global_position - ground
	return Vector2(to_cat.x, to_cat.z).length() <= NEAR_RADIUS


func purr() -> void:
	_purr_left = PURR_SECONDS
	var player: Node = get_node_or_null(^"/root/Sound")
	if player != null:
		player.call(&"play_sfx", &"purr")


func is_purring() -> bool:
	return _purr_left > 0.0


func tilt_head() -> void:
	tilted = true


func _show_sitting() -> void:
	trotting = false
	_sprite.painting = SIT
	_sprite.size = SITTING_SIZE
	_sprite.ground = SITTING_GROUND
	_sprite.region = Rect2(0.0, 0.0, 1.0, 1.0)
	_sprite.flip_h = false


func _show_trotting(heading: Vector3) -> void:
	trotting = true
	var camera: Camera3D = get_viewport().get_camera_3d()
	var view_basis: Basis = camera.global_basis if camera != null else Basis.IDENTITY
	var shown: Dictionary = Postman.facing_view(heading, view_basis)
	_sprite.painting = SHEET
	_sprite.size = STANDING_SIZE
	_sprite.ground = STANDING_GROUND
	_sprite.region = Postman.SHEET_VIEWS[shown["view"]]
	_sprite.flip_h = shown["mirrored"]
