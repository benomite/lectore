class_name PostcardBoard
extends Node3D
## Le tableau des cartes postales du bureau de poste (docs/01 « Collectionner ») : chaque carte
## trouvée y est épinglée, chaque carte pas encore trouvée laisse un emplacement vide mais visible.
## À poser en enfant du bâtiment, le repère au pied, sur le sol : c'est un panneau de bois peint sur deux
## poteaux (`NoticeBoard`, #211), qui tient debout devant la façade. Formes simples, sans texte : les
## phrases se lisent à voix haute (`sentences`), affichées par la scène sur une étiquette nette
## (invariants n°3 et n°4).

## Deux colonnes : un panneau assez étroit pour tenir à côté de la porte du bureau de poste.
const COLUMNS: int = 2
const CELL: Vector2 = Vector2(0.52, 0.4)
const MARGIN: float = 0.12
## Distance (au sol) du facteur au tableau pour le lire.
const READ_RADIUS: float = 3.0
## Bois sombre d'un emplacement vide : un creux peint dans le panneau, jamais un trou blanc.
const EMPTY_SLOT: Color = Color(0.42, 0.3, 0.21)
## Le papier d'une carte épinglée (sur l'enduit de Gemini : un papier peint, pas un aplat blanc).
const CARD_PAPER: Color = Color(1.0, 0.97, 0.9)
## Les emplacements d'un tableau dont on ne connaît pas encore les cartes.
const DEFAULT_SLOTS: int = 4

## Ids des cartes épinglées, et des emplacements restés vides, dans l'ordre de `data/postcards.json`.
var pinned: Array[String] = []
var empty: Array[String] = []

var _texts: Array[String] = []


func _ready() -> void:
	# Avant de connaître les cartes (scène ouverte seule, tournée pas encore lancée), le panneau est
	# déjà là, debout, peint : jamais un rectangle blanc en l'air.
	if get_child_count() == 0:
		NoticeBoard.build(self, panel_size(DEFAULT_SLOTS))


## Taille (largeur, hauteur) du panneau qui porte `count` emplacements.
static func panel_size(count: int) -> Vector2:
	var rows: int = maxi(1, ceili(float(count) / COLUMNS))
	var columns: int = clampi(count, 1, COLUMNS)
	return Vector2(columns * CELL.x + MARGIN * 2.0, rows * CELL.y + MARGIN * 2.0)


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
	var face: Vector3 = NoticeBoard.build(self, panel_size(entries.size()))
	for i: int in entries.size():
		var id: String = str(entries[i]["id"])
		var slot := face + Vector3(
			(i % COLUMNS - (columns - 1) / 2.0) * CELL.x,
			((rows - 1) / 2.0 - floori(float(i) / COLUMNS)) * CELL.y,
			0.015
		)
		if found.has(id):
			var piece: Node3D = _card_piece(i)
			piece.name = "Card_%s" % id
			piece.position = slot
			add_child(piece)
			pinned.append(id)
			_texts.append(str(entries[i].get("text", "")))
		else:
			var hole: MeshInstance3D = NoticeBoard.part("Empty_%s" % id, Vector3(CELL.x - 0.1, CELL.y - 0.1, 0.02), EMPTY_SLOT)
			hole.position = slot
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


# Une carte : un rectangle de papier peint avec un « timbre » de couleur qui change d'une carte à l'autre.
func _card_piece(index: int) -> Node3D:
	var root := Node3D.new()
	root.add_child(NoticeBoard.part("Paper", Vector3(CELL.x - 0.1, CELL.y - 0.1, 0.03), CARD_PAPER))
	var colors: Array[Color] = [Palette.TERRACOTTA, Palette.RIVER_BLUE, Palette.OCHRE, Palette.LINDEN]
	var stamp: MeshInstance3D = NoticeBoard.part("Stamp", Vector3(0.12, 0.1, 0.01), colors[index % colors.size()])
	stamp.position = Vector3(0.11, 0.06, 0.02)
	root.add_child(stamp)
	return root
