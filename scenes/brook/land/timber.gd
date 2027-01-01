class_name Timber
extends BrookPiece

const LOG_LONG: float = 1.5
const LOG_RADIUS: float = 0.15
const PLANK: Vector3 = Vector3(1.7, 0.5, 0.06)
const PEGS_AT: float = 0.68
const WATERTIGHT: float = 0.24

var is_log: bool = false


static func whole_log() -> Timber:
	var timber: Timber = _of(LOG_LONG, LOG_RADIUS * 2.0)
	timber.name = "Log"
	timber.is_log = true
	timber.add_child(Joinery.of(Joinery.WOOD, Joinery.DARK_OAK).pole(Vector3.LEFT * LOG_LONG * 0.5, Vector3.RIGHT * LOG_LONG * 0.5, LOG_RADIUS).built("Bark"))
	var ends: Joinery = Joinery.of(Joinery.PLASTER, Joinery.PALE_WOOD)
	for side: float in [-1.0, 1.0]:
		ends.pole(Vector3.RIGHT * side * LOG_LONG * 0.495, Vector3.RIGHT * side * LOG_LONG * 0.505, LOG_RADIUS * 0.86)
	timber.add_child(ends.built("Ends"))
	return timber


static func sawn_plank() -> Timber:
	var timber: Timber = _of(PLANK.x, PLANK.y)
	timber.name = "Plank"
	timber.add_child(Joinery.of(Joinery.WOOD, Joinery.PALE_WOOD).board(PLANK, Vector3.ZERO).built("Board"))
	return timber


func drive_pegs() -> void:
	if is_log or has_node(^"Pegs"):
		return
	var pegs: Joinery = Joinery.of(Joinery.WOOD, Joinery.OAK)
	for across: float in [-PEGS_AT, PEGS_AT]:
		for side: float in [-1.0, 1.0]:
			pegs.pole(Vector3(across, -PLANK.y * 0.5 - 0.3, side * 0.065), Vector3(across, PLANK.y * 0.5 + 0.1, side * 0.065), 0.032)
	var driven: MeshInstance3D = pegs.built("Pegs")
	add_child(driven)


func pull_pegs() -> void:
	if has_node(^"Pegs"):
		get_node(^"Pegs").free()


static func _of(long: float, high: float) -> Timber:
	var timber: Timber = Timber.new()
	timber.half_long = long * 0.5
	timber.tall = high
	timber.thick = WATERTIGHT
	timber.sits = high * 0.5
	return timber
