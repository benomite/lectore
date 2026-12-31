class_name SoftLeather
extends RefCounted

const AROUND: int = 40
const RINGS: int = 10
const CORNERS: float = 4.5
const FLAP_LENGTH: float = 1.0
const FLAP_COLUMNS: int = 24


static func bulge(share: float) -> float:
	return 0.86 + 0.24 * sin(share * PI * 0.82)


static func pouch(size: Vector3, inward: float) -> ArrayMesh:
	var cloth: Callable = func(around: float, up: float) -> Vector3:
		var turn: float = around * TAU
		var out: Vector2 = Vector2(cos(turn), sin(turn))
		var square: float = pow(pow(absf(out.x), CORNERS) + pow(absf(out.y), CORNERS), -1.0 / CORNERS)
		var wide: float = size.x * 0.5 * (1.0 + 0.04 * sin(up * PI)) - inward
		var deep: float = size.z * 0.5 * bulge(up) - inward
		var sag: float = 0.05 * sin(turn * 2.0 + 0.6) * up + 0.08 * maxf(0.0, -out.y) * up
		return Vector3(out.x * square * wide, inward + up * (size.y - inward) + sag, out.y * square * deep)
	var sheet: SurfaceTool = _woven(cloth, AROUND, RINGS)
	_close_the_bottom(sheet, cloth)
	sheet.generate_normals()
	return sheet.commit()


static func flap(size: Vector3) -> ArrayMesh:
	var sheet: SurfaceTool = _woven(func(across: float, along: float) -> Vector3:
		var side: float = across * 2.0 - 1.0
		var rounded: float = 1.0 - pow(maxf(0.0, along - 0.7) / 0.3, 3.0) * 0.16
		return on_the_flap(along, 0.0) + Vector3(side * size.x * 0.48 * rounded, 0.04 * cos(side * 3.0) * along, 0.0), FLAP_COLUMNS, RINGS)
	sheet.generate_normals()
	return sheet.commit()


static func on_the_flap(along: float, above: float) -> Vector3:
	var lean: float = 0.35 + along * 0.55
	return Vector3(0.0, along * FLAP_LENGTH * cos(lean), -along * FLAP_LENGTH * sin(lean)) + Vector3(0.0, sin(lean), cos(lean)) * above


static func band(wide: float, line: PackedVector3Array) -> ArrayMesh:
	var sheet: SurfaceTool = _woven(func(across: float, along: float) -> Vector3:
		return line[roundi(along * (line.size() - 1))] + Vector3((across - 0.5) * wide, 0.0, 0.0), 2, line.size() - 1)
	sheet.generate_normals()
	return sheet.commit()


static func _woven(cloth: Callable, columns: int, rows: int) -> SurfaceTool:
	var sheet: SurfaceTool = SurfaceTool.new()
	sheet.begin(Mesh.PRIMITIVE_TRIANGLES)
	sheet.set_smooth_group(0)
	for row: int in rows:
		for column: int in columns:
			for corners: Array in [[Vector2(0, 0), Vector2(0, 1), Vector2(1, 1)], [Vector2(0, 0), Vector2(1, 1), Vector2(1, 0)]]:
				_both_faces(sheet, corners.map(func(step: Vector2) -> Vector3: return cloth.call((column + step.x) / columns, (row + step.y) / rows)))
	return sheet


static func _close_the_bottom(sheet: SurfaceTool, cloth: Callable) -> void:
	for i: int in AROUND:
		var from: Vector3 = cloth.call(float(i) / AROUND, 0.0)
		var to: Vector3 = cloth.call((i + 1.0) / AROUND, 0.0)
		_both_faces(sheet, [Vector3(0.0, from.y, 0.0), from, to])


static func _both_faces(sheet: SurfaceTool, triangle: Array) -> void:
	for group: int in 2:
		sheet.set_smooth_group(group)
		for corner: Vector3 in triangle:
			sheet.set_uv(Vector2(corner.x, corner.y))
			sheet.add_vertex(corner)
		triangle.reverse()
