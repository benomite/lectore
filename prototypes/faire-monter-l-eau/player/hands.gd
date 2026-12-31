class_name Hands
extends RefCounted
## Ce que le joueur tient, et ou cela irait se poser d'apres ce qu'il regarde. Aucune image ici.

signal picked_up
signal placed(piece: Piece)
signal taken(piece: Piece)

const REACH: float = 6.0
const GROUND_REACH: float = 5.0
const AIM_WIDTH: float = 0.16
const PILE_REACH: float = 3.2
const LEVER_REACH: float = 2.8

var works: Waterworks
## Les tas : [{kind, at, open}].
var piles: Array[Dictionary] = []
var lever: Vector3 = Vector3.INF
var holding: int = -1
var left: int = 0
## Premier bout deja pose d'une rigole (Vector3) ou d'une corde (Piece).
var begun: Variant = null

var _eye: Vector3
var _way: Vector3
var _body: Vector3


func _init(on: Waterworks) -> void:
	works = on


## Ce qui se passerait si on appuyait maintenant : {does, ok, a, b, piece, pile, bad}.
func look(eye: Vector3, way: Vector3, body: Vector3) -> Dictionary:
	_eye = eye
	_way = way.normalized()
	_body = body
	var pile: Dictionary = _pile_looked_at()
	if begun == null and not pile.is_empty():
		return {"does": "grab", "ok": true, "pile": pile}
	if holding < 0:
		return _look_with_empty_hands()
	match holding:
		Piece.Kind.PROP:
			return _place_a_prop()
		Piece.Kind.GUTTER:
			return _place_a_gutter()
		Piece.Kind.WHEEL, Piece.Kind.PULLEY:
			return _place_a_turning_piece()
		Piece.Kind.ROPE:
			return _tie_a_rope()
	return _hang_a_bucket()


func act(seen: Dictionary) -> void:
	if not seen.get("ok", false):
		return
	match seen["does"]:
		"grab":
			holding = seen["pile"]["kind"]
			left = Piece.ARMFUL[holding]
			picked_up.emit()
		"take":
			_take(seen["piece"])
		"begin":
			begun = seen["a"] if holding == Piece.Kind.GUTTER else seen["piece"]
			picked_up.emit()
		"place":
			_put(seen)


## Annule le bout commence, sinon range ce qu'on tient.
func let_go() -> void:
	if begun != null:
		begun = null
	else:
		holding = -1
		left = 0


func _put(seen: Dictionary) -> void:
	var made: Piece
	match holding:
		Piece.Kind.PROP:
			made = works.add(Piece.prop(seen["a"]))
		Piece.Kind.GUTTER:
			made = works.add(Piece.gutter(seen["a"], seen["b"]))
		Piece.Kind.WHEEL:
			made = works.add(Piece.wheel(seen["a"]))
		Piece.Kind.PULLEY:
			made = works.add(Piece.pulley(seen["a"]))
		Piece.Kind.ROPE:
			made = works.add(Piece.rope(begun, seen["piece"]))
		Piece.Kind.BUCKETS:
			made = seen["piece"]
			made.buckets += 1
	begun = null
	left -= 1
	if left <= 0:
		holding = -1
	placed.emit(made)


func _take(piece: Piece) -> void:
	if piece.kind == Piece.Kind.ROPE and piece.buckets > 0:
		holding = Piece.Kind.BUCKETS
		left = piece.buckets
		piece.buckets = 0
	else:
		works.take(piece)
		holding = piece.kind
		left = 1
	taken.emit(piece)


func _look_with_empty_hands() -> Dictionary:
	if lever != Vector3.INF and _body.distance_to(lever) < LEVER_REACH and _off_aim(lever + Vector3.UP) < 0.5:
		return {"does": "pull", "ok": true}
	var best: float = AIM_WIDTH
	var found: Piece = null
	for piece: Piece in works.pieces:
		var off: float = INF
		for i: int in 9:
			var spot: Vector3 = piece.a.lerp(piece.b, i / 8.0)
			if _near(spot):
				off = minf(off, _off_aim(spot))
		if piece.turns():
			off *= 0.6
		if off < best:
			best = off
			found = piece
	return {} if found == null else {"does": "take", "ok": works.can_take(found), "piece": found}


func _place_a_prop() -> Dictionary:
	var heads: Array[Vector3] = []
	for piece: Piece in works.pieces:
		if piece.kind == Piece.Kind.PROP and not works.leaning_on(piece):
			heads.append(piece.b)
	var head: Vector3 = _aimed_among(heads)
	var foot: Vector3 = _ground_looked_at() if head == Vector3.INF else head
	return {"does": "place", "ok": Hill.inside(foot), "a": foot, "b": foot + Vector3.UP * Piece.PROP_HEIGHT}


func _place_a_gutter() -> Dictionary:
	var spots: Array[Vector3] = _resting_spots()
	if begun == null:
		var start: Vector3 = _aimed_among(spots)
		if start == Vector3.INF:
			start = _ground_looked_at() + Vector3.UP * Piece.GUTTER_LEGS
		return {"does": "begin", "ok": Hill.inside(start), "a": start, "b": start}
	var one: Vector3 = begun
	var reachable: Array[Vector3] = []
	for spot: Vector3 in spots:
		if spot.distance_to(one) < Piece.GUTTER_REACH and spot.distance_to(one) > 0.6:
			reachable.append(spot)
	var other: Vector3 = _aimed_among(reachable)
	if other == Vector3.INF:
		other = _ground_looked_at()
		var across: Vector3 = Vector3(other.x - one.x, 0.0, other.z - one.z)
		other = Hill.ground(one + across.limit_length(Piece.GUTTER_REACH - 0.2)) + Vector3.UP * Piece.GUTTER_LEGS
	var bad: Vector3 = Hill.where_it_digs(one, other, 0.12)
	var length: float = one.distance_to(other)
	return {"does": "place", "ok": bad == Vector3.INF and length > 0.6 and length < Piece.GUTTER_REACH + 1.2, "a": one, "b": other, "bad": bad}


func _place_a_turning_piece() -> Dictionary:
	var hubs: Array[Vector3] = []
	for piece: Piece in works.pieces:
		if piece.kind == Piece.Kind.PROP and not _hub_taken(piece.b):
			hubs.append(piece.b)
	var head: Vector3 = _aimed_among(hubs)
	if head != Vector3.INF:
		return {"does": "place", "ok": true, "a": head + Vector3.UP * Piece.HUB_ABOVE}
	var foot: Vector3 = _ground_looked_at()
	if holding == Piece.Kind.WHEEL and Hill.is_river(foot):
		return {"does": "place", "ok": Hill.inside(foot), "a": Vector3(foot.x, Piece.WHEEL_HUB, foot.z)}
	return {"does": "place", "ok": Hill.inside(foot), "a": foot + Vector3.UP * (1.1 if holding == Piece.Kind.WHEEL else 0.8)}


func _tie_a_rope() -> Dictionary:
	var best: float = AIM_WIDTH * 1.5
	var found: Piece = null
	for piece: Piece in works.pieces:
		if piece.turns() and piece != begun and _off_aim(piece.a) < best and (begun != null or _near(piece.a)):
			best = _off_aim(piece.a)
			found = piece
	if begun == null:
		return {} if found == null else {"does": "begin", "ok": true, "a": found.a, "piece": found}
	var one: Piece = begun
	if found == null:
		return {"does": "place", "ok": false, "loose": true, "a": one.a, "b": _ground_looked_at() + Vector3.UP * 1.0}
	var bad: Vector3 = Hill.where_it_digs(one.a, found.a, 0.05)
	var free: bool = one.a.distance_to(found.a) <= Piece.ROPE_REACH and not _already_tied(one, found)
	return {"does": "place", "ok": bad == Vector3.INF and free, "a": one.a, "b": found.a, "piece": found, "bad": bad}


func _hang_a_bucket() -> Dictionary:
	var best: float = AIM_WIDTH * 1.3
	var found: Piece = null
	var where: Vector3 = Vector3.ZERO
	for piece: Piece in works.pieces:
		if piece.kind != Piece.Kind.ROPE or piece.buckets >= Piece.MOST_BUCKETS:
			continue
		for i: int in 25:
			var spot: Vector3 = piece.a.lerp(piece.b, i / 24.0)
			if _near(spot) and _off_aim(spot) < best:
				best = _off_aim(spot)
				found = piece
				where = spot
	return {} if found == null else {"does": "place", "ok": true, "a": where, "piece": found}


func _resting_spots() -> Array[Vector3]:
	var spots: Array[Vector3] = []
	for piece: Piece in works.pieces:
		if piece.kind == Piece.Kind.PROP:
			spots.append(piece.b)
		elif piece.kind == Piece.Kind.GUTTER:
			spots.append(piece.a)
			spots.append(piece.b)
	for basin: Basin in works.basins:
		spots.append(basin.rim())
	return spots


func _aimed_among(spots: Array[Vector3]) -> Vector3:
	var best: float = AIM_WIDTH
	var found: Vector3 = Vector3.INF
	for spot: Vector3 in spots:
		if _near(spot) and _off_aim(spot) < best:
			best = _off_aim(spot)
			found = spot
	return found


func _pile_looked_at() -> Dictionary:
	var best: float = 0.3
	var found: Dictionary = {}
	for pile: Dictionary in piles:
		var middle: Vector3 = pile["at"] + Vector3.UP * 0.4
		if not pile["open"] or _body.distance_to(pile["at"]) > PILE_REACH or _off_aim(middle) > best:
			continue
		if pile["kind"] == holding and left == Piece.ARMFUL[holding]:
			continue
		best = _off_aim(middle)
		found = pile
	return found


func _ground_looked_at() -> Vector3:
	var spot: Vector3 = _eye
	for i: int in 160:
		spot += _way * 0.2
		if spot.y < Hill.height(spot.x, spot.z):
			break
	var out: Vector3 = Vector3(spot.x - _body.x, 0.0, spot.z - _body.z).limit_length(GROUND_REACH)
	return Hill.ground(_body + out)


func _near(spot: Vector3) -> bool:
	return Vector2(spot.x - _body.x, spot.z - _body.z).length() < REACH


func _off_aim(spot: Vector3) -> float:
	return _way.angle_to(spot - _eye)


func _hub_taken(head: Vector3) -> bool:
	for piece: Piece in works.pieces:
		if piece.turns() and piece.a.distance_to(head + Vector3.UP * Piece.HUB_ABOVE) < 0.1 or piece.kind == Piece.Kind.PROP and piece.a.distance_to(head) < 0.1:
			return true
	return false


func _already_tied(one: Piece, other: Piece) -> bool:
	for piece: Piece in works.pieces:
		if piece.kind == Piece.Kind.ROPE and (piece.from == one and piece.to == other or piece.from == other and piece.to == one):
			return true
	return false
