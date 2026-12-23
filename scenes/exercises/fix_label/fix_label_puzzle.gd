class_name FixLabelPuzzle
extends RefCounted
## Logique pure du gabarit `fix_label` (docs/02) : l'étiquette du colis s'est déchirée,
## l'enfant la recolle en choisissant les morceaux (syllabes) dans l'ordre, parmi des
## intrus plausibles (même son, autre graphie : « peau » / « po » / « pau »).
## Aucune saisie au clavier : on choisit un morceau, il va dans la case libre suivante.

## Graphies concurrentes d'un même son (docs/02 « Génération des intrus »).
const SOUND_GROUPS: Array = [
	["eau", "au", "o"],
	["ain", "ein", "in"],
	["an", "en"],
	["é", "er", "ez"],
	["ai", "è", "ê"],
	["ç", "ss"],
	["ph", "f"],
	["qu", "k"],
	["om", "on"],
	["am", "em"],
]
## Nombre d'intrus selon le niveau d'aide du mot (0 à 3).
const DECOYS_BY_HELP: PackedInt32Array = [3, 2, 1, 0]
## Noms des aides données en indice (ExerciseResult.help_used).
const HINT_FEWER_DECOYS: String = "fewer_decoys"
const HINT_FIRST_SYLLABLE: String = "first_syllable"

var word_id: String = ""
## Le mot écrit (`text` de la liste hebdo).
var text: String = ""
## Ce qu'on dit pour faire entendre le mot (`display`, sinon `text`).
var spoken: String = ""
## La bonne réponse, morceau par morceau.
var syllables: PackedStringArray = PackedStringArray()
## Morceaux disponibles, dans l'ordre d'affichage (bons morceaux pas encore posés + intrus).
var pool: PackedStringArray = PackedStringArray()
## Cases de l'étiquette ; "" pour une case vide.
var placed: PackedStringArray = PackedStringArray()
## Nombre de premières cases données par un indice : elles restent en place.
var given: int = 0
## Intrus encore proposés.
var decoys: PackedStringArray = PackedStringArray()


## Prépare le puzzle d'un item (`id` / `text` / `display` / `syllables` / `distractors`,
## voir docs/05) ; `seed` rend le mélange des morceaux reproductible.
static func create(word: Dictionary, help_level: int, seed: int) -> FixLabelPuzzle:
	var puzzle := FixLabelPuzzle.new()
	puzzle.word_id = str(word.get("id", ""))
	puzzle.text = str(word.get("text", puzzle.word_id))
	puzzle.spoken = str(word.get("display", puzzle.text))
	var syl: Variant = word.get("syllables", [])
	puzzle.syllables = PackedStringArray(syl) if syl is Array or syl is PackedStringArray else PackedStringArray()
	if puzzle.syllables.is_empty() or "".join(puzzle.syllables) != puzzle.text.replace(" ", ""):
		puzzle.syllables = Syllabifier.split(puzzle.text)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var candidates: PackedStringArray = decoys_for(puzzle.syllables, PackedStringArray(word.get("distractors", [])))
	var wanted: int = DECOYS_BY_HELP[clampi(help_level, 0, 3)]
	puzzle.decoys = _shuffled(candidates, rng).slice(0, wanted)
	puzzle._seed_pool(rng)
	return puzzle


## Intrus possibles pour ces syllabes : d'abord ceux que le parent a donnés
## (`distractors`, mots entiers), puis ceux des graphies concurrentes. Jamais un bon morceau.
static func decoys_for(syl: PackedStringArray, distractors: PackedStringArray = PackedStringArray()) -> PackedStringArray:
	var out := PackedStringArray()
	for distractor: String in distractors:
		var piece: String = _piece_from_distractor(syl, distractor)
		if piece != "" and not out.has(piece) and not syl.has(piece):
			out.append(piece)
	for s: String in syl:
		for variant: String in _sound_variants(s):
			if not out.has(variant) and not syl.has(variant):
				out.append(variant)
	return out


## Pose le morceau `pool_index` dans la première case vide. Faux si impossible.
func place(pool_index: int) -> bool:
	if pool_index < 0 or pool_index >= pool.size():
		return false
	var slot: int = placed.find("")
	if slot < 0:
		return false
	placed[slot] = pool[pool_index]
	pool.remove_at(pool_index)
	return true


## Rend au tas le morceau de la case `slot` (sauf case donnée). Faux si rien à rendre.
func take_back(slot: int) -> bool:
	if slot < given or slot >= placed.size() or placed[slot] == "":
		return false
	pool.append(placed[slot])
	placed[slot] = ""
	return true


func is_full() -> bool:
	return not placed.has("")


func is_correct() -> bool:
	return placed == syllables


## L'enfant réessaie : les cases non données se vident, leurs morceaux reviennent au tas.
func reset() -> void:
	for slot: int in range(given, placed.size()):
		take_back(slot)


## Indice : retire un intrus. Faux s'il n'y en a plus.
func remove_decoy() -> bool:
	if decoys.is_empty():
		return false
	var decoy: String = decoys[decoys.size() - 1]
	decoys.remove_at(decoys.size() - 1)
	var at: int = pool.find(decoy)
	if at >= 0:
		pool.remove_at(at)
	else:
		var slot: int = placed.find(decoy)
		if slot >= given:
			placed[slot] = ""
	return true


## Indice : la première syllabe est posée et reste en place. Faux si le mot n'en a qu'une
## (ce serait donner la réponse) ou si elle est déjà donnée.
func give_first() -> bool:
	if syllables.size() < 2 or given > 0:
		return false
	reset()
	var at: int = pool.find(syllables[0])
	if at < 0:
		return false
	pool.remove_at(at)
	placed[0] = syllables[0]
	given = 1
	return true


## Montre la bonne réponse : toutes les cases sont posées, le tas se vide.
func fill_answer() -> void:
	placed = syllables.duplicate()
	pool = PackedStringArray()
	decoys = PackedStringArray()


func _seed_pool(rng: RandomNumberGenerator) -> void:
	var pieces: PackedStringArray = syllables.duplicate()
	pieces.append_array(decoys)
	pool = _shuffled(pieces, rng)
	# Le tas ne montre jamais les bons morceaux déjà dans l'ordre.
	if pool.size() >= 2 and pool.slice(0, syllables.size()) == syllables:
		pool.append(pool[0])
		pool.remove_at(0)
	placed = PackedStringArray()
	placed.resize(syllables.size())
	placed.fill("")
	given = 0


static func _shuffled(items: PackedStringArray, rng: RandomNumberGenerator) -> PackedStringArray:
	var out: PackedStringArray = items.duplicate()
	for i: int in range(out.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: String = out[i]
		out[i] = out[j]
		out[j] = tmp
	return out


## « chapo » pour « cha-peau » donne « po » : le distracteur garde toutes les syllabes sauf une.
static func _piece_from_distractor(syl: PackedStringArray, distractor: String) -> String:
	var word: String = distractor.replace(" ", "")
	for k: int in syl.size():
		var head: String = "".join(syl.slice(0, k))
		var tail: String = "".join(syl.slice(k + 1))
		if word.length() <= head.length() + tail.length():
			continue
		if word.begins_with(head) and word.ends_with(tail):
			var middle: String = word.substr(head.length(), word.length() - head.length() - tail.length())
			if middle != syl[k]:
				return middle
	return ""


## Variantes d'une syllabe où une graphie est remplacée par une autre du même son.
static func _sound_variants(syllable: String) -> PackedStringArray:
	var out := PackedStringArray()
	var low: String = syllable.to_lower()
	for group: Array in SOUND_GROUPS:
		# La graphie la plus longue d'abord : « eau » avant « au » avant « o ».
		for member: String in group:
			var at: int = low.find(member)
			if at < 0:
				continue
			if not _same_sound_at(low, at, member):
				break
			for other: String in group:
				if other == member:
					continue
				var variant: String = syllable.substr(0, at) + other + syllable.substr(at + member.length())
				if variant != syllable and not out.has(variant):
					out.append(variant)
			break
	return out


## [début, fin[ de la première graphie ambiguë (« eau » dans « peau »), ou (-1, -1) s'il n'y en a pas :
## le passage où un intrus du même son existe (même repérage que _sound_variants).
static func ambiguous_span(syllable: String) -> Vector2i:
	var low: String = syllable.to_lower()
	for group: Array in SOUND_GROUPS:
		for member: String in group:
			var at: int = low.find(member)
			if at < 0:
				continue
			if not _same_sound_at(low, at, member):
				break
			return Vector2i(at, at + member.length())
	return Vector2i(-1, -1)


## Faux quand la graphie trouvée fait partie d'un autre son : voyelle nasale (« bon »,
## « pain »), « ou » ou « oi » (« roi »). Remplacer là donnerait un intrus qui ne sonne pas pareil.
static func _same_sound_at(low: String, at: int, member: String) -> bool:
	var vowels: String = Syllabifier.VOWELS
	var after: int = at + member.length()
	var next: String = low[after] if after < low.length() else ""
	var next_next: String = low[after + 1] if after + 1 < low.length() else ""
	if not vowels.contains(member[member.length() - 1]):
		return true
	if next != "" and "nm".contains(next) and (next_next == "" or not vowels.contains(next_next)):
		return false
	if member == "o" and next != "" and "iu".contains(next):
		return false
	return true
