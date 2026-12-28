class_name SpellingPuzzle
extends RefCounted
## Logique pure des gabarits d'orthographe `odd_one_out`, `tricky_part` et `letter_stamps` (docs/02).
## Toutes les mauvaises graphies sonnent comme le bon mot : on ne les distingue qu'en lisant.
## Les intrus viennent d'abord du parent (`distractors`, `tricky` de la liste hebdo, docs/05),
## puis des graphies concurrentes d'un même son (FixLabelPuzzle.SOUND_GROUPS).

## Les gabarits d'orthographe : ils entrent dans la semaine à la tournée 2 (#62), jamais à la découverte.
const TEMPLATES: PackedStringArray = ["odd_one_out", "tricky_part", "letter_stamps"]

## Nombre d'intrus selon le niveau d'aide du mot (0 à 3), pour les choix de colis et de morceaux.
const CHOICE_DECOYS_BY_HELP: PackedInt32Array = [2, 2, 1, 1]
## Tampons en plus des lettres du mot : 3 ou 4 au début, moins quand l'aide monte (docs/02).
const STAMP_DECOYS_BY_HELP: PackedInt32Array = [4, 3, 2, 1]
## Lettres proposées en intrus, proches par le son ou par la forme.
const LETTER_DECOYS: String = "oueiasctlmnpdbgqzvfxy"
const VOWELS: String = "aeiouy"
## Noms des aides données en indice (ExerciseResult.help_used).
const HINT_FEWER_DECOYS: String = "fewer_decoys"
const HINT_NEXT_LETTER: String = "next_letter"
const HINT_TRICKY_LETTERS: String = "tricky_letters"


## Le mot écrit (`text` de la liste hebdo).
static func word_text(word: Dictionary) -> String:
	return str(word.get("text", word.get("id", ""))).strip_edges()


## Ce qu'on dit pour faire entendre le mot : `display` (« le chapeau »), sinon `text`.
static func spoken_text(word: Dictionary) -> String:
	return str(word.get("display", word_text(word)))


## Les syllabes du mot (celles de la liste, sinon le découpage automatique).
static func syllables_of(word: Dictionary) -> PackedStringArray:
	var text: String = word_text(word)
	var syl: Variant = word.get("syllables", [])
	var out: PackedStringArray = PackedStringArray(syl) if syl is Array or syl is PackedStringArray else PackedStringArray()
	if out.is_empty() or "".join(out) != text.replace(" ", ""):
		out = Syllabifier.split(text)
	return out


# --- odd_one_out ---


## Les mauvaises graphies du mot, de la plus plausible à la moins plausible : celles du parent,
## puis une syllabe réécrite autrement, puis (à défaut) une voyelle changée. Sans doublon.
static func misspellings(word: Dictionary) -> PackedStringArray:
	var text: String = word_text(word)
	var out := PackedStringArray()
	for distractor: Variant in word.get("distractors", []):
		var d: String = str(distractor).strip_edges()
		if d != "" and d != text and not out.has(d):
			out.append(d)
	var syl: PackedStringArray = syllables_of(word)
	for k: int in syl.size():
		for variant: String in FixLabelPuzzle.decoys_for(PackedStringArray([syl[k]])):
			var rewritten: String = "".join(syl.slice(0, k)) + variant + "".join(syl.slice(k + 1))
			if text.contains(" "):
				rewritten = _respace(text, rewritten)
			if rewritten != text and not out.has(rewritten):
				out.append(rewritten)
	for variant: String in _vowel_swaps(text):
		if not out.has(variant):
			out.append(variant)
	return out


## Une question « le bon mot parmi les intrus » : les colis, mélangés, et la bonne réponse.
static func build_odd_one_out(word: Dictionary, help_level: int, seed: int) -> Dictionary:
	var text: String = word_text(word)
	var wanted: int = CHOICE_DECOYS_BY_HELP[clampi(help_level, 0, 3)]
	var decoys: PackedStringArray = misspellings(word).slice(0, wanted)
	return {
		"answer": text,
		"decoys": decoys,
		"choices": _shuffled_choices(text, decoys, seed),
		"full": text,
		"spoken": spoken_text(word),
	}


# --- tricky_part ---


## Le passage difficile du mot : [début, fin[ dans `text`. Celui du parent (`tricky`), sinon la
## première graphie ambiguë, sinon la dernière syllabe. Jamais vide.
static func tricky_span(word: Dictionary) -> Vector2i:
	var text: String = word_text(word)
	var given: Variant = word.get("tricky", [])
	if given is Array and given.size() == 2:
		var a: int = int(given[0])
		var b: int = int(given[1])
		if a >= 0 and b > a and b <= text.length():
			return Vector2i(a, b)
	var syl: PackedStringArray = syllables_of(word)
	var start: int = 0
	for s: String in syl:
		var found: Vector2i = FixLabelPuzzle.ambiguous_span(s)
		if found.x >= 0:
			return Vector2i(start + found.x, start + found.y)
		start += s.length()
	var last: String = syl[syl.size() - 1] if not syl.is_empty() else text
	return Vector2i(maxi(text.length() - last.length(), 0), text.length())


## Le passage difficile du mot, dit à l'enfant qui s'est trompé : « Attention à « eau » dans gâteau. »
static func tricky_hint(word: Dictionary) -> String:
	var text: String = word_text(word)
	var span: Vector2i = tricky_span(word)
	return "Attention à « %s » dans %s." % [text.substr(span.x, span.y - span.x), text]


## Une question « le piège seul » : `chap _ _ _` et trois morceaux (eau, o, aux).
static func build_tricky_part(word: Dictionary, help_level: int, seed: int) -> Dictionary:
	var text: String = word_text(word)
	var span: Vector2i = tricky_span(word)
	var prefix: String = text.substr(0, span.x)
	var piece: String = text.substr(span.x, span.y - span.x)
	var suffix: String = text.substr(span.y)
	var wanted: int = CHOICE_DECOYS_BY_HELP[clampi(help_level, 0, 3)]
	var decoys := PackedStringArray()
	# Le morceau que donne chaque mauvaise graphie du mot à la même place.
	for wrong: String in misspellings(word):
		if wrong.begins_with(prefix) and wrong.ends_with(suffix) and wrong.length() > prefix.length() + suffix.length():
			var middle: String = wrong.substr(prefix.length(), wrong.length() - prefix.length() - suffix.length())
			if middle != piece and not decoys.has(middle):
				decoys.append(middle)
	for variant: String in FixLabelPuzzle.decoys_for(PackedStringArray([piece])):
		if variant != piece and not decoys.has(variant):
			decoys.append(variant)
	for variant: String in _vowel_swaps(piece):
		if variant != piece and not decoys.has(variant):
			decoys.append(variant)
	decoys = decoys.slice(0, wanted)
	return {
		"answer": piece,
		"decoys": decoys,
		"choices": _shuffled_choices(piece, decoys, seed),
		"prefix": prefix,
		"suffix": suffix,
		"blank": blank_word(prefix, piece.length(), suffix),
		"full": text,
		"spoken": spoken_text(word),
	}


## `chap _ _ _` : une case par lettre manquante.
static func blank_word(prefix: String, missing: int, suffix: String) -> String:
	var parts := PackedStringArray()
	if prefix != "":
		parts.append(prefix)
	for i: int in missing:
		parts.append("_")
	if suffix != "":
		parts.append(suffix)
	return " ".join(parts)


# --- letter_stamps ---


## Les lettres à tamponner, dans l'ordre (espaces et apostrophes ne sont pas des tampons).
static func letters_of(word: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	for ch: String in word_text(word):
		if ch != " " and ch != "'" and ch != "’":
			out.append(ch)
	return out


## Le présentoir de tampons : les lettres du mot (une fois chacune) et quelques intrus,
## mélangés. Un tampon sert autant de fois qu'on veut. Les accents sont des lettres.
static func stamps_for(word: Dictionary, help_level: int, seed: int) -> PackedStringArray:
	var stamps := PackedStringArray()
	for l: String in letters_of(word):
		if not stamps.has(l):
			stamps.append(l)
	var wanted: int = STAMP_DECOYS_BY_HELP[clampi(help_level, 0, 3)]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var pool := PackedStringArray()
	for ch: String in LETTER_DECOYS:
		if not stamps.has(ch):
			pool.append(ch)
	var decoys := PackedStringArray()
	while decoys.size() < wanted and not pool.is_empty():
		var at: int = rng.randi_range(0, pool.size() - 1)
		decoys.append(pool[at])
		pool.remove_at(at)
	stamps.append_array(decoys)
	return _shuffled(stamps, rng)


# --- Interne ---


static func _shuffled_choices(answer: String, decoys: PackedStringArray, seed: int) -> PackedStringArray:
	var all := PackedStringArray([answer])
	all.append_array(decoys)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	return _shuffled(all, rng)


static func _shuffled(items: PackedStringArray, rng: RandomNumberGenerator) -> PackedStringArray:
	var out: PackedStringArray = items.duplicate()
	for i: int in range(out.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: String = out[i]
		out[i] = out[j]
		out[j] = tmp
	return out


## Le mot dont une voyelle a changé : dernier recours quand les graphies concurrentes manquent.
static func _vowel_swaps(text: String) -> PackedStringArray:
	var out := PackedStringArray()
	for i: int in range(text.length() - 1, -1, -1):
		var ch: String = text[i]
		if not VOWELS.contains(ch):
			continue
		for other: String in "oaeiu":
			if other != ch:
				var swapped: String = text.substr(0, i) + other + text.substr(i + 1)
				if not out.has(swapped):
					out.append(swapped)
	return out


## Remet les espaces du mot d'origine dans une graphie réécrite (« il faut »).
static func _respace(original: String, rewritten: String) -> String:
	var out: String = ""
	var at: int = 0
	for ch: String in original:
		if ch == " ":
			out += " "
		elif at < rewritten.length():
			out += rewritten[at]
			at += 1
	return out + rewritten.substr(at)
