class_name Main
extends Node
## Le jeu : l'écran-titre, puis la tournée du jour. « Partir en tournée » la lance ; « Quitter » (au
## titre) ferme le jeu. Aucun bouton ne sort d'une tournée en cours (invariant n°8 : trois boutons).
## Une tournée interrompue (jeu fermé en route) n'entre pas dans l'historique : à la relance, la
## semaine reprend là où elle en était (SessionDirector tire le rôle de la tournée du nombre de tournées jouées).

signal parent_requested

const ROUND_SCENE: PackedScene = preload("res://scenes/main/round.tscn")
const SUIVI_SCENE: PackedScene = preload("res://scenes/parent/suivi_screen.tscn")

## Lancer vraiment la tournée à l'ouverture de sa scène (les tests s'en passent).
var autostart_round: bool = true
## Ferme le jeu ; les tests le remplacent.
var quitter: Callable = _quit_game

var round_scene: RoundScene = null
## L'écran parent « Suivi » (créé à la première demande).
var suivi_screen: SuiviScreen = null

@onready var _title: TitleScreen = %Title


func _ready() -> void:
	_title.start_requested.connect(start_round)
	_title.quit_requested.connect(func() -> void: quitter.call())
	_title.parent_requested.connect(open_parent_space)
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


## « Espace parent » : pas d'accueil parent pour l'instant, l'entrée ouvre directement « Suivi ».
func open_parent_space() -> void:
	if round_scene != null:
		return
	parent_requested.emit()
	if suivi_screen == null:
		suivi_screen = SUIVI_SCENE.instantiate() as SuiviScreen
		suivi_screen.back_requested.connect(close_parent_space)
		add_child(suivi_screen)
	_title.visible = false
	suivi_screen.open()


## Retour de l'espace parent à l'écran-titre.
func close_parent_space() -> void:
	if suivi_screen != null:
		suivi_screen.visible = false
	_title.open()


func _quit_game() -> void:
	get_tree().quit()
