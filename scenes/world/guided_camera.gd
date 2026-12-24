class_name GuidedCamera
extends Camera3D
## Caméra guidée (docs/01, docs/04) : elle prend le plan de la dernière `CameraZone` où le facteur
## est entré et glisse vers lui en douceur. Aucune entrée joueur n'est lue ici : l'enfant ne gère que
## son personnage.

@export var target: Node3D
## Vitesse de glissement vers le plan (1/s) : plus haut, plus sec.
@export var smoothing: float = 3.0

## Vitesse de glissement vers (ou depuis) le décor d'une livraison : une seconde environ, sans écran noir.
@export var set_smoothing: float = 4.0

## Zones qui contiennent le facteur, la plus récente en dernier.
var _zones: Array[CameraZone] = []
var _framed: bool = false
var _in_set: bool = false
var _set_shot: Transform3D = Transform3D.IDENTITY
var _set_fov: float = 40.0


## La caméra glisse vers le plan d'un décor de livraison (#157) et y reste jusqu'à `leave_set`.
func enter_set(shot: Transform3D, shot_fov: float) -> void:
	_in_set = true
	_set_shot = shot
	_set_fov = shot_fov


## La caméra revient au plan de la zone où se tient le facteur : elle y glisse depuis le décor.
func leave_set() -> void:
	_in_set = false


func in_set() -> bool:
	return _in_set


func _ready() -> void:
	for node: Node in get_tree().get_nodes_in_group(CameraZone.GROUP):
		var zone: CameraZone = node as CameraZone
		zone.target_entered.connect(_on_target_entered)
		zone.target_exited.connect(_on_target_exited)


## Zone dont la caméra suit le plan, ou null avant la première entrée.
func zone() -> CameraZone:
	return _zones.back() if not _zones.is_empty() else null


func _on_target_entered(entered: CameraZone, body: Node3D) -> void:
	if body != target:
		return
	_zones.erase(entered)
	_zones.append(entered)


func _on_target_exited(exited: CameraZone, body: Node3D) -> void:
	if body == target:
		_zones.erase(exited)


func _physics_process(delta: float) -> void:
	if _in_set:
		var pull: float = 1.0 - exp(-set_smoothing * delta)
		global_transform = global_transform.interpolate_with(_set_shot, pull)
		fov = lerpf(fov, _set_fov, pull)
		return
	var current: CameraZone = zone()
	if current == null or target == null:
		return
	var shot: Transform3D = current.framing(target.global_position)
	if not _framed:
		# Premier plan : on s'y pose sans glisser depuis l'origine.
		global_transform = shot
		fov = current.fov
		_framed = true
		return
	var weight: float = 1.0 - exp(-smoothing * delta)
	global_transform = global_transform.interpolate_with(shot, weight)
	fov = lerpf(fov, current.fov, weight)
