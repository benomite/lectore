class_name Waterworks
extends RefCounted
## Toute l'eau et toutes les forces, sans une image : un debit qui passe de piece en piece.
## L'eau descend seule ; pour monter il lui faut une roue dans la riviere, une corde et des godets.

const WHEEL_FORCE: float = 7.0
const FALLING_WATER_FORCE: float = 5.0
const BUCKET_FLOW: float = 0.2
const ROPE_WEIGHT: float = 0.4
const FASTEST: float = 1.0
const FILLS_IN: float = 0.7
const EMPTIES_IN: float = 1.6
const CATCH_ACROSS: float = 0.95
const HUB_DIPS_TO: float = 1.5

## Un filet d'eau qui tombe : [d'ou, vers ou, debit, perdu par terre].
var streams: Array[Dictionary] = []
var pieces: Array[Piece] = []
var basins: Array[Basin] = []
## Verse d'un coup par le balancier : ou, et combien par seconde.
var poured_by_hand: Dictionary = {}


func add(piece: Piece) -> Piece:
	pieces.append(piece)
	return piece


## Une piece sur laquelle une autre repose ne se reprend pas.
func can_take(piece: Piece) -> bool:
	return not leaning_on(piece)


func leaning_on(piece: Piece) -> bool:
	for other: Piece in pieces:
		if other == piece:
			continue
		if piece.turns() and other.kind == Piece.Kind.ROPE and (other.from == piece or other.to == piece):
			return true
		if piece.kind == Piece.Kind.PROP and _rests_on(other, piece.b) and not _held_by_another_prop(piece):
			return true
	return false


func take(piece: Piece) -> void:
	pieces.erase(piece)


func live(delta: float) -> void:
	streams.clear()
	_turn_the_wheels(delta)
	if not poured_by_hand.is_empty():
		_pour(poured_by_hand["at"], poured_by_hand["flow"], null)
	for basin: Basin in basins:
		if basin.overflow > 0.0:
			_spill(basin)
	for rope: Piece in pieces:
		if rope.kind == Piece.Kind.ROPE and rope.flow > 0.001:
			_pour(rope.pours_at(), rope.flow, null)
	for gutter: Piece in pieces:
		if gutter.kind == Piece.Kind.GUTTER:
			_run_along(gutter, delta)
	for basin: Basin in basins:
		basin.live(delta)


func _turn_the_wheels(delta: float) -> void:
	var seen: Array[Piece] = []
	for piece: Piece in pieces:
		if not piece.turns() or piece in seen:
			continue
		var tied: Array[Piece] = [piece]
		var ropes: Array[Piece] = []
		var next: int = 0
		while next < tied.size():
			for rope: Piece in pieces:
				if rope.kind == Piece.Kind.ROPE and not rope in ropes and (rope.from == tied[next] or rope.to == tied[next]):
					ropes.append(rope)
					for end: Piece in [rope.from, rope.to]:
						if not end in tied:
							tied.append(end)
			next += 1
		seen.append_array(tied)
		var force: float = 0.0
		for turning: Piece in tied:
			if turning.kind == Piece.Kind.WHEEL:
				force += WHEEL_FORCE if _in_the_river(turning) else turning.caught * FALLING_WATER_FORCE
		var load_to_lift: float = 0.0
		for rope: Piece in ropes:
			load_to_lift += ROPE_WEIGHT + rope.buckets * BUCKET_FLOW * rope.lift() * _share_of_water(rope, delta)
		var pace: float = 0.0 if force <= 0.0 else minf(FASTEST, force / maxf(load_to_lift, 0.01))
		for rope: Piece in ropes:
			rope.speed = lerpf(rope.speed, pace, minf(1.0, delta * 2.5))
			rope.travelled += rope.speed * delta
			_draw_water(rope, delta)
		for turning: Piece in tied:
			turning.speed = lerpf(turning.speed, pace, minf(1.0, delta * 2.5))
			turning.travelled += turning.speed * delta
	for piece: Piece in pieces:
		piece.caught = 0.0


func _share_of_water(rope: Piece, delta: float) -> float:
	return 1.0 if _water_under(rope.lower_wheel(), delta) > 0.01 else 0.15


func _draw_water(rope: Piece, delta: float) -> void:
	rope.flow = 0.0
	if rope.buckets == 0 or rope.lift() < 0.5:
		return
	var wanted: float = rope.buckets * BUCKET_FLOW * rope.speed
	var low: Piece = rope.lower_wheel()
	rope.flow = minf(wanted, _water_under(low, delta))
	if not _in_the_river(low):
		var basin: Basin = basin_beside(low.a)
		if basin != null:
			basin.volume = maxf(0.0, basin.volume - rope.flow * delta)


func _water_under(low: Piece, delta: float) -> float:
	if _in_the_river(low):
		return INF
	var basin: Basin = basin_beside(low.a)
	return low.caught if basin == null else basin.volume / delta


static func _in_the_river(turning: Piece) -> bool:
	return Hill.is_river(turning.a) and turning.a.y < HUB_DIPS_TO


## Le bassin ou plonge une corde dont la poulie est a cote.
func basin_beside(hub: Vector3) -> Basin:
	for basin: Basin in basins:
		if Vector2(hub.x - basin.at.x, hub.z - basin.at.z).length() < Basin.RADIUS + 0.9 and hub.y > basin.at.y - 0.3 and hub.y - basin.at.y < 2.3:
			return basin
	return null


func _spill(basin: Basin) -> void:
	var leading_away: Array[Piece] = []
	for gutter: Piece in pieces:
		if gutter.kind == Piece.Kind.GUTTER and _leads_away(gutter, basin.rim()):
			leading_away.append(gutter)
	for gutter: Piece in leading_away:
		_enter(gutter, basin.rim(), basin.overflow / leading_away.size())
	if leading_away.is_empty():
		var edge: Vector3 = basin.rim() + Vector3(0.0, 0.0, Basin.RADIUS)
		streams.append({"from": edge, "to": Hill.ground(edge + Vector3.BACK * 0.2), "flow": basin.overflow, "lost": basin.spring <= 0.0})


func _pour(from: Vector3, flow: float, out_of: Piece) -> void:
	var best: float = -INF
	var receiver: Variant = null
	var landing: Vector3 = Hill.ground(from)
	for piece: Piece in pieces:
		if piece == out_of:
			continue
		var spot: Vector3 = Vector3.INF
		if piece.kind == Piece.Kind.GUTTER:
			spot = _closest_across(piece.a, piece.b, from)
			if piece.outlet_from(spot).distance_to(from) < 0.3:
				continue
		elif piece.kind == Piece.Kind.WHEEL and not _in_the_river(piece) or piece.kind == Piece.Kind.PULLEY and _is_a_low_end(piece):
			spot = piece.a
		if spot != Vector3.INF and Vector2(spot.x - from.x, spot.z - from.z).length() < CATCH_ACROSS and spot.y < from.y + 0.12 and spot.y > best and spot.y > landing.y - 0.4:
			best = spot.y
			receiver = piece
	for basin: Basin in basins:
		if Vector2(basin.at.x - from.x, basin.at.z - from.z).length() < Basin.RADIUS + 0.35 and basin.rim().y < from.y + 0.2 and basin.rim().y - 0.3 > best:
			best = basin.rim().y - 0.3
			receiver = basin
	if receiver is Basin:
		(receiver as Basin).came_in += flow
		streams.append({"from": from, "to": Vector3(lerpf(from.x, receiver.at.x, 0.6), best, lerpf(from.z, receiver.at.z, 0.6)), "flow": flow, "lost": false})
	elif receiver is Piece and (receiver as Piece).kind == Piece.Kind.GUTTER:
		var into: Vector3 = _closest_across(receiver.a, receiver.b, from)
		if from.distance_to(into) > 0.2:
			streams.append({"from": from, "to": into, "flow": flow, "lost": false})
		_enter(receiver, into, flow)
	elif receiver is Piece:
		(receiver as Piece).caught += flow
		streams.append({"from": from, "to": receiver.a, "flow": flow, "lost": false})
	else:
		streams.append({"from": from, "to": landing, "flow": flow, "lost": true})


func _enter(gutter: Piece, into: Vector3, flow: float) -> void:
	gutter.entering += flow
	gutter.outlet = gutter.outlet_from(into)


## L'eau avance dans la rigole ; elle ne sort au bout que quand elle y est arrivee, et rien ne s'en perd en route.
func _run_along(gutter: Piece, delta: float) -> void:
	gutter.held += gutter.entering * delta
	gutter.entering = 0.0
	if gutter.held < 0.005:
		gutter.filled = maxf(0.0, gutter.filled - delta * FILLS_IN)
		gutter.flow = 0.0
		return
	gutter.filled = minf(1.0, gutter.filled + delta * FILLS_IN)
	gutter.flow = gutter.held * EMPTIES_IN
	if gutter.filled >= 0.99:
		gutter.held -= gutter.flow * delta
		_pour(gutter.outlet, gutter.flow, gutter)


static func _leads_away(gutter: Piece, rim: Vector3) -> bool:
	var near: Vector3 = gutter.a if gutter.a.distance_to(rim) < gutter.b.distance_to(rim) else gutter.b
	return near.distance_to(rim) < 0.3 and gutter.outlet_from(rim) != near


func _is_a_low_end(pulley: Piece) -> bool:
	for rope: Piece in pieces:
		if rope.kind == Piece.Kind.ROPE and rope.buckets > 0 and rope.lower_wheel() == pulley:
			return basin_beside(pulley.a) == null
	return false


static func _closest_across(a: Vector3, b: Vector3, to: Vector3) -> Vector3:
	var along: Vector2 = Vector2(b.x - a.x, b.z - a.z)
	var share: float = 0.0 if along.length_squared() < 0.0001 else Vector2(to.x - a.x, to.z - a.z).dot(along) / along.length_squared()
	return a.lerp(b, clampf(share, 0.0, 1.0))


static func _rests_on(piece: Piece, head: Vector3) -> bool:
	match piece.kind:
		Piece.Kind.PROP:
			return piece.a.distance_to(head) < 0.1
		Piece.Kind.GUTTER:
			return piece.a.distance_to(head) < 0.2 or piece.b.distance_to(head) < 0.2
		Piece.Kind.PULLEY, Piece.Kind.WHEEL:
			return piece.a.distance_to(head + Vector3.UP * Piece.HUB_ABOVE) < 0.1
	return false


func _held_by_another_prop(prop: Piece) -> bool:
	for other: Piece in pieces:
		if other != prop and other.kind == Piece.Kind.PROP and other.b.distance_to(prop.b) < 0.1:
			return true
	return false
