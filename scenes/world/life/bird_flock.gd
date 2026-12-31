class_name BirdFlock
extends Node3D
## Une petite volée (#173) : elle arrive en volant, se pose sur des perchoirs, change de perchoir de
## temps en temps, et s'envole dès que le facteur passe à moins de `scare_distance` mètres d'elle.
## Indépendante de la place : on lui donne des perchoirs (des `Node3D` enfants du nœud `Perches`)
## et, pour qu'elle s'effraie, le facteur (`postman_path` ou `set_postman`).
##
## Aucune collision, aucune zone : la distance se mesure au sol (x, z), à chaque pas.

@export var postman_path: NodePath
## En deçà de cette distance au sol, le facteur fait fuir les oiseaux posés.
@export var scare_distance: float = 3.0
@export var count: int = 4
## Combien de secondes un oiseau reste posé avant de changer de perchoir.
@export var rest_seconds: float = 4.0
## D'où ils arrivent (décalage depuis leur perchoir) : ils traversent la place en volant.
@export var arrival_offset: Vector3 = Vector3(-9.0, 3.0, 0.0)
## Faux : la volée est déjà posée sur ses perchoirs au départ (une place où l'on arrive, #211).
@export var arrive_flying: bool = true
## Jusqu'où ils fuient, dans le ciel, quand aucun perchoir n'est libre.
@export var escape_distance: float = 10.0
@export var auto_step: bool = true

var birds: Array[Bird] = []
## Les perchoirs, en coordonnées du monde.
var perches: Array[Vector3] = []

var _postman: Node3D


func _ready() -> void:
	if not postman_path.is_empty():
		_postman = get_node_or_null(postman_path) as Node3D
	var holder: Node = get_node_or_null(^"Perches")
	if holder != null:
		for child: Node in holder.get_children():
			if child is Node3D:
				perches.append((child as Node3D).global_position)
	if perches.is_empty():
		return
	for i: int in count:
		var spot: int = _free_perch(Vector3.INF, i)
		if spot < 0:
			break
		var bird: Bird = Bird.new()
		bird.name = "Bird%d" % i
		add_child(bird)
		birds.append(bird)
		if not arrive_flying:
			bird.land_on(perches[spot], spot)
			continue
		bird.global_position = perches[spot] + arrival_offset + Vector3(0.0, 0.0, i * 0.7)
		bird.state = Bird.State.FLYING
		bird.fly_to(perches[spot], true, spot)


func _process(delta: float) -> void:
	if auto_step:
		step(delta)


## Le facteur (ou tout `Node3D` qui joue son rôle).
func set_postman(node: Node3D) -> void:
	_postman = node


func step(delta: float) -> void:
	var from: Vector3 = _postman.global_position if _postman != null else Vector3.INF
	for bird: Bird in birds:
		bird.step(delta)
		match bird.state:
			Bird.State.LANDED:
				if is_scary(from, bird.global_position):
					_take_off(bird, from)
				elif bird.rested >= rest_seconds:
					_move_on(bird, from)
			Bird.State.HOVERING:
				_move_on(bird, from)
			_:
				pass


func startle(spot: Vector3) -> void:
	for bird: Bird in birds:
		if bird.state == Bird.State.LANDED and is_scary(spot, bird.global_position):
			_take_off(bird, spot)


## Vrai quand `visitor` est à moins de `scare_distance` de `spot`, au sol.
func is_scary(visitor: Vector3, spot: Vector3) -> bool:
	if visitor == Vector3.INF:
		return false
	return Vector2(visitor.x - spot.x, visitor.z - spot.z).length() < scare_distance


## S'envole : vers le perchoir libre le plus loin du facteur, sinon dans le ciel, loin de lui.
func _take_off(bird: Bird, from: Vector3) -> void:
	var spot: int = _free_perch(from, 0, true, bird)
	if spot >= 0:
		bird.fly_to(perches[spot], true, spot)
		return
	var away: Vector3 = bird.global_position - from
	away.y = 0.0
	away = away.normalized() if away.length_squared() > 0.0001 else Vector3.RIGHT
	bird.fly_to(bird.global_position + away * escape_distance + Vector3.UP * 3.0, false)


## Change de perchoir (un perchoir libre, hors de portée du facteur) ; sinon il reste où il est.
func _move_on(bird: Bird, from: Vector3) -> void:
	var spot: int = _free_perch(from, 0, false, bird)
	if spot >= 0:
		bird.fly_to(perches[spot], true, spot)
	elif bird.state == Bird.State.LANDED:
		bird.rested = 0.0


## Un perchoir libre hors de portée du facteur. `farthest` : le plus loin de lui ; sinon le suivant
## dans l'ordre (déterministe) après celui de `bird`, ou à partir de `seed_index`.
func _free_perch(from: Vector3, seed_index: int, farthest: bool = false, bird: Bird = null) -> int:
	var taken: Dictionary = {}
	for other: Bird in birds:
		if other != bird and other.perch >= 0:
			taken[other.perch] = true
	var start: int = seed_index
	if bird != null and bird.perch >= 0:
		start = bird.perch + 1
	var best: int = -1
	var best_distance: float = -1.0
	for k: int in perches.size():
		var i: int = (start + k) % perches.size()
		if taken.has(i) or (bird != null and i == bird.perch):
			continue
		if is_scary(from, perches[i]):
			continue
		if not farthest:
			return i
		var distance: float = 0.0
		if from != Vector3.INF:
			distance = Vector2(from.x - perches[i].x, from.z - perches[i].z).length()
		if distance > best_distance:
			best_distance = distance
			best = i
	return best
