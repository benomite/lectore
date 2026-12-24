class_name SortMailPlan
extends RefCounted
## La logique du tri du matin (gabarit `sort_mail`, docs/02) : à partir de mots, choisir 2 ou 3 alvéoles
## (une syllabe de départ ou un son : « on », « an »…) et dire dans quelle alvéole va chaque colis.
## Logique pure, déterministe à graine : pas de scène, pas de voix.
##
## Les sons sont reconnus sur les syllabes du mot (jamais à cheval sur deux), et un son nasal
## (« on », « an », « in ») ne compte pas devant un « n » ou un « m » (« bonne », « homme » sont des « o »).

const MODE_SYLLABLE: String = "syllable"
const MODE_SOUND: String = "sound"

const MIN_PARCELS: int = 4
const MAX_PARCELS: int = 6
const MIN_HOLES: int = 2
const MAX_HOLES: int = 3

## Les sons proposés (docs/02 : « on », « an »…). Aucun autre contenu pédagogique n'est inventé ici.
const SOUNDS: PackedStringArray = ["on", "an", "in", "ou", "oi", "ch"]
const NASAL_SOUNDS: PackedStringArray = ["on", "an", "in"]
const VOWELS: String = "aàâäeéèêëiîïoôöuùûüyÿœæ"


## Le découpage d'un mot (Dictionary de la liste hebdo, ou texte), en minuscules.
static func syllables_of(word: Variant) -> PackedStringArray:
	var out := PackedStringArray()
	if word is Dictionary:
		for s: Variant in (word as Dictionary).get("syllables", []):
			out.append(str(s).to_lower())
		if not out.is_empty():
			return out
	var text: String = str((word as Dictionary).get("text", "")) if word is Dictionary else ExerciseRequest.item_id_of(word)
	for s: String in Syllabifier.split(text.to_lower()):
		out.append(s)
	return out


## Le mot écrit dans l'étiquette du colis.
static func text_of(word: Variant) -> String:
	if word is Dictionary:
		return str((word as Dictionary).get("text", (word as Dictionary).get("id", "")))
	return ExerciseRequest.item_id_of(word)


## La syllabe de départ d'un mot.
static func first_syllable(word: Variant) -> String:
	var syllables: PackedStringArray = syllables_of(word)
	return syllables[0] if not syllables.is_empty() else ""


## Le son `sound` s'entend-il dans le mot ?
static func has_sound(word: Variant, sound: String) -> bool:
	var syllables: PackedStringArray = syllables_of(word)
	for i: int in syllables.size():
		var syllable: String = syllables[i]
		var from: int = 0
		while true:
			var at: int = syllable.find(sound, from)
			if at < 0:
				break
			from = at + 1
			if NASAL_SOUNDS.has(sound):
				if at > 0 and VOWELS.contains(syllable[at - 1]):
					continue  # « ain », « ien », « oin » : un autre son
				var next_letter: String = syllable[at + sound.length()] if at + sound.length() < syllable.length() else ""
				if next_letter == "":
					var following: String = syllables[i + 1] if i + 1 < syllables.size() else ""
					next_letter = following[0] if following != "" else ""
				if next_letter == "n" or next_letter == "m":
					continue  # « bonne » : le « o » ne chante pas du nez
			return true
	return false


## Les alvéoles possibles de `words` : [ { "mode", "label", "ids": [id…] } ], sans doublon.
static func candidate_holes(words: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var by_label: Dictionary = {}
	for word: Variant in words:
		var id: String = ExerciseRequest.item_id_of(word)
		var syllable: String = first_syllable(word)
		if syllable != "":
			_add_candidate(out, by_label, MODE_SYLLABLE, syllable, id)
		for sound: String in SOUNDS:
			if has_sound(word, sound):
				_add_candidate(out, by_label, MODE_SOUND, sound, id)
	return out


## Les alvéoles et les colis d'un tri : { "mode", "holes": PackedStringArray, "parcels": [ { "id", "text",
## "syllables", "hole" } ], "unplaced": PackedStringArray }.
## On garde la combinaison de 2 ou 3 alvéoles où le plus de mots entrent dans une alvéole et une seule ;
## les mots qui n'entrent nulle part sont dits `unplaced` (la tournée choisit ses mots pour que ça n'arrive pas).
static func build(words: Array, seed: int = 0) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var ids: Array[String] = []
	for word: Variant in words:
		ids.append(ExerciseRequest.item_id_of(word))
	var best: Dictionary = _best_combination(candidate_holes(words), ids, rng)
	var holes: Array[String] = []
	var mode: String = MODE_SYLLABLE
	var members: Dictionary = {}  # id -> hole
	if not best.is_empty():
		mode = best["mode"]
		for hole: Dictionary in best["holes"]:
			holes.append(str(hole["label"]))
			for id: String in hole["ids"]:
				members[id] = members.get(id, []) + [str(hole["label"])]
	var parcels: Array[Dictionary] = []
	var unplaced := PackedStringArray()
	for i: int in words.size():
		var id: String = ids[i]
		var found: Array = members.get(id, [])
		if found.size() == 1:
			parcels.append({"id": id, "text": text_of(words[i]), "syllables": syllables_of(words[i]), "hole": found[0]})
		else:
			unplaced.append(id)
	_shuffle(rng, holes)
	_shuffle(rng, parcels)
	return {"mode": mode, "holes": PackedStringArray(holes), "parcels": parcels, "unplaced": unplaced}


## Choisit, parmi tous les mots de la semaine, 4 à 6 colis qui se rangent dans 2 ou 3 alvéoles ;
## les mots `preferred` (ceux du plan de la tournée) passent en premier. Rend les mots (de `words`) ;
## si rien de mieux n'existe, les mots préférés tels quels.
## Les mots `avoid` (ceux dont la dernière apparition était déjà ce tri, #145) ne sont repris que faute
## d'assez d'autres colis : les combinaisons qui rangent le plus de mots hors `avoid` passent d'abord.
static func select(words: Array, preferred: Array, seed: int = 0, avoid: Array = []) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var by_id: Dictionary = {}
	for word: Variant in words:
		by_id[ExerciseRequest.item_id_of(word)] = word
	var wanted: Array[String] = []
	for id: Variant in preferred:
		wanted.append(str(id))
	var fallback: Array = []
	for id: String in wanted:
		fallback.append(by_id.get(id, id))

	var ids: Array[String] = []
	for word: Variant in words:
		ids.append(ExerciseRequest.item_id_of(word))
	var best_score: Array = []
	var best_pool: Array[String] = []
	for combo: Array in _combinations(candidate_holes(words)):
		var pool: Array[String] = _exclusive_members(combo, ids)
		# Chaque alvéole doit recevoir au moins un colis.
		if not _every_hole_used(combo, pool):
			continue
		var wanted_in: int = 0
		for id: String in pool:
			if wanted.has(id):
				wanted_in += 1
		var fresh_in: int = 0
		for id: String in pool:
			if not avoid.has(id):
				fresh_in += 1
		var score: Array = [mini(fresh_in, MAX_PARCELS), mini(pool.size(), MAX_PARCELS), mini(wanted_in, MAX_PARCELS), 1 if combo[0]["mode"] == MODE_SYLLABLE else 0, rng.randi()]
		if best_score.is_empty() or _score_greater(score, best_score):
			best_score = score
			best_pool = pool
	if best_pool.is_empty() or (best_pool.size() < MIN_PARCELS and fallback.size() >= best_pool.size()):
		return fallback
	# Les mots du plan d'abord, puis les autres, dans l'ordre de la semaine.
	var ordered: Array[String] = []
	for id: String in wanted:
		if best_pool.has(id):
			ordered.append(id)
	for id: String in best_pool:
		if not ordered.has(id):
			ordered.append(id)
	# Ceux qui viennent de faire ce tri passent en dernier (et sortent si assez d'autres colis).
	var fresh: Array[String] = []
	var again: Array[String] = []
	for id: String in ordered:
		(again if avoid.has(id) else fresh).append(id)
	ordered = fresh if fresh.size() >= MIN_PARCELS else fresh + again
	var out: Array = []
	for id: String in ordered.slice(0, MAX_PARCELS):
		out.append(by_id[id])
	return out


# --- Interne ---


static func _add_candidate(out: Array[Dictionary], by_label: Dictionary, mode: String, label: String, id: String) -> void:
	var key: String = "%s:%s" % [mode, label]
	if not by_label.has(key):
		var hole: Dictionary = {"mode": mode, "label": label, "ids": [] as Array[String]}
		by_label[key] = hole
		out.append(hole)
	var ids: Array[String] = by_label[key]["ids"]
	if not ids.has(id):
		ids.append(id)


## Les combinaisons de 2 ou 3 alvéoles d'un même mode.
static func _combinations(candidates: Array[Dictionary]) -> Array[Array]:
	var out: Array[Array] = []
	for mode: String in [MODE_SYLLABLE, MODE_SOUND]:
		var pool: Array[Dictionary] = []
		for candidate: Dictionary in candidates:
			if candidate["mode"] == mode:
				pool.append(candidate)
		for a: int in pool.size():
			for b: int in range(a + 1, pool.size()):
				out.append([pool[a], pool[b]])
				for c: int in range(b + 1, pool.size()):
					out.append([pool[a], pool[b], pool[c]])
	return out


## Les ids qui entrent dans une seule alvéole de la combinaison, dans l'ordre de `ids`.
static func _exclusive_members(combo: Array, ids: Array[String]) -> Array[String]:
	var out: Array[String] = []
	for id: String in ids:
		var count: int = 0
		for hole: Dictionary in combo:
			if (hole["ids"] as Array).has(id):
				count += 1
		if count == 1:
			out.append(id)
	return out


static func _every_hole_used(combo: Array, pool: Array[String]) -> bool:
	for hole: Dictionary in combo:
		var used: bool = false
		for id: String in pool:
			if (hole["ids"] as Array).has(id):
				used = true
				break
		if not used:
			return false
	return true


static func _best_combination(candidates: Array[Dictionary], ids: Array[String], rng: RandomNumberGenerator) -> Dictionary:
	var best: Dictionary = {}
	var best_score: Array = []
	for combo: Array in _combinations(candidates):
		var pool: Array[String] = _exclusive_members(combo, ids)
		if not _every_hole_used(combo, pool):
			continue
		# Le plus de mots rangés ; à égalité, la syllabe avant le son, puis le moins d'alvéoles.
		var score: Array = [pool.size(), 1 if combo[0]["mode"] == MODE_SYLLABLE else 0, -combo.size(), rng.randi()]
		if best_score.is_empty() or _score_greater(score, best_score):
			best_score = score
			best = {"mode": combo[0]["mode"], "holes": combo}
	if best.is_empty() and not candidates.is_empty():
		# Un seul alvéole possible (un seul mot, ou aucun mot ne se ressemble) : on le garde seul.
		best = {"mode": candidates[0]["mode"], "holes": [candidates[0]]}
	return best


static func _score_greater(a: Array, b: Array) -> bool:
	for i: int in a.size():
		if a[i] != b[i]:
			return a[i] > b[i]
	return false


static func _shuffle(rng: RandomNumberGenerator, items: Array) -> void:
	for i in range(items.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: Variant = items[i]
		items[i] = items[j]
		items[j] = tmp
