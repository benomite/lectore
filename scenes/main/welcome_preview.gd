extends Control
## Aperçu déterministe du début d'une tournée (l'outil de capture rend les scènes `welcome_*_preview.tscn`) : le
## vrai village et la vraie tournée, un profil neuf et une semaine fixe. `moment` dit où s'arrêter : l'accueil
## (`greeting`, `move`, `interact`, `read_aloud`), le tri du premier jour (`why_sort`), le trajet vers la
## première livraison (`first_walk`), ou l'accueil court de la deuxième tournée (`short`).

const DIRECTOR := preload("res://scripts/core/session_director.gd")
const WORD_BANK := preload("res://scripts/core/word_bank.gd")
const PROGRESS := preload("res://scripts/core/progress.gd")
const GAME_STATE := preload("res://scripts/core/game_state.gd")
const ROUND: PackedScene = preload("res://scenes/main/round.tscn")
const WEEK_PATH: String = "res://tests/fixtures/week_ce2.json"
const SAVE_DIR: String = "res://.godot/preview_welcome"
const SEED: int = 5
const FAR_AWAY: Vector3 = Vector3(10.0, 0.0, 0.0)
const FOREVER_SECONDS: float = 3600.0

@export var moment: StringName = &"greeting"

var _round: RoundScene
var _finished_the_sort: bool = false


func _ready() -> void:
	var save_dir: String = ProjectSettings.globalize_path(SAVE_DIR)
	DirAccess.make_dir_recursive_absolute(save_dir)
	for file: String in DirAccess.get_files_at(save_dir):
		DirAccess.remove_absolute(save_dir.path_join(file))
	var state: Node = GAME_STATE.new()
	state.save_dir = save_dir
	state.progress = PROGRESS.new()
	var bank: Node = WORD_BANK.new()
	bank.load_file(WEEK_PATH)
	var director: Node = DIRECTOR.new()
	director.word_bank = bank
	director.progress = state.progress
	director.game_state = state
	for node: Node in [state, state.progress, bank, director]:
		add_child(node)
	if moment in [&"short", &"first_walk"]:
		state.welcome_done = true
	if moment == &"short":
		state.finish_round(SessionPlan.new(), "preview", [], 600.0, 0.0)
	_round = ROUND.instantiate() as RoundScene
	_round.autostart = false
	_round.director = director
	_round.speaker = func(_text: String) -> void: pass
	_round.wait_for_speech = false
	_round.opening_pace = _pace
	add_child(_round)
	_round.begin(SEED)


func _pace(stage: StringName) -> void:
	if stage == moment:
		await get_tree().create_timer(FOREVER_SECONDS).timeout


func _process(_delta: float) -> void:
	var lesson: ControlsLesson = _round.lesson() if _round != null else null
	if lesson != null:
		while not lesson.is_done() and lesson.current() != moment:
			if lesson.current() == &"move":
				lesson.observe_position(Vector3.ZERO)
				lesson.observe_position(FAR_AWAY)
			else:
				lesson.press(lesson.current())
	if moment != &"first_walk" or _round == null:
		return
	_round.word_presentation().close()
	if not _finished_the_sort and _round.exercise != null and _round.exercise.is_inside_tree():
		_finished_the_sort = true
		_round.exercise.finished.emit([] as Array[ExerciseResult])
