class_name Main
extends Node
## Le jeu : l'écran-titre, puis la tournée du jour. « Partir en tournée » la lance ; « Quitter » (au
## titre) ferme le jeu. Aucun bouton ne sort d'une tournée en cours (invariant n°8 : trois boutons).
## Une tournée interrompue (jeu fermé en route) n'entre pas dans l'historique : à la relance, la
## semaine reprend là où elle en était (SessionDirector tire le rôle de la tournée du nombre de tournées jouées).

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


func _quit_game() -> void:
	get_tree().quit()
