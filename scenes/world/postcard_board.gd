class_name PostcardBoard
extends Node3D
## Le tableau des cartes postales du bureau de poste (docs/01 « Collectionner ») : chaque carte
## trouvée y est épinglée, chaque carte pas encore trouvée laisse un emplacement vide mais visible.
## À poser en enfant du bâtiment. Formes simples, sans texte : les phrases se lisent à voix haute
## (`sentences`), affichées par la scène sur une étiquette nette (invariants n°3 et n°4).

const COLUMNS: int = 4
const CELL: Vector2 = Vector2(0.62, 0.46)
const MARGIN: float = 0.14
## Distance (au sol) du facteur au tableau pour le lire.
const READ_RADIUS: float = 3.0

## Ids des cartes épinglées, et des emplacements restés vides, dans l'ordre de `data/postcards.json`.
var pinned: Array[String] = []
var empty: Array[String] = []

var _texts: Array[String] = []


## Remplace le contenu : `found` (ids trouvés), `cards` (la liste de data/postcards.json).
func show_found(found: Array, cards: Array) -> void:
	for child: Node in get_children():
		child.free()
	pinned.clear()
	empty.clear()
	_texts.clear()
	var entries: Array[Dictionary] = []
	for card: Variant in cards:
		if card is Dictionary and str((card as Dictionary).get("id", "")) != "":
			entries.append(card as Dictionary)
	var rows: int = ceili(float(entries.size()) / COLUMNS)
	var columns: int = mini(entries.size(), COLUMNS)
	var size := Vector2(columns * CELL.x + MARGIN * 2.0, rows * CELL.y + MARGIN * 2.0)
	var backing: MeshInstance3D = _part(_box(Vector3(size.x, size.y, 0.06)), Vector3.ZERO, Palette.SEPIA)
	backing.name = "Backing"
	add_child(backing)
	for i: int in entries.size():
		var id: String = str(entries[i]["id"])
		var slot := Vector3(
			(i % COLUMNS - (columns - 1) / 2.0) * CELL.x,
			((rows - 1) / 2.0 - floori(float(i) / COLUMNS)) * CELL.y,
			0.05
		)
		if found.has(id):
			var piece: Node3D = _card_piece(i)
			piece.name = "Card_%s" % id
			piece.position = slot
			add_child(piece)
			pinned.append(id)
			_texts.append(str(entries[i].get("text", "")))
		else:
			var hole: MeshInstance3D = _part(_box(Vector3(CELL.x - 0.1, CELL.y - 0.1, 0.02)), slot, Palette.SEPIA.darkened(0.35))
			hole.name = "Empty_%s" % id
			add_child(hole)
			empty.append(id)


## Les phrases des cartes trouvées, dans l'ordre de `data/postcards.json`.
func sentences() -> Array[String]:
	return _texts.duplicate()


## Les phrases lues d'un trait, "" quand aucune carte n'est trouvée.
func reading() -> String:
	return " ".join(_texts)


func is_near(point: Vector3) -> bool:
	var to_board: Vector3 = point - global_position
	return Vector2(to_board.x, to_board.z).length() <= READ_RADIUS


# Une carte : un rectangle de papier avec un « timbre » de couleur qui change d'une carte à l'autre.
func _card_piece(index: int) -> Node3D:
	var root := Node3D.new()
	root.add_child(_part(_box(Vector3(CELL.x - 0.1, CELL.y - 0.1, 0.03)), Vector3.ZERO, Palette.PAPER))
	var colors: Array[Color] = [Palette.TERRACOTTA, Palette.RIVER_BLUE, Palette.OCHRE, Palette.LINDEN]
	root.add_child(_part(_box(Vector3(0.16, 0.12, 0.01)), Vector3(0.14, 0.08, 0.02), colors[index % colors.size()]))
	return root


func _part(mesh: Mesh, at: Vector3, color: Color) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = at
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 1.0
	instance.material_override = material
	return instance


func _box(size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh
