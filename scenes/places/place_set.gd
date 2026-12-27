class_name PlaceSet
extends Node3D
## Le décor où se joue une livraison (#157) : la boulangerie, le bord de rivière, le jardin.
## Une scène de lieu garde trois choses : un plan de caméra (`Shot`), l'endroit où l'habitant se
## tient (`InhabitantSpot`) et le cadre de l'exercice (`exercise_frame`, en fractions de l'écran :
## l'interface de l'exercice s'y pose, le décor reste visible tout autour).
## Un décor provisoire (`placeholder`) se dessine en formes simples aux couleurs de `Palette`,
## tant que le vrai décor peint n'est pas livré (le vrai décor passe `placeholder` à faux).

## Cadrage de la caméra pendant la livraison.
@export_range(20.0, 75.0) var fov: float = 40.0
## Le cadre de l'exercice, en fractions de l'écran (x, y, largeur, hauteur).
@export var exercise_frame: Rect2 = Rect2(0.34, 0.12, 0.62, 0.76)
## Dessine le décor provisoire (sol, mur, silhouette de l'habitant).
@export var placeholder: bool = true
@export var floor_color: Color = Palette.LINDEN
@export var wall_color: Color = Palette.OCHRE

## Les peintures du village (assets/art/faces/, #197) que les décors reprennent pour leurs grandes
## surfaces (#259) : un décor peint comme la place, jamais un aplat de couleur.
const GRASS: Texture2D = preload("res://assets/art/faces/ground_grass_v1.png")
const EARTH: Texture2D = preload("res://assets/art/faces/ground_path_v1.png")
const PLANKS: Texture2D = preload("res://assets/art/faces/wall_wood_v1.png")
## Le ciel d'un décor dehors : un fond clair qui ferme l'image derrière le lieu.
const SKY: Color = Color("#DCEBF2")


func _ready() -> void:
	if placeholder:
		_build_placeholder()


## Le plan de la caméra, en coordonnées du monde.
func shot() -> Transform3D:
	return ($Shot as Marker3D).global_transform


## Où l'habitant se tient, en coordonnées du monde.
func inhabitant_spot() -> Vector3:
	return ($InhabitantSpot as Marker3D).global_position


## Pose le lieu à `origin` (loin du village, pour que les deux décors ne se mêlent pas).
func place_at(origin: Vector3) -> void:
	position = origin


func _build_placeholder() -> void:
	_add_box("Floor", Vector3(12, 0.2, 10), Vector3(0, -0.1, 1), floor_color)
	_add_box("Wall", Vector3(12, 4, 0.2), Vector3(0, 2, -3), wall_color)
	_add_box("Counter", Vector3(3, 1, 0.8), Vector3(1.8, 0.5, -2.2), Palette.SEPIA)
	var spot: Vector3 = ($InhabitantSpot as Marker3D).position
	var body := MeshInstance3D.new()
	body.name = "InhabitantFigure"
	var mesh := CapsuleMesh.new()
	mesh.radius = 0.4
	mesh.height = 1.7
	body.mesh = mesh
	body.material_override = _material(Palette.TERRACOTTA)
	body.position = spot + Vector3.UP * 0.85
	add_child(body)


func _add_box(piece_name: String, size: Vector3, at: Vector3, color: Color) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.name = piece_name
	var mesh := BoxMesh.new()
	mesh.size = size
	piece.mesh = mesh
	piece.material_override = _material(color)
	piece.position = at
	add_child(piece)
	return piece


## Le ciel d'un décor dehors, au fond : le plan de la caméra ne voit rien au-delà du lieu.
func _add_sky() -> MeshInstance3D:
	return _add_box("Sky", Vector3(40, 14, 0.2), Vector3(0, 6, -14), SKY)


## Peint une surface du décor avec une face aquarelle du village (`PaintedFace`) ; `painting` remplace
## la peinture par défaut de la sorte de face.
func _paint(piece: MeshInstance3D, kind: StringName, painting: Texture2D = null) -> MeshInstance3D:
	piece.material_override = PaintedFace.material(kind, painting)
	return piece


func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 1.0
	return material
