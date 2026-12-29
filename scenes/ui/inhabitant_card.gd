class_name InhabitantCard
extends VBoxContainer
## L'habitant qui reçoit le colis (docs/01 « La tournée ») : son portrait aquarelle et son nom sur
## étiquette nette (WordLabel : le nom se lit à voix haute comme tout texte). Pendant la livraison, il se
## tient à côté de l'exercice et réagit (#260) : un petit saut et son visage ravi quand l'enfant réussit,
## un hochement et sa tête perplexe et drôle quand il se trompe, jamais triste ni fâché ; puis il
## reprend son visage neutre.
##
## Les visages viennent de `InhabitantLook` (assets/art/perso/). Tant que le portrait n'existe pas,
## un rond de la couleur de l'habitant tient sa place : la scène ne dépend pas de l'art.

## La place du portrait : les peintures sont en buste, plus hautes que larges.
const PORTRAIT_SIZE: Vector2 = Vector2(320.0, 440.0)
## La bande de l'écran, à gauche, qui reste à l'habitant : rien d'autre ne la recouvre quand il est là.
const PORTRAIT_ZONE_WIDTH: float = 400.0
const NAME_FONT: int = 32
const HOP_HEIGHT: float = 28.0
const TILT: float = 0.08
## Combien de temps il garde le visage de sa réaction avant de revenir au neutre.
const REACTION_SECONDS: float = 1.6

## L'habitant montré (data/characters/), {} si personne.
var character: Dictionary = {}
## Le visage montré : `InhabitantLook.NEUTRAL`, `HAPPY` ou `PUZZLED`.
var expression: StringName = InhabitantLook.NEUTRAL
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
	_frame.custom_minimum_size = PORTRAIT_SIZE
	_name_label.set_font_size(NAME_FONT)
	_name_label.max_width = PORTRAIT_ZONE_WIDTH
	_body.pivot_offset = PORTRAIT_SIZE / 2.0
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
	_show_face(InhabitantLook.NEUTRAL)
	_art.visible = _art.texture != null
	_placeholder.visible = _art.texture == null
	var style := StyleBoxFlat.new()
	style.bg_color = Color(str(data.get("color", "#E9B96E")))
	style.set_corner_radius_all(int(minf(PORTRAIT_SIZE.x, PORTRAIT_SIZE.y) / 2.0))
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


## La peinture montrée en ce moment, null sans portrait.
func face_texture() -> Texture2D:
	return _art.texture


## Petit saut de joie, visage ravi : l'habitant remercie.
func celebrate() -> void:
	if not visible:
		return
	happy_count += 1
	_stop_animation()
	_show_face(InhabitantLook.HAPPY)
	_tween = create_tween()
	for i: int in 2:
		_tween.tween_property(_body, "position:y", -HOP_HEIGHT, 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_tween.tween_property(_body, "position:y", 0.0, 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_tween.parallel().tween_property(_body, "scale", Vector2.ONE * 1.08, 0.28)
	_tween.tween_property(_body, "scale", Vector2.ONE, 0.2)
	_back_to_neutral_later()


## Un hochement de tête amusé, tête perplexe : l'habitant rit gentiment de l'erreur.
func wobble() -> void:
	if not visible:
		return
	puzzled_count += 1
	_stop_animation()
	_show_face(InhabitantLook.PUZZLED)
	_tween = create_tween()
	_tween.tween_property(_body, "rotation", TILT, 0.1)
	_tween.tween_property(_body, "rotation", -TILT, 0.16)
	_tween.tween_property(_body, "rotation", 0.0, 0.1)
	_back_to_neutral_later()


## Le visage `wanted` s'il est peint ; sinon le portrait reste tel qu'il est.
func _show_face(wanted: StringName) -> void:
	var painting: Texture2D = InhabitantLook.face(character, wanted)
	if painting == null and wanted != InhabitantLook.NEUTRAL:
		return
	_art.texture = painting
	expression = wanted


func _back_to_neutral_later() -> void:
	_tween.tween_interval(REACTION_SECONDS)
	_tween.tween_callback(_show_face.bind(InhabitantLook.NEUTRAL))


func _stop_animation() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	if is_node_ready():
		_body.position.y = 0.0
		_body.rotation = 0.0
		_body.scale = Vector2.ONE
