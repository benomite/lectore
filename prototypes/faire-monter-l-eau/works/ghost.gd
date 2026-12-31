class_name Ghost
extends Node3D
## Ce qui serait pose si l'on appuyait. Une goutte y glisse dans le sens ou l'eau irait.

const CAN: Color = Color(1.0, 0.98, 0.86, 0.6)
const CANNOT: Color = Color(0.78, 0.36, 0.26, 0.55)

var _shown: Array = []
var _body: Node3D
var _drop: MeshInstance3D
var _bump: MeshInstance3D
var _seconds: float = 0.0


func _ready() -> void:
	_drop = Craft.ball(self, 0.09, Vector3.ZERO, Craft.WATER)
	_bump = Craft.ball(self, 0.22, Vector3.ZERO, CANNOT)


func show_what(kind: int, seen: Dictionary, delta: float) -> void:
	_seconds += delta
	var bad: Vector3 = seen.get("bad", Vector3.INF)
	_bump.visible = bad != Vector3.INF
	if _bump.visible:
		_bump.position = Hill.ground(bad)
	var does: String = seen.get("does", "")
	var a: Vector3 = seen.get("a", Vector3.INF)
	var b: Vector3 = seen.get("b", a)
	var now: Array = [] if a == Vector3.INF or not does in ["place", "begin"] else [kind, does, a.snappedf(0.02), b.snappedf(0.02), seen["ok"]]
	if now != _shown:
		_shown = now
		_rebuild(kind, does, a, b, seen.get("ok", false))
	_drop.visible = kind == Piece.Kind.GUTTER and does == "place" and seen["ok"] and absf(a.y - b.y) > Piece.LEVEL
	if _drop.visible:
		_drop.position = (a if a.y > b.y else b).lerp(b if a.y > b.y else a, fmod(_seconds * 0.8, 1.0)) + Vector3.UP * 0.16


func _rebuild(kind: int, does: String, a: Vector3, b: Vector3, can: bool) -> void:
	if _body != null:
		_body.free()
		_body = null
	if _shown.is_empty():
		return
	_body = Node3D.new()
	add_child(_body)
	if does == "begin":
		Craft.ball(_body, 0.2, a, CAN)
	else:
		match kind:
			Piece.Kind.PROP:
				PieceView.prop(_body, a, b)
			Piece.Kind.GUTTER:
				PieceView.gutter(_body, a, b)
			Piece.Kind.WHEEL:
				PieceView.wheel(_body, a, Hill.river_way(a).cross(Vector3.UP) if Hill.is_river(a) else Vector3.BACK)
			Piece.Kind.PULLEY:
				PieceView.pulley(_body, a, Vector3.BACK)
			Piece.Kind.ROPE:
				PieceView.rope(_body, a, b)
			Piece.Kind.BUCKETS:
				PieceView.bucket(_body).position = a
	for part: Node in _body.find_children("*", "MeshInstance3D", true, false):
		(part as MeshInstance3D).material_override = Craft.paint(CAN if can else CANNOT)
		(part as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
