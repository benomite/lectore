extends Node3D
## Aperçu des faces peintes (#170) : une maison (boîte + prisme, via `Building`), un arbre (blob + tronc)
## et un sol, tous en matériau `PaintedFace`, sous un soleil chaud venu de la gauche. Les peintures sont
## celles de remplacement de `PaintedFace` (assets/art), en attendant celles de Gemini.


func _ready() -> void:
	_paint(^"Ground", PaintedFace.GROUND)
	_paint(^"Tree/Foliage", PaintedFace.FOLIAGE)
	_paint(^"Tree/Trunk", PaintedFace.WALL)
	_paint(^"Shed/Walls", PaintedFace.WALL)
	_paint(^"Shed/Roof", PaintedFace.ROOF)


func _paint(path: NodePath, kind: StringName) -> void:
	(get_node(path) as MeshInstance3D).set_surface_override_material(0, PaintedFace.material(kind))
