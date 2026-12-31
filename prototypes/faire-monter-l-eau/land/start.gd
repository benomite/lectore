class_name Start
extends RefCounted
## Ce qui attend le joueur : les bassins, les tas, et une machine a laquelle il manque ses godets.

const TERRACE_1: Vector3 = Vector3(0.0, 3.0, 6.4)
const TERRACE_2: Vector3 = Vector3(1.6, 7.0, -6.6)
const SPRING: Vector3 = Vector3(-19.0, 9.5, -13.0)
const LEVER: Vector3 = Vector3(-5.6, 0.8, 13.8)
const SHED: Vector3 = Vector3(-3.4, 3.0, 4.2)
const ARRIVAL: Vector3 = Vector3(-10.5, 0.8, 13.6)
const SPRING_FLOW: float = 1.1


static func waterworks() -> Waterworks:
	var works: Waterworks = Waterworks.new()
	works.basins = [Basin.new(TERRACE_1, 0.0, 26.0), Basin.new(TERRACE_2, 0.0, 45.0), Basin.new(SPRING, SPRING_FLOW, 0.0)]
	var rim: Vector3 = works.basins[0].rim()
	# la rigole du balancier
	var head: Vector3 = _stack(works, Vector3(-4.4, 0.0, 12.0), 2)
	_run(works, head, rim)
	# la machine a finir : roue dans la riviere, poulie en haut, corde sans godets
	var post: Vector3 = _stack(works, Vector3(4.6, 0.0, 11.9), 3)
	var pulley: Piece = works.add(Piece.pulley(post + Vector3.UP * Piece.HUB_ABOVE))
	var wheel: Piece = works.add(Piece.wheel(Vector3(5.4, Piece.WHEEL_HUB, 16.4)))
	works.add(Piece.rope(wheel, pulley))
	_run(works, post, rim)
	return works


static func piles() -> Array[Dictionary]:
	var made: Array[Dictionary] = []
	for entry: Array in [[Piece.Kind.BUCKETS, 7.2, 13.2, true], [Piece.Kind.GUTTER, -7.6, 12.4, true], [Piece.Kind.PROP, -9.0, 14.4, true],
			[Piece.Kind.GUTTER, 2.6, 3.0, true], [Piece.Kind.PROP, 4.0, 4.4, true],
			[Piece.Kind.WHEEL, -4.0, 6.6, false], [Piece.Kind.PULLEY, -2.4, 6.0, false], [Piece.Kind.ROPE, -1.2, 3.4, false], [Piece.Kind.BUCKETS, -4.2, 8.2, false]]:
		made.append({"kind": entry[0], "at": Hill.ground(Vector3(entry[1], 0.0, entry[2])), "open": entry[3]})
	return made


static func lever_pours_at() -> Vector3:
	return _stack_top(Vector3(-4.4, 0.0, 12.0), 2) + Vector3.UP * 0.5


static func _stack(works: Waterworks, foot: Vector3, count: int) -> Vector3:
	var at: Vector3 = Hill.ground(foot)
	for i: int in count:
		at = works.add(Piece.prop(at)).b
	return at


static func _stack_top(foot: Vector3, count: int) -> Vector3:
	return Hill.ground(foot) + Vector3.UP * Piece.PROP_HEIGHT * count


## Des rigoles bout a bout jusqu'au bassin, sur un etai si le sol est loin dessous.
static func _run(works: Waterworks, from: Vector3, to: Vector3) -> void:
	var count: int = ceili(from.distance_to(to) / Piece.GUTTER_REACH)
	var at: Vector3 = from
	for i: int in range(1, count + 1):
		var next: Vector3 = from.lerp(to, float(i) / count)
		works.add(Piece.gutter(at, next))
		at = next
