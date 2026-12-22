extends Node
## Autoload GameState : sauvegarde / chargement (docs/04 « Sauvegarde »).
## Seul à écrire dans `user://save/`. La logique de fichiers est dans SaveStore.

var save_dir: String = "user://save"
## Progression par mot ; par défaut l'autoload Progress (injectable pour les tests).
var progress: Node = null
## Profil : récompenses obtenues (ids), etc.
var rewards: Array[String] = []
## Réglages de volume du parent (0 à 1), lus par l'autoload Sound.
var music_volume: float = AudioMix.DEFAULT_MUSIC
var sfx_volume: float = AudioMix.DEFAULT_SFX


func _ready() -> void:
	load_all()


func _progress() -> Node:
	if progress == null:
		progress = get_node_or_null("/root/Progress")
	return progress


## Charge profil et progression ; sans sauvegarde, on repart de zéro.
func load_all() -> void:
	var profile: Dictionary = SaveStore.read_json(save_dir, SaveStore.PROFILE_FILE)
	rewards.clear()
	for id: Variant in profile.get("rewards", []):
		rewards.append(str(id))
	var audio: Variant = profile.get("audio", {})
	var audio_settings: Dictionary = audio if audio is Dictionary else {}
	music_volume = AudioMix.sanitize(audio_settings.get("music"), AudioMix.DEFAULT_MUSIC)
	sfx_volume = AudioMix.sanitize(audio_settings.get("sfx"), AudioMix.DEFAULT_SFX)
	var prog: Node = _progress()
	if prog != null:
		prog.from_dict(SaveStore.read_json(save_dir, SaveStore.PROGRESS_FILE))


func save_all() -> bool:
	var profile: Dictionary = {"version": 1, "rewards": rewards, "audio": {"music": music_volume, "sfx": sfx_volume}}
	var ok: bool = SaveStore.write_json(save_dir, SaveStore.PROFILE_FILE, profile)
	var prog: Node = _progress()
	if prog != null:
		ok = SaveStore.write_json(save_dir, SaveStore.PROGRESS_FILE, prog.to_dict()) and ok
	return ok


func add_reward(id: String) -> void:
	if not rewards.has(id):
		rewards.append(id)
		save_all()


## Le parent règle les volumes (espace parent) : on les garde pour la prochaine fois.
func set_audio_volumes(music: float, sfx: float) -> void:
	music_volume = AudioMix.sanitize(music, music_volume)
	sfx_volume = AudioMix.sanitize(sfx, sfx_volume)
	save_all()


## Une tournée est finie : on la garde dans l'historique et on sauvegarde l'état.
func finish_round(plan: SessionPlan, week: String, results: Array, duration_s: float, free_time_s: float) -> void:
	SaveStore.append_round(save_dir, SaveStore.round_entry(plan, week, results, duration_s, free_time_s))
	save_all()


func history() -> Array[Dictionary]:
	return SaveStore.read_history(save_dir)
