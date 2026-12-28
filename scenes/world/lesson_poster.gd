class_name LessonPoster
extends Node3D
## L'affiche de la leçon de la semaine (#340), au bureau de poste : un panneau de bois peint (`NoticeBoard`)
## où est punaisée une feuille aux lignes de couleur, sans aucun texte (invariant n°4). Devant elle, `interact`
## rouvre la leçon. Le repère est au pied, sur le sol, comme les autres tableaux.

const PANEL: Vector2 = Vector2(0.9, 0.74)
const SHEET: Vector2 = Vector2(0.72, 0.58)
const SHEET_PAPER: Color = Color(1.0, 0.97, 0.9)
## Distance (au sol) du facteur à l'affiche pour la lire.
const READ_RADIUS: float = 1.8
## Les lignes de la feuille : hauteur sur la feuille, longueur, couleur.
const MARKS: Array[Dictionary] = [
	{"y": 0.18, "length": 0.5, "color": Color(0.86, 0.45, 0.32)},
	{"y": 0.06, "length": 0.42, "color": Color(0.35, 0.55, 0.45)},
	{"y": -0.06, "length": 0.46, "color": Color(0.35, 0.55, 0.45)},
	{"y": -0.18, "length": 0.38, "color": Color(0.35, 0.55, 0.45)},
]


func _ready() -> void:
	var face: Vector3 = NoticeBoard.build(self, PANEL)
	var sheet: MeshInstance3D = NoticeBoard.part("Sheet", Vector3(SHEET.x, SHEET.y, 0.02), SHEET_PAPER)
	sheet.position = face + Vector3(0.0, 0.0, 0.01)
	add_child(sheet)
	for i: int in MARKS.size():
		var mark: Dictionary = MARKS[i]
		var line: MeshInstance3D = NoticeBoard.part("Mark%d" % i, Vector3(mark["length"], 0.05, 0.01), mark["color"] as Color)
		line.position = face + Vector3(-(SHEET.x - float(mark["length"])) * 0.4, float(mark["y"]), 0.025)
		add_child(line)


func is_near(point: Vector3) -> bool:
	var to_poster: Vector3 = point - global_position
	return Vector2(to_poster.x, to_poster.z).length() <= READ_RADIUS
