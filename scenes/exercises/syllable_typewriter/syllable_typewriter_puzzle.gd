class_name SyllableTypewriterPuzzle
extends RefCounted
## Logique pure du gabarit `syllable_typewriter` (docs/02) : la machine à écrire à syllabes.
## L'enfant écrit le mot d'une lettre syllabe par syllabe, en choisissant chaque syllabe parmi la
## bonne et ses sosies (« teau » / « to » / « tô » / « tau »), puis il finit le mot avec quelques
## lettres seules quand il en faut (lettres muettes de la fin : « petit » = pe + ti + t).
## Aucune saisie au clavier : on choisit une puce, elle se tape dans le blanc.

## Les lettres muettes qui finissent un mot (« chat », « petit », « souris », « oiseaux »).
const SILENT_ENDINGS: String = "stxdzp"
## Lettres proposées en plus de la bonne pour finir le mot.
const LETTER_DECOYS: PackedStringArray = ["s", "t", "x", "d", "z", "p"]
## Nombre d'intrus par puce selon le niveau d'aide du mot (0 à 3).
const DECOYS_BY_HELP: PackedInt32Array = [3, 2, 1, 0]
const HINT_FEWER_DECOYS: String = "fewer_decoys"

enum Phase { SYLLABLES, LETTERS, DONE }

var word_id: String = ""
## Le mot écrit (`text` de la liste hebdo).
var text: String = ""
## Ce qu'on dit pour faire entendre le mot (`display`, sinon `text`).
var spoken: String = ""
## Le déterminant qui précède le mot dans la phrase (« le », « l' »), "" s'il n'y en a pas.
var article: String = ""
## Le découpage du mot (docs/05 `syllables`).
var syllables: PackedStringArray = PackedStringArray()
## Ce qu'on tape, dans l'ordre : les syllabes (la dernière sans ses lettres muettes), puis ces lettres.
var units: PackedStringArray = PackedStringArray()
## Combien de ces morceaux sont des syllabes (les suivants sont des lettres seules).
var syllable_count: int = 0
## Ce qui est déjà tapé dans le blanc.
var typed: PackedStringArray = PackedStringArray()
## Les puces proposées pour chaque morceau : le bon et ses intrus encore proposés, dans l'ordre d'affichage.
var choices: Array[PackedStringArray] = []
## Les intrus de chaque morceau encore proposés (pour l'indice).
var decoys: Array[PackedStringArray] = []


## Prépare le puzzle d'un item (`id` / `text` / `display` / `syllables` / `distractors`,
## voir docs/05) ; `seed` rend le mélange des puces reproductible.
static func create(word: Dictionary, help_level: int, seed: int) -> SyllableTypewriterPuzzle:
	var puzzle := SyllableTypewriterPuzzle.new()
	puzzle.word_id = str(word.get("id", ""))
	puzzle.text = str(word.get("text", puzzle.word_id))
	puzzle.spoken = str(word.get("display", puzzle.text))
	puzzle.article = article_of(puzzle.spoken, puzzle.text)
	var syl: Variant = word.get("syllables", [])
	puzzle.syllables = PackedStringArray(syl) if syl is Array or syl is PackedStringArray else PackedStringArray()
	if puzzle.syllables.is_empty() or "".join(puzzle.syllables) != puzzle.text.replace(" ", ""):
		puzzle.syllables = Syllabifier.split(puzzle.text)
	var distractors := PackedStringArray(word.get("distractors", []))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var wanted: int = DECOYS_BY_HELP[clampi(help_level, 0, 3)]

	var last: int = puzzle.syllables.size() - 1
	var ending: PackedStringArray = split_ending(puzzle.syllables[last]) if last >= 0 else PackedStringArray()
	for k: int in puzzle.syllables.size():
		puzzle.units.append(ending[0] if k == last else puzzle.syllables[k])
	puzzle.syllable_count = puzzle.units.size()
	if last >= 0 and ending[1] != "":
		puzzle.units.append(ending[1])

	for k: int in puzzle.units.size():
		var candidates: PackedStringArray
		if k < puzzle.syllable_count:
			candidates = _syllable_decoys(puzzle.syllables, k, distractors, puzzle.units[k], ending[1] if k == last else "", rng)
		else:
			candidates = _shuffled(_letter_decoys(puzzle.units[k]), rng)
		var picked: PackedStringArray = candidates.slice(0, wanted)
		var pieces: PackedStringArray = picked.duplicate()
		pieces.append(puzzle.units[k])
		var shown: PackedStringArray = _shuffled(pieces, rng)
		puzzle.choices.append(shown)
		puzzle.decoys.append(picked)
	return puzzle


## Le déterminant d'un mot affiché : « le » pour « le gâteau », « l' » pour « l'oiseau ».
static func article_of(display: String, word: String) -> String:
	if word.is_empty() or display == word or not display.ends_with(word):
		return ""
	return display.substr(0, display.length() - word.length()).strip_edges()


## [radical, lettre muette] pour la dernière syllabe ; la lettre est "" s'il n'y en a pas.
## « tit » donne [« ti », « t »] ; « teau » reste seule. Le radical finit toujours par une voyelle.
static func split_ending(last: String) -> PackedStringArray:
	if last.length() < 2:
		return PackedStringArray([last, ""])
	var tail: String = last.substr(last.length() - 1)
	var stem: String = last.substr(0, last.length() - 1)
	if SILENT_ENDINGS.contains(tail.to_lower()) and Syllabifier.VOWELS.contains(stem.substr(stem.length() - 1).to_lower()):
		return PackedStringArray([stem, tail])
	return PackedStringArray([last, ""])


## Sosies d'une syllabe : d'abord ce que le parent a donné (`distractors`, mots entiers), puis
## les graphies concurrentes du même son (FixLabelPuzzle), puis « o » → « ô ». Jamais la bonne
## syllabe. Pour la dernière syllabe, la lettre muette est retirée des sosies qui la portent.
static func decoys_at(syl: PackedStringArray, k: int, distractors: PackedStringArray = PackedStringArray()) -> PackedStringArray:
	var out := PackedStringArray()
	var found := PackedStringArray()
	for distractor: String in distractors:
		found.append(_piece_at(syl, distractor, k))
	found.append_array(FixLabelPuzzle._sound_variants(syl[k]))
	for piece: String in found:
		for form: String in _with_circumflex(piece):
			if form != "" and form != syl[k] and not out.has(form):
				out.append(form)
	return out


## « to » donne aussi « tô » : la graphie accentuée est un sosie de plus.
static func _with_circumflex(piece: String) -> PackedStringArray:
	var out := PackedStringArray([piece])
	if piece.ends_with("o"):
		out.append(piece.substr(0, piece.length() - 1) + "ô")
	return out


## Les sosies de la syllabe `k`, mélangés, prêts à servir de puces à côté de `unit`. Quand le mot
## n'en donne pas assez, les autres syllabes du mot passent après : elles sont fausses à cette place.
static func _syllable_decoys(syl: PackedStringArray, k: int, distractors: PackedStringArray, unit: String, silent: String, rng: RandomNumberGenerator) -> PackedStringArray:
	var real := PackedStringArray()
	for piece: String in decoys_at(syl, k, distractors):
		var form: String = piece.trim_suffix(silent) if silent != "" and piece.ends_with(silent) else piece
		if form != "" and form != unit and not real.has(form):
			real.append(form)
	var others := PackedStringArray()
	for other: String in syl:
		if other != syl[k] and other != unit and not real.has(other) and not others.has(other):
			others.append(other)
	var out: PackedStringArray = _shuffled(real, rng)
	out.append_array(_shuffled(others, rng))
	return out


static func _letter_decoys(letter: String) -> PackedStringArray:
	var out := PackedStringArray()
	for other: String in LETTER_DECOYS:
		if other != letter.to_lower():
			out.append(other)
	return out


## Ce que la phase actuelle demande.
func phase() -> Phase:
	if typed.size() >= units.size():
		return Phase.DONE
	return Phase.SYLLABLES if typed.size() < syllable_count else Phase.LETTERS


func is_complete() -> bool:
	return typed.size() >= units.size()


## Le morceau attendu maintenant ("" quand le mot est fini).
func expected() -> String:
	return units[typed.size()] if typed.size() < units.size() else ""


## Les puces proposées maintenant.
func chips() -> PackedStringArray:
	return choices[typed.size()] if typed.size() < choices.size() else PackedStringArray()


## Tape la puce `index` dans le blanc. Vrai si c'est le bon morceau (il s'écrit et on passe au
## suivant), faux sinon (rien ne bouge : on réessaie sans pénalité).
func pick(index: int) -> bool:
	var shown: PackedStringArray = chips()
	if index < 0 or index >= shown.size():
		return false
	if shown[index] != expected():
		return false
	typed.append(shown[index])
	return true


## Le mot écrit jusqu'ici.
func written() -> String:
	return "".join(typed)


## Ce que montre le blanc, par syllabe colorée : les lettres de la fin se collent à la dernière
## syllabe (« ti » + « t » → « tit »), comme dans le mot écrit.
func display_pieces() -> PackedStringArray:
	var out := PackedStringArray()
	for i: int in typed.size():
		if i < syllable_count:
			out.append(typed[i])
		elif not out.is_empty():
			out[out.size() - 1] += typed[i]
	return out


## Indice : retire un sosie de la puce en cours. Faux s'il n'y en a plus.
func remove_decoy() -> bool:
	var at: int = typed.size()
	if at >= decoys.size() or decoys[at].is_empty():
		return false
	var decoy: String = decoys[at][decoys[at].size() - 1]
	decoys[at].remove_at(decoys[at].size() - 1)
	var shown: PackedStringArray = choices[at]
	shown.remove_at(shown.find(decoy))
	choices[at] = shown
	return true


## Montre la bonne réponse : tout le mot est écrit.
func fill_answer() -> void:
	typed = units.duplicate()


static func _shuffled(items: PackedStringArray, rng: RandomNumberGenerator) -> PackedStringArray:
	var out: PackedStringArray = items.duplicate()
	for i: int in range(out.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: String = out[i]
		out[i] = out[j]
		out[j] = tmp
	return out


## La syllabe `k` d'un mot que le parent a donné comme faux (« chapo » pour « cha-peau » à k = 1 donne « po »).
static func _piece_at(syl: PackedStringArray, distractor: String, k: int) -> String:
	var word: String = distractor.replace(" ", "")
	var head: String = "".join(syl.slice(0, k))
	var tail: String = "".join(syl.slice(k + 1))
	if word.length() <= head.length() + tail.length():
		return ""
	if word.begins_with(head) and word.ends_with(tail):
		var middle: String = word.substr(head.length(), word.length() - head.length() - tail.length())
		if middle != syl[k]:
			return middle
	return ""
