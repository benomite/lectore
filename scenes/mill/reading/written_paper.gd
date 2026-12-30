class_name WrittenPaper
extends RefCounted

const LINES: int = 6


static func of(size: Vector2, wash: Color) -> Node3D:
	var paper: Node3D = Node3D.new()
	paper.name = "Paper"
	paper.add_child(Joinery.of(Joinery.PLASTER, Color(1.08, 1.05, 0.98)).board(Vector3(size.x, 0.006, size.y), Vector3.ZERO).built("Sheet"))
	var ink: Joinery = Joinery.of(Joinery.PLASTER, wash.darkened(0.45))
	for i: int in LINES:
		var length: float = size.x * (0.72 if i % 3 != 2 else 0.45)
		ink.board(Vector3(length, 0.002, size.y * 0.022), Vector3((length - size.x * 0.76) * 0.5, 0.005, size.y * (0.12 * i - 0.3)))
	paper.add_child(ink.built("Lines"))
	return paper


static func notebook(cover: Color) -> Node3D:
	var book: Node3D = Node3D.new()
	book.name = "Notebook"
	book.add_child(Joinery.of(Joinery.PLASTER, cover).board(Vector3(0.5, 0.03, 0.36), Vector3(0.0, 0.015, 0.0)).built("Cover"))
	for side: float in [-1.0, 1.0]:
		var page: Node3D = of(Vector2(0.23, 0.32), Palette.OCHRE)
		page.position = Vector3(side * 0.12, 0.04, 0.0)
		page.rotation.z = side * 0.06
		book.add_child(page)
	return book
