class_name WeekEntry
extends RefCounted
## Saisie de la semaine par le parent (docs/06 « Nouvelle semaine ») : le texte collé ou tapé
## devient une liste de mots découpés en syllabes ; la coupure se corrige entre deux lettres.
## Logique pure, sans accès disque (l'écran est scenes/parent/parent_space.tscn).

## Garde-fou contre un collage de page entière ; la semaine type en compte 10.
const MAX_WORDS: int = 20


## Les mots du texte : un par ligne (ou séparés par `,` ou `;`). Ignore les lignes vides, les
## `#`, la ligne `règle:`, les puces et numéros de liste, et les doublons.
static func split_words(text: String) -> Array[String]:
	var out: Array[String] = []
	var seen: Dictionary = {}
	var bullet: RegEx = RegEx.create_from_string("^[\\s\\-•*·]*([0-9]+[.)]\\s+)?")
	var flat: String = text.replace("\r", "").replace("\t", " ").replace(";", "\n").replace(",", "\n")
	for raw: String in flat.split("\n"):
		var line: String = bullet.sub(raw, "").strip_edges()
		var lower: String = line.to_lower()
		if line == "" or line.begins_with("#") or lower.begins_with("règle:") or lower.begins_with("regle:"):
			continue
		line = " ".join(line.split(" ", false))
		var id: String = WeekImport.make_id(line)
		if id == "" or seen.has(id):
			continue
		seen[id] = true
		out.append(line)
	return out


## Les mots avec leur découpage automatique : `[{ id, text, syllables }]`.
static func prepare(text: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for word: String in split_words(text):
		out.append({"id": WeekImport.make_id(word), "text": word, "syllables": Array(Syllabifier.split(word))})
	return out


## Ce qui empêche de continuer, en français pour le parent ; "" si la liste est bonne.
static func problem(entries: Array) -> String:
	if entries.is_empty():
		return "Écris au moins un mot."
	if entries.size() > MAX_WORDS:
		return "Il y a trop de mots (%d au plus)." % MAX_WORDS
	return ""


## Les lettres d'un mot, sans les espaces ni les coupures.
static func letters_of(syllables: Array) -> String:
	return "".join(PackedStringArray(syllables))


## Les coupures d'un découpage : la position (en lettres) où chacune tombe.
static func cuts_of(syllables: Array) -> Array[int]:
	var cuts: Array[int] = []
	var position: int = 0
	for index: int in syllables.size() - 1:
		position += str(syllables[index]).length()
		cuts.append(position)
	return cuts


## Le découpage de `letters` coupé aux positions `cuts`.
static func from_cuts(letters: String, cuts: Array[int]) -> Array:
	var out: Array = []
	var start: int = 0
	for cut: int in cuts:
		out.append(letters.substr(start, cut - start))
		start = cut
	out.append(letters.substr(start))
	return out


## Un clic entre deux lettres : pose la coupure `position` (nombre de lettres avant elle) si elle
## n'y est pas, la retire sinon. Hors du mot, rien ne change.
static func toggled(syllables: Array, position: int) -> Array:
	var letters: String = letters_of(syllables)
	if position <= 0 or position >= letters.length():
		return syllables.duplicate()
	var cuts: Array[int] = cuts_of(syllables)
	if cuts.has(position):
		cuts.erase(position)
	else:
		cuts.append(position)
		cuts.sort()
	return from_cuts(letters, cuts)


## La liste hebdo prête à écrire (format docs/05, schéma data/schemas/week.schema.json).
static func build(entries: Array, rule_id: String, week: String, created_at: String) -> Dictionary:
	var words: Array = []
	for entry: Dictionary in entries:
		words.append({"id": entry["id"], "text": entry["text"], "syllables": (entry["syllables"] as Array).duplicate()})
	var data: Dictionary = {"version": 1, "week": week, "created_at": created_at}
	if rule_id != "":
		data["rule_id"] = rule_id
	data["words"] = words
	return data
