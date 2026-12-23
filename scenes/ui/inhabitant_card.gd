class_name InhabitantCard
extends VBoxContainer
## L'habitant qui reçoit le colis (docs/01 « La tournée ») : son portrait aquarelle et son nom sur
## étiquette nette (WordLabel : le nom se lit à voix haute comme tout texte). Il réagit : un petit
## saut de joie quand l'enfant réussit, un hochement rieur quand il se trompe, jamais moqueur.
##
## Le portrait vient de `character.portrait` (assets/art/perso/). Tant que l'image n'existe pas,
## un rond de la couleur de l'habitant tient sa place : la scène ne dépend pas de l'art.

const PORTRAIT_SIZE: float = 220.0
const HOP_HEIGHT: float = 28.0
const TILT: float = 0.08

## L'habitant montré (data/characters/), {} si personne.
var character: Dictionary = {}
## Animations jouées depuis l'arrivée de cet habitant (les tests les comptent).
var happy_count: int = 0
var puzzled_count: int = 0

var _tween: Tween

## `Frame` tient la place dans la carte ; `Body` (portrait) bouge dans `Frame`, hors de la
## mise en page du conteneur.
@onready var _frame: Control = $Frame
@onready var _body: Control = $Frame/Body
@onready var _art: TextureRect = $Frame/Body/Art
@onready var _placeholder: Panel = $Frame/Body/Placeholder
@onready var _name_label: WordLabel = $Name


func _ready() -> void:
	visible = false
	_frame.custom_minimum_size = Vector2(PORTRAIT_SIZE, PORTRAIT_SIZE)
	_body.pivot_offset = Vector2(PORTRAIT_SIZE, PORTRAIT_SIZE) / 2.0
	# Ouverte seule (la scène est la racine : aperçu, capture), la carte montre un habitant au lieu
	# d'une image vide ; dans une manche, c'est la manche qui la montre.
	if get_parent() == get_tree().root:
		var villagers: Dictionary = ContextPicker.load_characters()
		var ids: Array = villagers.keys()
		ids.sort()
		if not ids.is_empty():
			show_inhabitant(villagers[ids[0]])


## Montre `data` (un habitant de data/characters/) ; un dictionnaire vide cache la carte.
func show_inhabitant(data: Dictionary) -> void:
	character = data
	happy_count = 0
	puzzled_count = 0
	_stop_animation()
	if data.is_empty():
		visible = false
		return
	_name_label.text = str(data.get("name", ""))
	var path: String = str(data.get("portrait", ""))
	var art: Texture2D = load(path) as Texture2D if path != "" and ResourceLoader.exists(path) else null
	_art.texture = art
	_art.visible = art != null
	_placeholder.visible = art == null
	var style := StyleBoxFlat.new()
	style.bg_color = Color(str(data.get("color", "#E9B96E")))
	style.set_corner_radius_all(int(PORTRAIT_SIZE / 2.0))
	_placeholder.add_theme_stylebox_override("panel", style)
	visible = true


func hide_card() -> void:
	_stop_animation()
	character = {}
	visible = false


func name_text() -> String:
	return _name_label.text if visible else ""


## Le vrai portrait est affiché (et non le rond de remplacement).
func has_portrait_art() -> bool:
	return visible and _art.visible


## Petit saut de joie : l'habitant remercie.
func celebrate() -> void:
	if not visible:
		return
	happy_count += 1
	_stop_animation()
	_tween = create_tween()
	for i: int in 2:
		_tween.tween_property(_body, "position:y", -HOP_HEIGHT, 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_tween.tween_property(_body, "position:y", 0.0, 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_tween.parallel().tween_property(_body, "scale", Vector2.ONE * 1.08, 0.28)
	_tween.tween_property(_body, "scale", Vector2.ONE, 0.2)


## Un hochement de tête amusé : l'habitant rit gentiment de l'erreur.
func wobble() -> void:
	if not visible:
		return
	puzzled_count += 1
	_stop_animation()
	_tween = create_tween()
	_tween.tween_property(_body, "rotation", TILT, 0.1)
	_tween.tween_property(_body, "rotation", -TILT, 0.16)
	_tween.tween_property(_body, "rotation", 0.0, 0.1)


func _stop_animation() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	if is_node_ready():
		_body.position.y = 0.0
		_body.rotation = 0.0
		_body.scale = Vector2.ONE
