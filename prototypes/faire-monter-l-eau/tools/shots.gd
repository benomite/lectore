extends SceneTree
## Photographie l'essai a des moments choisis. xvfb-run godot --path . --fixed-fps 60 -s res://tools/shots.gd -- <dossier>


var out: String


func _initialize() -> void:
	out = OS.get_cmdline_user_args()[0]
	root.size = Vector2i(1280, 800)
	_play()


func _shot(name: String) -> void:
	RenderingServer.render_loop_enabled = true
	for i: int in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(name + ".png"))


func _wait(frames: int) -> void:
	# Le dessin est coupe pendant l'attente : exige --fixed-fps 60, a retirer si le jeu recoit des particules GPU.
	RenderingServer.render_loop_enabled = false
	for i: int in frames:
		await process_frame


func _stand(main: Main, at: Vector3, look_at: Vector3) -> void:
	main.walker.position = Hill.ground(at)
	main.eye._focus = main.walker.position
	var way: Vector3 = look_at - (main.walker.position + Vector3.UP * 1.9)
	main.eye.yaw = atan2(-way.x, -way.z)
	main.eye.pitch = clampf(-atan2(way.y, Vector2(way.x, way.z).length()), Eye.LOWEST, Eye.HIGHEST)
	main.walker.face(way)


func _live(main: Main, seconds: float) -> void:
	for i: int in int(seconds / 0.05):
		main.works.live(0.05)


func _play() -> void:
	var main: Main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _wait(6)
	await _shot("1-arrivee")
	_stand(main, Vector3(-6.0, 0.0, 15.0), Vector3(-2.0, 3.5, 8.0))
	main._pulling = 1.45
	await _wait(1)
	await _shot("2-balancier")
	_stand(main, Vector3(8.0, 0.0, 14.6), Vector3(4.4, 3.0, 13.4))
	main.hands.holding = Piece.Kind.BUCKETS
	main.hands.left = 6
	await _wait(4)
	await _shot("3-godets")
	for piece: Piece in main.works.pieces:
		if piece.kind == Piece.Kind.ROPE:
			piece.buckets = 6
	main.hands.holding = -1
	_live(main, 14.0)
	_stand(main, Vector3(7.5, 0.0, 12.4), Vector3(2.0, 3.6, 8.0))
	await _wait(50)
	await _shot("4-machine")
	main.hands.holding = Piece.Kind.GUTTER
	main.hands.left = 3
	_stand(main, Vector3(-14.0, 0.0, -8.5), Vector3(-13.6, 7.2, -11.6))
	main.hands.begun = Vector3(-16.6, 9.9, -12.6)
	await _wait(4)
	await _shot("5-rigole")
	main.hands.let_go()
	main.hands.let_go()

	Builder.cliff(main)
	_live(main, 60.0)
	_stand(main, Vector3(10.4, 0.0, 2.5), Vector3(9.0, 7.0, -6.0))
	await _wait(260)
	await _shot("6-falaise")
	_stand(main, Vector3(-3.2, 0.0, -4.5), Vector3(4.0, 7.4, -8.0))
	await _wait(3)
	await _shot("7-terrasse-2")
	quit()


class Builder:
	static func cliff(main: Main) -> void:
		var works: Waterworks = main.works
		var wheel: Piece = works.add(Piece.wheel(Vector3(13.8, Piece.WHEEL_HUB, -7.0)))
		var post: Piece = works.add(Piece.prop(Hill.ground(Vector3(8.6, 0.0, -7.0))))
		var pulley: Piece = works.add(Piece.pulley(post.b + Vector3.UP * Piece.HUB_ABOVE))
		works.add(Piece.rope(wheel, pulley)).buckets = 6
		var middle: Vector3 = Hill.ground(Vector3(5.2, 0.0, -6.9)) + Vector3.UP * Piece.GUTTER_LEGS
		works.add(Piece.gutter(post.b, middle))
		works.add(Piece.gutter(middle, works.basins[1].rim()))
