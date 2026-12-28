extends Node
## Autoload GameState : sauvegarde / chargement (docs/04 « Sauvegarde »).
## Seul à écrire dans `user://save/`. La logique de fichiers est dans SaveStore.

## Une carte postale vient d'être trouvée (le tableau du bureau de poste se met à jour).
signal postcard_found(id: String)

## Le village vient de grandir : `steps` sont les étapes (dictionnaires de `data/village_growth.json`)
## que la tournée qui vient de finir a débloquées. Les scènes se rafraîchissent.
signal village_grown(steps: Array)

const POSTCARDS_PATH: String = "res://data/postcards.json"
const REWARDS_PATH: String = "res://data/rewards.json"
const GROWTH_PATH: String = "res://data/village_growth.json"

var save_dir: String = "user://save"
## Progression par mot ; par défaut l'autoload Progress (injectable pour les tests).
var progress: Node = null
## Profil : récompenses obtenues (ids), etc.
var rewards: Array[String] = []
## Cartes postales du jeu libre déjà trouvées (ids).
var postcards_found: Array[String] = []
## Réglages de volume du parent (0 à 1), lus par l'autoload Sound.
var music_volume: float = AudioMix.DEFAULT_MUSIC
var sfx_volume: float = AudioMix.DEFAULT_SFX
## Nombre de tournées de l'historique au moment où le parent a validé la semaine en cours.
var week_offset: int = 0
## Lieux déjà livrés (`HouseA`…) : la carte du village s'en remplit. Le bureau de poste est connu d'emblée.
var places: Array[String] = []
## Vrai une fois que la carte a été présentée à l'enfant (son bouton, nommé et lu à voix haute).
var map_introduced: bool = false
## Vrai une fois que l'enfant a fait son premier accueil au village : les trois contrôles essayés.
var welcome_done: bool = false
var first_name: String = ""

## Vrai une fois que l'habitant a donné le vélo (et présenté sa sonnette, une seule fois).
var bike_given: bool = false

const POST_OFFICE: String = "PostOffice"
## L'étape de croissance (`kind` « gift ») où un habitant donne le vélo : sa cible est le donneur.
const BIKE_STEP_ID: String = "velo_leon"

var _round_resume: Dictionary = {}


func _ready() -> void:
	load_all()


func _progress() -> Node:
	if progress == null and is_inside_tree():
		progress = get_node_or_null("/root/Progress")
	return progress


## Charge profil et progression ; sans sauvegarde, on repart de zéro.
func load_all() -> void:
	var profile: Dictionary = SaveStore.read_json(save_dir, SaveStore.PROFILE_FILE)
	week_offset = int(profile.get("week_offset", 0))
	rewards.clear()
	for id: Variant in profile.get("rewards", []):
		rewards.append(str(id))
	places.clear()
	var saved_places: Variant = profile.get("places", [])
	if saved_places is Array:
		for place: Variant in saved_places:
			if str(place) != "" and str(place) != POST_OFFICE and not places.has(str(place)):
				places.append(str(place))
	map_introduced = bool(profile.get("map_introduced", false))
	bike_given = bool(profile.get("bike_given", false))
	welcome_done = bool(profile.get("welcome_done", false))
	first_name = str(profile.get("first_name", "")).strip_edges()
	PostmanName.first_name = first_name
	postcards_found.clear()
	var found: Variant = profile.get("postcards_found", [])
	for id: Variant in (found if found is Array else []):
		postcards_found.append(str(id))
	var audio: Variant = profile.get("audio", {})
	var audio_settings: Dictionary = audio if audio is Dictionary else {}
	music_volume = AudioMix.sanitize(audio_settings.get("music"), AudioMix.DEFAULT_MUSIC)
	sfx_volume = AudioMix.sanitize(audio_settings.get("sfx"), AudioMix.DEFAULT_SFX)
	_round_resume = SaveStore.read_json(save_dir, SaveStore.ROUND_RESUME_FILE)
	var prog: Node = _progress()
	if prog != null:
		prog.from_dict(SaveStore.read_json(save_dir, SaveStore.PROGRESS_FILE))


func save_all() -> bool:
	var profile: Dictionary = {"version": 1, "rewards": rewards, "postcards_found": postcards_found, "week_offset": week_offset, "places": places, "map_introduced": map_introduced, "bike_given": bike_given, "welcome_done": welcome_done, "first_name": first_name, "audio": {"music": music_volume, "sfx": sfx_volume}}
	var ok: bool = SaveStore.write_json(save_dir, SaveStore.PROFILE_FILE, profile)
	var prog: Node = _progress()
	if prog != null:
		ok = SaveStore.write_json(save_dir, SaveStore.PROGRESS_FILE, prog.to_dict()) and ok
	return ok


## Le parent valide une nouvelle semaine : elle repart en tournée 1. Les tournées déjà
## jouées restent dans l'historique, mais ne comptent plus pour la semaine.
func start_new_week() -> void:
	week_offset = history().size()
	clear_round_resume()
	save_all()


## La tournée mise en pause et laissée là, `{}` sans tournée à reprendre.
func round_resume() -> Dictionary:
	return _round_resume


## Garde la tournée en cours là où elle est, avec la progression déjà gagnée.
func save_round_resume(record: Dictionary) -> bool:
	_round_resume = record
	var progress_saved: bool = save_all()
	return SaveStore.write_json(save_dir, SaveStore.ROUND_RESUME_FILE, record) and progress_saved


func clear_round_resume() -> void:
	_round_resume = {}
	DirAccess.remove_absolute(save_dir.path_join(SaveStore.ROUND_RESUME_FILE))


## Combien de tournées de la semaine `week` sont jouées depuis la dernière validation du parent.
func rounds_in_week(week: String) -> int:
	return rounds_of_week(week).size()


## Les tournées de la semaine `week` jouées depuis la dernière validation du parent, dans l'ordre.
func rounds_of_week(week: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var played: Array[Dictionary] = history()
	for index: int in range(week_offset, played.size()):
		if str(played[index].get("week", "")) == week:
			out.append(played[index])
	return out


## Les lieux que la carte montre : le bureau de poste, puis ceux où l'enfant a livré.
func known_places() -> Array[String]:
	var out: Array[String] = [POST_OFFICE]
	out.append_array(places)
	return out


## Une livraison est faite à `place` : la carte le connaît désormais (sauvegardé).
func record_place(place: String) -> void:
	if place == "" or place == POST_OFFICE or places.has(place):
		return
	places.append(place)
	save_all()


## L'enfant a vu la présentation du bouton de la carte : on ne la redit plus.
func mark_map_introduced() -> void:
	if not map_introduced:
		map_introduced = true
		save_all()


## L'accueil du village est fait (les contrôles sont essayés) : on ne le refait plus.
func mark_welcome_done() -> void:
	if not welcome_done:
		welcome_done = true
		save_all()


## L'habitant `giver` doit donner le vélo : l'étape est franchie (3 tournées jouées) et il n'est pas encore donné.
func bike_due(giver: String) -> bool:
	if bike_given or not unlocked_growth().has(BIKE_STEP_ID):
		return false
	for step: Dictionary in growth_steps():
		if str(step.get("id", "")) == BIKE_STEP_ID:
			return str(step.get("target", "")) == giver
	return false


func give_bike() -> void:
	if not bike_given:
		bike_given = true
		save_all()


func add_reward(id: String) -> void:
	if not rewards.has(id):
		rewards.append(id)
		save_all()


## Le catalogue des récompenses (`data/rewards.json`) : `rewards` (timbres, décorations…) et `notable`.
func reward_catalogue() -> Dictionary:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(REWARDS_PATH))
	return data as Dictionary if data is Dictionary else {}


## Toutes les cartes postales cachées, dans l'ordre de `data/postcards.json`.
func postcards() -> Array:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(POSTCARDS_PATH))
	if data is Dictionary:
		return (data as Dictionary).get("postcards", [])
	return []


## La prochaine carte à chercher : la première pas encore trouvée, ou {} quand toutes le sont.
func next_postcard() -> Dictionary:
	for card: Variant in postcards():
		if card is Dictionary and not postcards_found.has(str((card as Dictionary).get("id", ""))):
			return card
	return {}


## Une carte est trouvée : on la note une seule fois, puis on sauvegarde.
func record_postcard_found(id: String) -> void:
	if not postcards_found.has(id):
		postcards_found.append(id)
		save_all()
		postcard_found.emit(id)


## Le parent tape le prénom de l'enfant (espace parent) : le jeu s'en sert partout où il nomme le facteur.
func set_first_name(value: String) -> void:
	first_name = value.strip_edges()
	PostmanName.first_name = first_name
	save_all()


## Le parent règle les volumes (espace parent) : on les garde pour la prochaine fois.
func set_audio_volumes(music: float, sfx: float) -> void:
	music_volume = AudioMix.sanitize(music, music_volume)
	sfx_volume = AudioMix.sanitize(sfx, sfx_volume)
	save_all()


## Une tournée est finie : on la garde dans l'historique et on sauvegarde l'état.
func finish_round(plan: SessionPlan, week: String, results: Array, duration_s: float, free_time_s: float) -> void:
	var before: int = history().size()
	SaveStore.append_round(save_dir, SaveStore.round_entry(plan, week, results, duration_s, free_time_s))
	clear_round_resume()
	save_all()
	var grown: Array[Dictionary] = new_growth_since(before)
	if not grown.is_empty():
		village_grown.emit(grown)


## Toutes les étapes de croissance du village, dans l'ordre de `data/village_growth.json`.
func growth_steps() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(GROWTH_PATH))
	if data is Dictionary:
		for step: Variant in (data as Dictionary).get("steps", []):
			if step is Dictionary:
				out.append(step)
	return out


## Les ids des étapes débloquées. Elles se comptent sur tout l'historique des tournées (que
## `start_new_week()` ne vide pas) : une étape débloquée le reste, et rien n'est sauvegardé en plus.
func unlocked_growth() -> Array[String]:
	var done: int = history().size()
	var out: Array[String] = []
	for step: Dictionary in growth_steps():
		if int(step.get("rounds", 0)) <= done:
			out.append(str(step.get("id", "")))
	return out


## Les lieux ouverts : le `target` de chaque étape `place` débloquée (`Pond`…). Un lieu ouvert le reste.
func open_places() -> Array[String]:
	var unlocked: Array[String] = unlocked_growth()
	var out: Array[String] = []
	for step: Dictionary in growth_steps():
		if str(step.get("kind", "")) == "place" and unlocked.has(str(step.get("id", ""))):
			out.append(str(step.get("target", "")))
	return out


## Les étapes que franchit le passage de `previous_count` à l'historique actuel : celles de la
## dernière tournée (ou des dernières, si plusieurs ont été jouées depuis).
func new_growth_since(previous_count: int) -> Array[Dictionary]:
	var done: int = history().size()
	var out: Array[Dictionary] = []
	for step: Dictionary in growth_steps():
		var rounds: int = int(step.get("rounds", 0))
		if rounds > previous_count and rounds <= done:
			out.append(step)
	return out


func history() -> Array[Dictionary]:
	return SaveStore.read_history(save_dir)
