class_name Main
extends Node
## Le jeu : l'écran-titre, puis la tournée du jour. « Partir en tournée » la lance ; « Quitter » (au
## titre) ferme le jeu. Aucun bouton ne sort d'une tournée en cours (invariant n°8 : trois boutons).
## Une tournée interrompue (jeu fermé en route) n'entre pas dans l'historique : à la relance, la
## semaine reprend là où elle en était (SessionDirector tire le rôle de la tournée du nombre de tournées jouées).

signal parent_requested

const ROUND_SCENE: PackedScene = preload("res://scenes/main/round.tscn")
const PARENT_SPACE_SCENE: PackedScene = preload("res://scenes/parent/parent_space.tscn")

## Lancer vraiment la tournée à l'ouverture de sa scène (les tests s'en passent).
var autostart_round: bool = true
## Ferme le jeu ; les tests le remplacent.
var quitter: Callable = _quit_game

var round_scene: RoundScene = null
## L'espace parent, tant qu'il est ouvert par-dessus l'écran-titre (derrière son petit verrou).
var parent_space: ParentSpace = null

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


## Ouvre l'espace parent depuis le titre ; « Retour » ramène au titre.
func open_parent_space() -> void:
	if parent_space != null or round_scene != null:
		return
	parent_requested.emit()
	_title.visible = false
	parent_space = PARENT_SPACE_SCENE.instantiate() as ParentSpace
	parent_space.closed.connect(close_parent_space)
	add_child(parent_space)


func close_parent_space() -> void:
	if parent_space == null:
		return
	remove_child(parent_space)
	parent_space.queue_free()
	parent_space = null
	_title.open()


func _quit_game() -> void:
	get_tree().quit()
