class_name MachineJoints
extends RefCounted

const PLAY: float = 0.05
const PLAY_AT_THE_ENDS: float = 0.15
const PLAY_ACROSS_THE_TEETH: float = 0.15


static func passed_on(from: MachinePart, to: MachinePart) -> float:
	if _are_end_to_end(from, to):
		return 1.0
	if from.is_toothed() and to.is_toothed():
		return _through_the_teeth(from, to)
	return 0.0


static func mesh_the_teeth(from: MachinePart, to: MachinePart) -> void:
	var contact: Array[Vector2] = _contact(from, to)
	if contact.is_empty():
		to.angle = from.angle
		return
	var pitch_from: float = TAU / from.teeth()
	var pitch_to: float = TAU / to.teeth()
	var tooth_passes: float = fposmod(bearing(from, contact[0]) - from.angle, pitch_from) / pitch_from
	var wanted: float = (0.5 + tooth_passes * signf(_through_the_teeth(from, to))) * pitch_to
	to.angle = bearing(to, contact[1]) - wanted


static func places_for(kind: StringName, beside: MachinePart) -> Array[MachinePart]:
	var places: Array[MachinePart] = []
	var guest: MachinePart = MachinePart.of(kind, Vector2.ZERO, beside.axis)
	for side: float in [-1.0, 1.0]:
		places.append(MachinePart.of(kind, beside.spot + beside.axis * side * (beside.half_length() + guest.half_length()), beside.axis))
	if beside.is_toothed() and guest.is_toothed():
		for side: float in [-1.0, 1.0]:
			var rim: Vector2 = beside.across() * side
			places.append(MachinePart.of(kind, beside.spot + rim * (beside.reach() + guest.reach()), beside.axis))
			for turn: float in [-1.0, 1.0]:
				places.append(MachinePart.of(kind, beside.spot + rim * beside.reach() + beside.axis * turn * guest.reach(), beside.across()))
	return places


static func overlap(one: MachinePart, other: MachinePart) -> bool:
	var slack: Vector2 = Vector2(0.02, 0.14)
	return one.footprint(slack).intersects(other.footprint(slack))


static func _are_end_to_end(one: MachinePart, other: MachinePart) -> bool:
	var gap: Vector2 = other.spot - one.spot
	return one.axis == other.axis and absf(gap.dot(one.across())) < PLAY and absf(absf(gap.dot(one.axis)) - one.half_length() - other.half_length()) < PLAY_AT_THE_ENDS


static func _through_the_teeth(from: MachinePart, to: MachinePart) -> float:
	var contact: Array[Vector2] = _contact(from, to)
	if contact.is_empty():
		return 0.0
	var geared: float = from.reach() / to.reach()
	if from.axis == to.axis:
		return -geared
	return -geared * signf(contact[0].dot(to.axis)) * signf(contact[1].dot(from.axis))


static func _contact(from: MachinePart, to: MachinePart) -> Array[Vector2]:
	var gap: Vector2 = to.spot - from.spot
	if from.axis == to.axis:
		var side: float = gap.dot(from.across())
		if absf(gap.dot(from.axis)) < PLAY_ACROSS_THE_TEETH and absf(absf(side) - from.reach() - to.reach()) < PLAY:
			return [from.across() * signf(side), -from.across() * signf(side)]
		return []
	var out: float = gap.dot(to.axis)
	var along: float = gap.dot(from.axis)
	if absf(absf(out) - from.reach()) < PLAY and absf(absf(along) - to.reach()) < PLAY:
		return [to.axis * signf(out), -from.axis * signf(along)]
	return []


static func bearing(part: MachinePart, toward: Vector2) -> float:
	return signf(toward.dot(part.across())) * PI * 0.5
