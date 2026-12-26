class_name Villager
extends Node3D
## Un habitant qui traverse la place (#173) : une aquarelle (`PaintedSprite`, comme le facteur) qui
## suit un `Path3D`, fait des pauses, puis boucle, repart en sens inverse ou quitte la scène par la
## rue. Indépendant de la place : on lui donne un chemin, c'est tout.
##
## Il est un simple `Node3D` : aucun corps, aucune forme de collision, aucune zone. Le facteur passe
## donc à travers sans jamais être arrêté, et rien ne peut déclencher une livraison.

## Ce qu'il fait au bout du chemin : `LOOP` reprend au début (chemin fermé : sans à-coup),
## `PING_PONG` revient sur ses pas, `LEAVE` disparaît (il sort par la rue) et émet `left`.
enum EndMode { LOOP, PING_PONG, LEAVE }

signal left
signal paused
signal resumed

## Le chemin suivi (un `Path3D` de la scène). Sans chemin, il reste où il est.
@export var path_node: NodePath
@export var speed: float = 1.2
@export var end_mode: EndMode = EndMode.LOOP
## Les distances (en mètres, le long du chemin) où il s'arrête un instant.
@export var pause_offsets: PackedFloat32Array = PackedFloat32Array()
@export var pause_seconds: float = 1.5
## Faux : il ne bouge que par `step` (aperçu et tests déterministes).
@export var auto_step: bool = true
## La peinture montrée : une villageoise (feuille de trois vues, mêmes tiers que le facteur), #197.
@export var painting: Texture2D = preload("res://assets/art/perso/villageoise_turnaround_v1.png")

## Distance parcourue sur le chemin.
var offset: float = 0.0
var is_paused: bool = false
var has_left: bool = false

var _direction: float = 1.0
var _pause_left: float = 0.0
var _next_pause: int = 0
var _sprite: PaintedSprite
var _facing: Vector3 = Vector3.RIGHT


func _ready() -> void:
	_sprite = PaintedSprite.new()
	_sprite.name = "Sprite"
	_sprite.painting = painting
	_sprite.size = Vector2(1.07, 1.8)
	_sprite.ground = 0.91
	_sprite.region = Postman.SHEET_VIEWS[&"side"]
	add_child(_sprite)
	var sorted: Array = Array(pause_offsets)
	sorted.sort()
	pause_offsets = PackedFloat32Array(sorted)
	_place()


func _process(delta: float) -> void:
	if auto_step:
		step(delta)


## Avance de `delta` secondes : marche, ou attend à une pause.
func step(delta: float) -> void:
	if has_left:
		return
	var length: float = path_length()
	if length <= 0.0:
		return
	if is_paused:
		_pause_left -= delta
		if _pause_left > 0.0:
			return
		is_paused = false
		resumed.emit()
	var travel: float = speed * delta
	while travel > 0.0 and not is_paused and not has_left:
		var to_pause: float = _distance_to_next_pause()
		var to_end: float = length - offset if _direction > 0.0 else offset
		var move: float = minf(travel, minf(to_pause, to_end))
		offset += move * _direction
		travel -= move
		if move >= to_end:
			_finish(length)
		elif move >= to_pause and to_pause < INF:
			_begin_pause()
	_place()


func path_length() -> float:
	var path: Path3D = _path()
	if path == null or path.curve == null:
		return 0.0
	return path.curve.get_baked_length()


## Où il est, sur le chemin, en coordonnées du monde.
func position_at(distance: float) -> Vector3:
	var path: Path3D = _path()
	if path == null or path.curve == null:
		return global_position
	return path.to_global(path.curve.sample_baked(distance, true))


func _path() -> Path3D:
	if path_node.is_empty():
		return null
	return get_node_or_null(path_node) as Path3D


func _distance_to_next_pause() -> float:
	while _next_pause < pause_offsets.size():
		var gap: float = (pause_offsets[_next_pause] - offset) * _direction
		if gap > 0.0:
			return gap
		_next_pause += 1
	return INF


func _begin_pause() -> void:
	_next_pause += 1
	is_paused = true
	_pause_left = pause_seconds
	paused.emit()


func _finish(length: float) -> void:
	match end_mode:
		EndMode.LOOP:
			offset = 0.0
			_next_pause = 0
		EndMode.PING_PONG:
			_direction = -_direction
			offset = clampf(offset, 0.0, length)
			_next_pause = _first_pause_ahead()
		EndMode.LEAVE:
			offset = length
			has_left = true
			visible = false
			left.emit()


## L'index de la première pause devant lui, dans son sens de marche.
func _first_pause_ahead() -> int:
	var i: int = 0
	if _direction > 0.0:
		while i < pause_offsets.size() and pause_offsets[i] <= offset:
			i += 1
		return i
	i = pause_offsets.size() - 1
	while i >= 0 and pause_offsets[i] >= offset:
		i -= 1
	return i if i >= 0 else pause_offsets.size()


func _place() -> void:
	var length: float = path_length()
	if length <= 0.0:
		return
	var here: Vector3 = position_at(offset)
	var ahead: Vector3 = position_at(clampf(offset + _direction * 0.2, 0.0, length))
	var heading: Vector3 = Vector3(ahead.x - here.x, 0.0, ahead.z - here.z)
	if heading.length_squared() > 0.0001:
		_facing = heading.normalized()
	global_position = here
	if _sprite != null:
		var camera: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
		var view_basis: Basis = camera.global_basis if camera != null else Basis.IDENTITY
		var shown: Dictionary = Postman.facing_view(_facing, view_basis)
		_sprite.region = Postman.SHEET_VIEWS[shown["view"]]
		_sprite.flip_h = shown["mirrored"]
