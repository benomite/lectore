class_name Syllabifier
extends RefCounted
## Découpage syllabique écrit, selon la convention scolaire
## (docs/06-espace-parent.md, docs/09-questions-ouvertes.md question 6).
##
## Logique pure, sans état. Garantie : "".join(split(texte)) redonne le texte
## sans ses espaces, quel que soit le texte (le découpage ne pose que des coupures).
##
## Règles appliquées :
## - une consonne entre deux voyelles va avec la seconde (ca-deau) ;
## - deux consonnes se séparent (par-tir, bal-lon), sauf consonne + l/r (ta-ble, a-dres-se) ;
## - trois consonnes ou plus : seule la dernière part, ou les deux dernières si elles sont
##   inséparables (ins-tant, mer-cre-di) ;
## - digrammes et trigrammes jamais coupés : ch, ph, th, rh, gn, qu, gu (devant e, i, y),
##   et les voyelles qui se suivent (ou, oi, ai, eau, ain, ie…) ;
## - le e muet final forme sa syllabe écrite (por-te, mai-son) ;
## - hiatus coupés : tréma (ma-ïs), é suivi d'une voyelle (ré-a-li-té, sauf « ée » final),
##   voyelle + é/è/ê (po-è-me), i ou u après consonne + l/r (cri-er, cru-el), ou + e (jou-er) ;
## - y entre deux voyelles est une consonne (cra-yon) ;
## - apostrophe : la lettre élidée part avec la suite (au-jour-d'hui) ; trait d'union : on
##   coupe juste après (arc-en-ciel → « arc- », « en- », « ciel »).

enum Kind { VOWEL, CONSONANT, HYPHEN, ELIDED }

const VOWELS := "aàâäeéèêëiîïoôöuùûüyÿœæ"
const TREMA := "ëïüÿ"
const ACCENTED_E := "éèê"
const SEMIVOWELS := "iuy"
const APOSTROPHES := "'’"
const HYPHEN := "-"
## Après « g », un « u » suivi de l'une de ces lettres ne se prononce pas (gui-ta-re).
const SILENT_U_AFTER_G := "eéèêëiîy"
## Premières consonnes des groupes inséparables consonne + r, consonne + l.
const CLUSTER_BEFORE_R: Array[String] = ["b", "c", "d", "f", "g", "k", "p", "t", "v", "ch", "ph", "th"]
const CLUSTER_BEFORE_L: Array[String] = ["b", "c", "f", "g", "k", "p", "ch", "ph"]
## Ce qui peut suivre un e muet en fin de mot (crie, cries, crient).
const MUTE_E_TAILS: Array[String] = ["", "s", "nt"]


## Découpe un mot (ou une expression : les espaces séparent des mots, et disparaissent).
static func split(text: String) -> PackedStringArray:
	var syllables := PackedStringArray()
	for word: String in text.split(" ", false):
		syllables.append_array(_split_word(word))
	return syllables


static func _split_word(word: String) -> PackedStringArray:
	var low := _lower(word)
	var units := _units(low)
	var vowel_indices: Array[int] = []
	for index: int in units.size():
		if units[index]["kind"] == Kind.VOWEL:
			vowel_indices.append(index)
	if vowel_indices.size() < 2:
		return PackedStringArray([word])
	var syllables := PackedStringArray()
	var start := 0
	for v: int in vowel_indices.size() - 1:
		var cut := _cut_between(units, vowel_indices[v], vowel_indices[v + 1])
		syllables.append(word.substr(start, cut - start))
		start = cut
	syllables.append(word.substr(start))
	return syllables


## Minuscules caractère par caractère, pour garder les mêmes positions que le mot.
static func _lower(word: String) -> String:
	var low := ""
	for index: int in word.length():
		var lowered := word[index].to_lower()
		low += lowered if lowered.length() == 1 else word[index]
	return low


## Position de la coupure entre deux noyaux vocaliques (indices dans `units`).
static func _cut_between(units: Array[Dictionary], first: int, second: int) -> int:
	for index: int in range(second - 1, first, -1):
		if units[index]["kind"] == Kind.HYPHEN:
			return units[index]["end"]
	for index: int in range(first + 1, second):
		if units[index]["kind"] == Kind.ELIDED:
			return units[index]["start"]
	var consonants := second - first - 1
	if consonants <= 1:
		return units[first + 1]["start"]
	if _inseparable(units[second - 2], units[second - 1]):
		return units[second - 2]["start"]
	return units[second - 1]["start"]


## Découpe le mot en unités : noyaux vocaliques, consonnes (digrammes compris),
## traits d'union et lettres élidées (« d' », « qu' »).
static func _units(low: String) -> Array[Dictionary]:
	var units: Array[Dictionary] = []
	var length := low.length()
	var index := 0
	while index < length:
		var letter := low[index]
		if letter == HYPHEN:
			units.append(_unit(low, index, index + 1, Kind.HYPHEN))
			index += 1
		elif APOSTROPHES.contains(letter):
			var last: Dictionary = units.back() if not units.is_empty() else {}
			if not last.is_empty() and last["kind"] == Kind.CONSONANT and last["end"] == index:
				last["end"] = index + 1
				last["kind"] = Kind.ELIDED
			else:
				units.append(_unit(low, index, index + 1, Kind.ELIDED))
			index += 1
		elif _is_vowel_at(low, index):
			var run_end := index + 1
			while run_end < length and _is_vowel_at(low, run_end):
				run_end += 1
			_append_vowel_run(units, low, index, run_end)
			index = run_end
		else:
			var size := _consonant_size(low, index)
			units.append(_unit(low, index, index + size, Kind.CONSONANT))
			index += size
	return units


static func _unit(low: String, start: int, end: int, kind: Kind) -> Dictionary:
	return {"start": start, "end": end, "kind": kind, "text": low.substr(start, end - start)}


## Un y devant une voyelle est une consonne (cra-yon, yeux).
static func _is_vowel_at(low: String, index: int) -> bool:
	var letter := low[index]
	if not VOWELS.contains(letter):
		return false
	if letter == "y" and index + 1 < low.length() and VOWELS.contains(low[index + 1]):
		return false
	return true


static func _consonant_size(low: String, index: int) -> int:
	if index + 1 >= low.length():
		return 1
	var letter := low[index]
	var next := low[index + 1]
	if next == "h" and "cptr".contains(letter):
		return 2
	if letter == "g" and next == "n":
		return 2
	if letter == "q" and (next == "u" or next == "û"):
		return 2
	if (
		letter == "g"
		and next == "u"
		and index + 2 < low.length()
		and SILENT_U_AFTER_G.contains(low[index + 2])
	):
		return 2
	return 1


## Coupe une suite de voyelles là où il y a hiatus, et ajoute les noyaux obtenus.
static func _append_vowel_run(units: Array[Dictionary], low: String, start: int, end: int) -> void:
	var after_consonant: bool = not units.is_empty() and units.back()["kind"] == Kind.CONSONANT
	var after_cluster: bool = (
		units.size() >= 2 and _inseparable(units[units.size() - 2], units[units.size() - 1])
	)
	var nucleus_start := start
	for index: int in range(start + 1, end):
		if _is_hiatus(low, start, index, after_consonant, after_cluster):
			units.append(_unit(low, nucleus_start, index, Kind.VOWEL))
			nucleus_start = index
	units.append(_unit(low, nucleus_start, end, Kind.VOWEL))


## Vrai si l'on coupe entre low[index - 1] et low[index], dans une suite de voyelles
## commencée en `run_start`.
static func _is_hiatus(
	low: String, run_start: int, index: int, after_consonant: bool, after_cluster: bool
) -> bool:
	var previous := low[index - 1]
	var current := low[index]
	var mute_e := current == "e" and _is_mute_e(low, index)
	if TREMA.contains(current):
		return true
	# jou-er, pou-ée ; mais « ouest » en début de mot.
	if index - 2 >= run_start and low.substr(index - 2, 2) == "ou" and after_consonant:
		return "éè".contains(current) or (current == "e" and not mute_e)
	# cri-er, ou-bli-er, cru-el ; mais « crie », « pluie ».
	if index - 1 == run_start and after_cluster and not mute_e:
		if previous == "i":
			return true
		if previous == "u" and "aeéèo".contains(current):
			return true
	# po-è-me, a-é-ro-port ; mais pi-tié, lu-miè-re.
	if ACCENTED_E.contains(current):
		return not SEMIVOWELS.contains(previous)
	# ré-a-li-té, cré-er ; mais fée, journées.
	if previous == "é":
		return not mute_e
	return false


static func _is_mute_e(low: String, index: int) -> bool:
	return MUTE_E_TAILS.has(low.substr(index + 1))


static func _inseparable(first: Dictionary, second: Dictionary) -> bool:
	if first["kind"] != Kind.CONSONANT or second["kind"] != Kind.CONSONANT:
		return false
	var head: String = first["text"]
	match second["text"]:
		"r":
			return CLUSTER_BEFORE_R.has(head)
		"l":
			return CLUSTER_BEFORE_L.has(head)
	return false
