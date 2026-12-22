class_name Main
extends Node
## Le jeu : l'écran-titre, puis la tournée du jour. « Partir en tournée » la lance ; le bouton
## d'annulation (B de la manette, Échap : `ui_cancel`, hors des trois boutons du jeu) l'abandonne et revient au titre, d'où « Quitter » ferme le jeu.
## Une tournée abandonnée n'entre pas dans l'historique : à la relance, la semaine reprend là où
## elle en était (SessionDirector tire le rôle de la tournée du nombre de tournées jouées).

signal parent_requested

const ROUND_SCENE: PackedScene = preload("res://scenes/main/round.tscn")

## Lancer vraiment la tournée à l'ouverture de sa scène (les tests s'en passent).
var autostart_round: bool = true
## Ferme le jeu ; les tests le remplacent.
var quitter: Callable = _quit_game

var round_scene: RoundScene = null

@onready var _title: TitleScreen = %Title


func _ready() -> void:
	_title.start_requested.connect(start_round)
	_title.quit_requested.connect(func() -> void: quitter.call())
	_title.parent_requested.connect(func() -> void: parent_requested.emit())
	_title.open()


func title() -> TitleScreen:
	return _title


## Quitte le titre pour la tournée du jour.
func start_round() -> void:
	if round_scene != null:
		return
	_title.visible = false
	round_scene = ROUND_SCENE.instantiate() as RoundScene
	round_scene.autostart = autostart_round
	add_child(round_scene)


## Abandonne la tournée en cours et revient au titre.
func back_to_title() -> void:
	if round_scene != null:
		round_scene.queue_free()
		round_scene = null
	_title.open()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel") and round_scene != null:
		back_to_title()
		get_viewport().set_input_as_handled()


func _quit_game() -> void:
	get_tree().quit()
