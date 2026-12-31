extends SceneTree
## Trois machines differentes, posees par les memes gestes que le joueur, doivent arroser la terrasse 2.
## godot --headless --path . -s res://tests/solve.gd

var failed: int = 0


func _initialize() -> void:
	_start_is_sound()
	_walk_everywhere()
	_solve("par la falaise", _cliff)
	_solve("par la source", _spring)
	_solve("par etapes", _steps)
	print("ECHECS : %d" % failed if failed > 0 else "TOUT PASSE")
	quit(failed)


func _check(what: String, is_true: bool) -> void:
	if not is_true:
		failed += 1
	print(("  ok    " if is_true else "  ECHEC ") + what)


func _start_is_sound() -> void:
	print("depart")
	var works: Waterworks = Start.waterworks()
	for piece: Piece in works.pieces:
		if piece.kind == Piece.Kind.GUTTER or piece.kind == Piece.Kind.ROPE:
			var bad: Vector3 = Hill.where_it_digs(piece.a, piece.b, 0.12)
			_check("%s passe au-dessus du sol %s" % [Piece.Kind.keys()[piece.kind], bad if bad != Vector3.INF else ""], bad == Vector3.INF)
	_run(works, 30.0)
	_check("sans godets, rien ne monte", works.basins[0].drunk == 0.0)
	works.poured_by_hand = {"at": Start.lever_pours_at(), "flow": 1.2}
	_run(works, 6.0)
	works.poured_by_hand = {}
	_run(works, 3.0)
	_check("le balancier arrose la terrasse 1 (%.1f)" % works.basins[0].drunk, works.basins[0].drunk > 1.5)
	_example(works)
	var seconds: float = _until(works, 0, 1.0)
	_check("la machine d'exemple finit la terrasse 1 en %.0f s" % seconds, seconds < 90.0)


## On peut aller partout, et revenir de partout.
func _walk_everywhere() -> void:
	print("marcher")
	var there: Dictionary = _flood(false)
	var back: Dictionary = _flood(true)
	for place: Array in [["terrasse 1", Vector3(3.0, 0.0, 6.0)], ["terrasse 2", Vector3(5.0, 0.0, -8.0)], ["source", Vector3(-17.0, 0.0, -13.0)], ["riviere", Vector3(15.0, 0.0, -6.0)]]:
		_check("aller : " + place[0], there.has(_cell(place[1])))
	var stuck: int = 0
	for cell: Vector2i in there:
		if not back.has(cell):
			stuck += 1
	_check("nulle part ou rester coince (%d sur %d)" % [stuck, there.size()], stuck == 0)


func _cell(at: Vector3) -> Vector2i:
	return Vector2i(roundi(at.x * 2.0), roundi(at.z * 2.0))


func _flood(backwards: bool) -> Dictionary:
	var seen: Dictionary = {_cell(Start.ARRIVAL): true}
	var queue: Array[Vector2i] = [_cell(Start.ARRIVAL)]
	while not queue.is_empty():
		var at: Vector2i = queue.pop_back()
		for way: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next: Vector2i = at + way
			var here: float = Hill.height(at.x * 0.5, at.y * 0.5)
			var ahead: float = Hill.height(next.x * 0.5, next.y * 0.5)
			if not seen.has(next) and Hill.inside(Vector3(next.x * 0.5, 0.0, next.y * 0.5)) and (Walker.climbs(ahead, here, 0.5) if backwards else Walker.climbs(here, ahead, 0.5)):
				seen[next] = true
				queue.append(next)
	return seen


func _solve(title: String, build: Callable) -> void:
	print(title)
	var works: Waterworks = Start.waterworks()
	var hands: Hands = Hands.new(works)
	hands.piles = Start.piles()
	var gestures: int = build.call(works, hands)
	var seconds: float = _until(works, 1, 1.0)
	_check("la terrasse 2 est en fleurs en %.0f s, %d gestes" % [seconds, gestures], seconds < 240.0)
	if seconds >= 240.0:
		for piece: Piece in works.pieces:
			print("    %s a%s b%s godets%d debit%.2f vitesse%.2f" % [Piece.Kind.keys()[piece.kind], piece.a, piece.b, piece.buckets, piece.flow, piece.speed])
		for stream: Dictionary in works.streams:
			print("    ", stream)


func _example(works: Waterworks) -> void:
	for piece: Piece in works.pieces:
		if piece.kind == Piece.Kind.ROPE:
			piece.buckets = 6


## Regarde un point depuis la-haut et appuie, comme le ferait le joueur.
func _press(hands: Hands, kind: int, spot: Vector3, stand: Vector3 = Vector3.INF) -> void:
	hands.holding = kind
	hands.left = maxi(hands.left, 2)
	var body: Vector3 = Hill.ground(spot + Vector3(0.8, 0.0, 0.8)) if stand == Vector3.INF else stand
	var eye: Vector3 = spot + Vector3(1.0, 1.6, 1.4)
	var seen: Dictionary = hands.look(eye, spot - eye, body)
	if not seen.get("ok", false):
		failed += 1
		print("  ECHEC geste %s vers %s : %s" % [Piece.Kind.keys()[kind], spot, seen])
		hands.begun = null
		return
	hands.act(seen)


func _prop(hands: Hands, foot: Vector3, count: int) -> Vector3:
	var at: Vector3 = Hill.ground(foot)
	for i: int in count:
		_press(hands, Piece.Kind.PROP, at)
		at = hands.works.pieces.back().b
	return at


func _gutter(hands: Hands, a: Vector3, b: Vector3) -> void:
	_press(hands, Piece.Kind.GUTTER, a)
	_press(hands, Piece.Kind.GUTTER, b)


func _rope(hands: Hands, a: Vector3, b: Vector3, buckets: int) -> void:
	_press(hands, Piece.Kind.ROPE, a)
	_press(hands, Piece.Kind.ROPE, b, Hill.ground(a))
	for i: int in buckets:
		_press(hands, Piece.Kind.BUCKETS, a.lerp(b, 0.15))


func _cliff(works: Waterworks, hands: Hands) -> int:
	_press(hands, Piece.Kind.WHEEL, Hill.ground(Vector3(13.8, 0.0, -7.0)))
	var wheel: Piece = works.pieces.back()
	var post: Vector3 = _prop(hands, Vector3(8.6, 0.0, -7.0), 1)
	_press(hands, Piece.Kind.PULLEY, post)
	_rope(hands, wheel.a, works.pieces.back().a, 6)
	var middle: Vector3 = Hill.ground(Vector3(5.2, 0.0, -6.9)) + Vector3.UP * Piece.GUTTER_LEGS
	_gutter(hands, post, middle)
	_gutter(hands, middle, works.basins[1].rim())
	return 14


func _spring(works: Waterworks, hands: Hands) -> int:
	var from: Vector3 = works.basins[2].rim()
	var to: Vector3 = works.basins[1].rim()
	var at: Vector3 = from
	var steps: int = 7
	var gestures: int = 0
	for i: int in range(1, steps):
		var line: Vector3 = from.lerp(to, float(i) / steps)
		var foot: Vector3 = Hill.ground(line)
		var count: int = clampi(floori((minf(at.y - 0.05, line.y + 0.8) - foot.y) / Piece.PROP_HEIGHT), 0, 5)
		var next: Vector3 = _prop(hands, foot, count) if count > 0 else foot + Vector3.UP * Piece.GUTTER_LEGS
		_gutter(hands, at, next)
		at = next
		gestures += count + 2
	_gutter(hands, at, to)
	return gestures + 2


func _steps(works: Waterworks, hands: Hands) -> int:
	_example(works)
	_press(hands, Piece.Kind.PULLEY, Hill.ground(Vector3(1.6, 0.0, 6.4)))
	var low: Piece = works.pieces.back()
	var post: Vector3 = _prop(hands, Vector3(2.0, 0.0, -2.9), 1)
	_press(hands, Piece.Kind.PULLEY, post)
	var high: Piece = works.pieces.back()
	_rope(hands, low.a, high.a, 6)
	_gutter(hands, post, works.basins[1].rim())
	# la force : la poulie de la machine d'exemple entraine celle du bas
	for piece: Piece in works.pieces:
		if piece.kind == Piece.Kind.PULLEY and piece != low and piece != high:
			_rope(hands, low.a, piece.a, 0)
			break
	return 14


func _until(works: Waterworks, basin: int, bloom: float) -> float:
	var seconds: float = 0.0
	while works.basins[basin].bloom() < bloom - 0.001 and seconds < 600.0:
		works.live(0.05)
		seconds += 0.05
	return seconds


func _run(works: Waterworks, seconds: float) -> void:
	for i: int in int(seconds / 0.05):
		works.live(0.05)
