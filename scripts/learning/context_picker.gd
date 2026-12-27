class_name ContextPicker
extends RefCounted
## Choisit le contexte de mission (data/contexts/, docs/05) de chaque livraison : l'habitant qui
## reçoit le colis et ses répliques. Logique pure.
##
## Un contexte ne revient pas trop vite : à chaque livraison, on prend le contexte du gabarit
## qui n'a pas servi depuis le plus longtemps (jamais servi d'abord), sans reprendre un
## contexte déjà tiré dans la même tournée tant qu'un autre existe. Avec trois contextes par
## gabarit, un contexte ne revient donc jamais avant trois tournées où ce gabarit est joué.
## À égalité, la graine de la tournée départage : même graine, mêmes habitants.

const CONTEXTS_DIR: String = "res://data/contexts"
const CHARACTERS_DIR: String = "res://data/characters"
## Les contextes des livraisons sont ceux du lieu « maison » (le tri a ceux du bureau de poste).
const HOUSE_PLACE: String = "maison"


## Tous les contextes de livraison, triés par id.
static func load_contexts(dir: String = CONTEXTS_DIR) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for data: Dictionary in _read_all(dir):
		if str(data.get("place", "")) == HOUSE_PLACE:
			out.append(data)
	return out


## Tous les habitants, par id.
static func load_characters(dir: String = CHARACTERS_DIR) -> Dictionary:
	var out: Dictionary = {}
	for data: Dictionary in _read_all(dir):
		out[str(data.get("id", ""))] = data
	return out


## L'habitant qui vit dans le bâtiment `house` (« HouseA »…) ; "" si personne.
static func character_of(house: String, characters: Dictionary) -> String:
	for id: String in characters:
		if str((characters[id] as Dictionary).get("place", "")) == house:
			return id
	return ""


## Un contexte par gabarit de `templates` (dans l'ordre) ; {} si aucun contexte ne le joue.
## - `recent_rounds` : les ids de contextes des tournées passées, la plus récente d'abord.
## - `owners` : l'habitant de chaque livraison (même ordre) ; le contexte est alors le sien. Vide ou "" : tous conviennent.
static func pick(templates: PackedStringArray, contexts: Array, recent_rounds: Array, seed: int, owners: PackedStringArray = PackedStringArray()) -> Array[Dictionary]:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed + 5
	var used: Array[String] = []
	var out: Array[Dictionary] = []
	for t: int in templates.size():
		var template: String = templates[t]
		var owner: String = owners[t] if t < owners.size() else ""
		var candidates: Array[Dictionary] = []
		var fresh: Array[Dictionary] = []
		for context: Dictionary in contexts:
			if owner != "" and str(context.get("character", "")) != owner:
				continue
			if (context.get("templates", []) as Array).has(template):
				candidates.append(context)
				if not used.has(str(context["id"])):
					fresh.append(context)
		if not fresh.is_empty():
			candidates = fresh
		var best: Array[Dictionary] = []
		var best_age: int = -1
		for context: Dictionary in candidates:
			var age: int = _age(str(context["id"]), recent_rounds)
			if age > best_age:
				best_age = age
				best.clear()
			if age == best_age:
				best.append(context)
		if best.is_empty():
			out.append({})
			continue
		var chosen: Dictionary = best[rng.randi_range(0, best.size() - 1)]
		used.append(str(chosen["id"]))
		out.append(chosen)
	return out


## Les ids des contextes choisis, pour l'historique.
static func ids_of(picked: Array[Dictionary]) -> Array[String]:
	var out: Array[String] = []
	for context: Dictionary in picked:
		if context.has("id"):
			out.append(str(context["id"]))
	return out


## Les mots d'une réplique (la ponctuation seule, comme le « ! » d'un « mot ! », n'en est pas un) :
## une bulle en tient dix au plus (docs/05).
static func word_count(line: String) -> int:
	var count: int = 0
	for token: String in line.split(" ", false):
		for i: int in token.length():
			var c: String = token[i]
			if c.to_upper() != c.to_lower() or c.is_valid_int():
				count += 1
				break
	return count


## Depuis combien de tournées le contexte n'a pas servi : 0 = la dernière, `recent_rounds.size()` si jamais.
static func _age(id: String, recent_rounds: Array) -> int:
	for i: int in recent_rounds.size():
		if (recent_rounds[i] as Array).has(id):
			return i
	return recent_rounds.size()


static func _read_all(dir: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var files: PackedStringArray = DirAccess.get_files_at(dir)
	files.sort()
	for file: String in files:
		if not file.ends_with(".json"):
			continue
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join(file)))
		if data is Dictionary:
			out.append(PostmanName.fill_data(data))
	return out
