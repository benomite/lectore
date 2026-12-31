class_name StreamsView
extends Node3D
## L'eau qui tombe d'une piece a l'autre, et la terre mouillee la ou elle se perd.

const POOL: int = 24
const DRIES_IN: float = 6.0

var _falls: Array[MeshInstance3D] = []
var _splashes: Array[MeshInstance3D] = []
var _wet: Dictionary = {}
var _seconds: float = 0.0


func _ready() -> void:
	for i: int in POOL:
		_falls.append(Craft.tube(self, Vector3.ZERO, Vector3.UP, 0.5, Craft.WATER, 0.35))
		_splashes.append(Craft.ball(self, 0.5, Vector3.ZERO, Color(0.85, 0.93, 1.0, 0.75), 0.35))


func show_all(streams: Array[Dictionary], delta: float) -> void:
	_seconds += delta
	for i: int in POOL:
		var used: bool = i < streams.size()
		_falls[i].visible = used
		_splashes[i].visible = used
		if not used:
			continue
		var stream: Dictionary = streams[i]
		var from: Vector3 = stream["from"]
		var to: Vector3 = stream["to"]
		var wide: float = 0.1 + 0.16 * clampf(stream["flow"], 0.0, 1.6)
		var length: float = maxf(0.05, from.distance_to(to))
		_falls[i].transform = Craft.between(from, to).scaled_local(Vector3(wide, length, wide))
		var pulse: float = wide * (1.5 + 0.5 * sin(_seconds * 11.0 + i)) * (2.0 if stream["lost"] else 1.0)
		_splashes[i].transform = Transform3D(Basis.from_scale(Vector3(pulse, wide, pulse)), to)
		if stream["lost"]:
			_wet_the_ground(to, delta)
	for spot: Vector3 in _wet.keys():
		var patch: MeshInstance3D = _wet[spot]
		var size: float = patch.get_meta("size") - delta / DRIES_IN
		patch.set_meta("size", size)
		if size <= 0.0:
			patch.queue_free()
			_wet.erase(spot)
		else:
			patch.scale = Vector3(size, 1.0, size)


func _wet_the_ground(at: Vector3, delta: float) -> void:
	var spot: Vector3 = Vector3(snappedf(at.x, 0.5), 0.0, snappedf(at.z, 0.5))
	if not _wet.has(spot):
		var patch: MeshInstance3D = Craft.ball(self, 1.3, Hill.ground(at), Color(0.3, 0.27, 0.2, 0.45), 0.08)
		patch.basis = Basis.IDENTITY
		(patch.mesh as SphereMesh).height = 0.3
		patch.set_meta("size", 0.2)
		_wet[spot] = patch
	var grown: MeshInstance3D = _wet[spot]
	grown.set_meta("size", minf(1.0, grown.get_meta("size") + delta * 0.6))
