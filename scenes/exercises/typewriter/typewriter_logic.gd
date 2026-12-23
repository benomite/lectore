class_name TypewriterLogic
extends RefCounted
## Logique pure du gabarit `typewriter` (docs/02) : le mot tapé contre le mot dicté, les indices,
## et le cadran (quelle lettre le stick montre). Aucun nœud ici : tout se teste sans scène.

const LETTERS: PackedStringArray = [
	"a", "b", "c", "d", "e", "f", "g", "h", "i", "j", "k", "l", "m",
	"n", "o", "p", "q", "r", "s", "t", "u", "v", "w", "x", "y", "z",
]
## Le deuxième cadran, derrière le bouton des accents (et le trait d'union, l'apostrophe).
const ACCENTS: PackedStringArray = [
	"é", "è", "ê", "ë", "à", "â", "î", "ï", "ô", "ù", "û", "ü", "ç", "œ", "-", "'",
]
## En dessous de cette poussée du stick (0 à 1), aucune lettre n'est montrée.
const DEADZONE: float = 0.5
const HINT_FIRST_LETTER: String = "first_letter"
const HINT_MORE_LETTERS: String = "more_letters"


## Le mot tapé est-il le mot dicté ? Les accents comptent (c'est de l'orthographe) ;
## la casse et les espaces autour non.
static func matches(typed: String, expected: String) -> bool:
	return _clean(typed) == _clean(expected)


## Combien de lettres du début sont justes.
static func common_prefix(typed: String, expected: String) -> int:
	var a: String = _clean(typed)
	var b: String = _clean(expected)
	var n: int = 0
	while n < a.length() and n < b.length() and a[n] == b[n]:
		n += 1
	return n


## Le papier : les lettres tapées, puis un blanc par lettre qui reste (« c h _ _ _ _ »).
static func slots_text(typed: String, expected: String) -> String:
	var parts := PackedStringArray()
	var length: int = _clean(expected).length()
	for i: int in maxi(length, typed.length()):
		parts.append(typed[i] if i < typed.length() else "_")
	return " ".join(parts)


## L'indice : les `revealed` premières lettres du mot, le reste en blancs (« c _ _ _ _ _ _ »).
static func hint_pattern(expected: String, revealed: int) -> String:
	var word: String = _clean(expected)
	var parts := PackedStringArray()
	for i: int in word.length():
		parts.append(word[i] if i < revealed else "_")
	return " ".join(parts)


## Combien de lettres l'indice dévoile après `attempt` essais ratés : la première lettre d'abord,
## ensuite les lettres justes de l'enfant plus la suivante. Jamais le mot entier (il reste à écrire).
static func revealed_for(typed: String, expected: String, attempt: int) -> int:
	var word_length: int = _clean(expected).length()
	var wanted: int = 1 if attempt <= 1 else maxi(2, common_prefix(typed, expected) + 1)
	return clampi(wanted, 1, maxi(1, word_length - 1))


## Le nom de l'aide donnée (pour `help_used`).
static func hint_name(attempt: int) -> String:
	return HINT_FIRST_LETTER if attempt <= 1 else HINT_MORE_LETTERS


## L'index du cadran que montre le stick (`x` vers la droite, `y` vers le bas), -1 sans poussée.
## Le haut est la première case ; on tourne dans le sens des aiguilles d'une montre.
static func index_at(stick: Vector2, count: int) -> int:
	if count <= 0 or stick.length() < DEADZONE:
		return -1
	var angle: float = fposmod(atan2(stick.x, -stick.y), TAU)
	return roundi(angle / TAU * count) % count


## Un cran de plus (+1) ou de moins (-1) sur le cadran, en bouclant.
static func step(index: int, delta: int, count: int) -> int:
	if count <= 0:
		return 0
	return posmod(index + delta, count)


## La place (centre) de la case `index` sur un cadran de `count` cases, de rayon `radius`.
static func position_at(index: int, count: int, radius: float) -> Vector2:
	var angle: float = float(index) / float(maxi(1, count)) * TAU
	return Vector2(sin(angle), -cos(angle)) * radius


static func _clean(text: String) -> String:
	return text.strip_edges().to_lower()
