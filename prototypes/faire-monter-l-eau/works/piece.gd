class_name Piece
extends RefCounted
## Une piece posee. Etai : a = pied, b = tete. Rigole : a et b = ses bouts. Roue, poulie : a = moyeu. Corde : from, to.

enum Kind { PROP, GUTTER, BUCKETS, WHEEL, PULLEY, ROPE }

const PROP_HEIGHT: float = 1.5
const GUTTER_REACH: float = 4.0
const ROPE_REACH: float = 15.0
## Une rigole a ses petits treteaux : posee par terre, elle passe a cette hauteur.
const GUTTER_LEGS: float = 0.5
## En dessous de ce denivele elle est a plat : l'eau file vers l'autre bout.
const LEVEL: float = 0.12
const HUB_ABOVE: float = 0.45
const WHEEL_HUB: float = 0.55
const MOST_BUCKETS: int = 8
const ARMFUL: Dictionary = {Kind.PROP: 4, Kind.GUTTER: 4, Kind.BUCKETS: 6, Kind.WHEEL: 1, Kind.PULLEY: 2, Kind.ROPE: 2}

var kind: Kind
var a: Vector3
var b: Vector3
var from: Piece
var to: Piece
var buckets: int = 0

var flow: float = 0.0
var filled: float = 0.0
var entering: float = 0.0
var held: float = 0.0
var outlet: Vector3 = Vector3.ZERO
var speed: float = 0.0
var caught: float = 0.0
var travelled: float = 0.0


static func prop(foot: Vector3) -> Piece:
	return _of(Kind.PROP, foot, foot + Vector3.UP * PROP_HEIGHT)


static func gutter(one_end: Vector3, other_end: Vector3) -> Piece:
	return _of(Kind.GUTTER, one_end, other_end)


static func wheel(hub: Vector3) -> Piece:
	return _of(Kind.WHEEL, hub, hub)


static func pulley(hub: Vector3) -> Piece:
	return _of(Kind.PULLEY, hub, hub)


static func rope(one: Piece, other: Piece) -> Piece:
	var made: Piece = _of(Kind.ROPE, one.a, other.a)
	made.from = one
	made.to = other
	return made


static func _of(of_kind: Kind, one: Vector3, other: Vector3) -> Piece:
	var made: Piece = Piece.new()
	made.kind = of_kind
	made.a = one
	made.b = other
	return made


func turns() -> bool:
	return kind == Kind.WHEEL or kind == Kind.PULLEY


func top() -> Vector3:
	return a if a.y >= b.y else b


func foot() -> Vector3:
	return b if a.y >= b.y else a


func outlet_from(into: Vector3) -> Vector3:
	if absf(a.y - b.y) > LEVEL:
		return foot()
	return a if into.distance_to(a) > into.distance_to(b) else b


func upper_wheel() -> Piece:
	return from if from.a.y >= to.a.y else to


func lower_wheel() -> Piece:
	return to if from.a.y >= to.a.y else from


func lift() -> float:
	return absf(from.a.y - to.a.y)


func pours_at() -> Vector3:
	return upper_wheel().a + Vector3.DOWN * 0.15
