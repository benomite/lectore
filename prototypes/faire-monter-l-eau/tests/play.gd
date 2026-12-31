extends SceneTree
## Joue l'essai par la vraie boucle : marcher, viser avec la camera, appuyer. Aucune piece n'est posee en cachette.
## godot --headless --path . --fixed-fps 60 -s res://tests/play.gd

var main: Main
var failed: int = 0
var presses: int = 0


func _initialize() -> void:
	_play()


func _check(what: String, is_true: bool) -> void:
	failed += 0 if is_true else 1
	print(("  ok    " if is_true else "  ECHEC ") + what)


func _frames(count: int) -> void:
	for i: int in count:
		await process_frame


func _aim(at: Vector3, stand: Vector3) -> void:
	main.walker.position = Hill.ground(stand)
	for i: int in 30:
		var way: Vector3 = main.eye.position.direction_to(at)
		main.eye.yaw = atan2(-way.x, -way.z)
		main.eye.pitch = clampf(-asin(way.y), Eye.LOWEST, Eye.HIGHEST)
		await process_frame


## Se place a cote, vise et appuie ; dit si le geste attendu a eu lieu.
func _press(does: String, at: Vector3, stand: Vector3) -> void:
	await _aim(at, stand)
	if main._seen.get("does", "") != does or not main._seen.get("ok", false):
		_check("%s vers %s : %s" % [does, at, main._seen], false)
		return
	presses += 1
	main.act()
	await _frames(2)


func _grab(kind: int, near: Vector3) -> void:
	var best: Dictionary = {}
	for pile: Dictionary in main.hands.piles:
		if pile["kind"] == kind and pile["open"] and (best.is_empty() or pile["at"].distance_to(near) < best["at"].distance_to(near)):
			best = pile
	if best.is_empty():
		_check("aucun tas ouvert pour %s" % Piece.Kind.keys()[kind], false)
		return
	main.hands.let_go()
	await _press("grab", best["at"] + Vector3.UP * 0.4, best["at"] + Vector3(-0.6, 0.0, 1.9))
	_check("prend %s" % Piece.Kind.keys()[kind], main.hands.holding == kind)


func _play() -> void:
	main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(10)
	await _press("pull", Start.LEVER + Vector3.UP * 1.1, Start.LEVER + Vector3(-1.6, 0.0, 1.0))
	await _frames(420)
	_check("un coup de balancier fait fleurir (%.2f)" % main.works.basins[0].drunk, main.works.basins[0].bloom() * 54 >= 1.0)
	var rope: Piece
	for piece: Piece in main.works.pieces:
		if piece.kind == Piece.Kind.ROPE:
			rope = piece
	await _grab(Piece.Kind.BUCKETS, rope.a)
	for i: int in 6:
		await _press("place", rope.a.lerp(rope.b, 0.45), Vector3(7.4, 0.0, 14.0))
	_check("six godets accroches", rope.buckets == 6)
	await _frames(60 * 40)
	_check("les coffres sont ouverts", main._chests_open)
	await _cliff()
	await _frames(60 * 75)
	_check("la terrasse 2 est en fleurs (%.2f)" % main.works.basins[1].bloom(), main.works.basins[1].bloom() > 0.99)
	await _take_back()
	print("%d gestes. %s" % [presses, "TOUT PASSE" if failed == 0 else "ECHECS : %d" % failed])
	quit(failed)


func _cliff() -> void:
	var edge: Vector3 = Hill.ground(Vector3(8.7, 0.0, -7.0))
	await _grab(Piece.Kind.PROP, edge)
	await _press("place", edge, Vector3(6.6, 0.0, -6.0))
	var post: Vector3 = main.works.pieces.back().b
	await _grab(Piece.Kind.PULLEY, edge)
	await _press("place", post, Vector3(6.4, 0.0, -5.6))
	var pulley: Piece = main.works.pieces.back()
	_check("la poulie est sur l'etai", pulley.kind == Piece.Kind.PULLEY and pulley.a.distance_to(post) < 0.6)
	await _grab(Piece.Kind.WHEEL, edge)
	await _press("place", Vector3(13.7, -0.6, -7.0), Vector3(12.2, 0.0, -4.6))
	var wheel: Piece = main.works.pieces.back()
	await _grab(Piece.Kind.ROPE, edge)
	await _press("begin", pulley.a, Vector3(6.4, 0.0, -5.6))
	await _press("place", wheel.a, Vector3(8.4, 0.0, -5.2))
	var rope: Piece = main.works.pieces.back()
	_check("la corde relie les deux", rope.kind == Piece.Kind.ROPE)
	await _grab(Piece.Kind.BUCKETS, edge)
	for i: int in 6:
		await _press("place", rope.a.lerp(rope.b, 0.12), Vector3(7.6, 0.0, -5.4))
	await _grab(Piece.Kind.GUTTER, edge)
	await _press("begin", post, Vector3(6.4, 0.0, -5.0))
	var middle: Vector3 = Hill.ground(Vector3(5.2, 0.0, -6.9))
	await _press("place", middle, Vector3(5.6, 0.0, -4.6))
	var end: Vector3 = main.works.pieces.back().b
	await _press("begin", end, Vector3(4.4, 0.0, -4.4))
	await _press("place", main.works.basins[1].rim(), Vector3(3.4, 0.0, -4.0))


func _take_back() -> void:
	main.hands.let_go()
	main.hands.let_go()
	var last: Piece = main.works.pieces.back()
	var count: int = main.works.pieces.size()
	await _press("take", last.a.lerp(last.b, 0.5), Vector3(3.4, 0.0, -4.0))
	_check("une piece se reprend", main.works.pieces.size() == count - 1)
