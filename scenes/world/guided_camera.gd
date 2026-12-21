class_name GuidedCamera
extends Camera3D
## Caméra guidée (docs/01, docs/04) : elle prend le plan de la dernière `CameraZone` où le facteur
## est entré et glisse vers lui en douceur. Aucune entrée joueur n'est lue ici : l'enfant ne gère que
## son personnage.

@export var target: Node3D
## Vitesse de glissement vers le plan (1/s) : plus haut, plus sec.
@export var smoothing: float = 3.0

## Zones qui contiennent le facteur, la plus récente en dernier.
var _zones: Array[CameraZone] = []
var _framed: bool = false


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
