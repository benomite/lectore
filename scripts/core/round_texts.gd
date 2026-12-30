class_name RoundTexts
extends RefCounted
## Tous les textes qu'une tournée sur une semaine peut faire dire (docs/07) : les clips à générer.
## Port de `week_texts` / `round_texts` de tools/voices/voice_cache.py ; les deux sont comparés
## sur tests/fixtures/round_texts.json. Un texte lu en jeu qui n'est pas ici retombe sur la voix du système.
## Les répliques fixes des exercices se lisent dans les constantes de leurs scripts (elles restent
## disponibles dans un build exporté, contrairement au texte des scripts).

const MAX_STAMPS: int = 20  # « {n} tampons » : une voix par nombre de tampons possible
const MAX_COUNT: int = 5  # PluralChoice.MAX_COUNT
const BUTTON_ACTIONS: Array[StringName] = [&"interact", &"bell", &"read_aloud", &"move"]
const DATA_ROOT: String = "res://data"
const FIX_LABEL: String = "res://scenes/exercises/fix_label/fix_label.gd"
const TYPEWRITER: String = "res://scenes/exercises/typewriter/typewriter.gd"
const TYPEWRITER_LOGIC: String = "res://scenes/exercises/typewriter/typewriter_logic.gd"
const SYLLABLE_TYPEWRITER: String = "res://scenes/exercises/syllable_typewriter/syllable_typewriter.gd"


## L'action dont le nom du bouton est à remplir dans `line` (`{interact}`…), `&""` si aucune.
static func _button_action_of(line: String) -> StringName:
	for action: StringName in BUTTON_ACTIONS:
		if "{%s}" % action in line:
			return action
	return &""


## Mot seul et avec déterminant, pour chaque mot de la liste hebdo (`week.words`, docs/05).
static func week_texts(week: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	var seen: Dictionary = {}
	for word: Variant in week.get("words", []):
		for key: String in ["text", "display"]:
			var t: String = str((word as Dictionary).get(key, ""))
			if t != "" and not seen.has(Speech.normalize(t)):
				seen[Speech.normalize(t)] = true
				out.append(t)
	return out


## Ce que lit l'oiseau bleu pendant une tournée sur `week`, un clip par phrase, sans doublon. `rule_dirs` : les dossiers de règles
## (celui du jeu, plus ceux que le parent aurait sur sa machine).
static func reader_texts(week: Dictionary, rule_dirs: PackedStringArray = PackedStringArray([RuleCatalog.DIR]), data_root: String = DATA_ROOT) -> PackedStringArray:
	var words: Array = week.get("words", [])
	var spoken := PackedStringArray()
	spoken.append_array(week_texts(week))
	var week_words: PackedStringArray = spoken.duplicate()
	spoken.append_array(WordPresentation.spoken_texts(week))

	var round_data: Dictionary = _json(data_root.path_join("round.json"))
	var rewards: PackedStringArray = _reward_names(data_root, "rewards")
	var notables: PackedStringArray = _reward_names(data_root, "notable")
	var villager_lines: Array = []
	for line_ids: Array in (round_data.get("said_by", {}) as Dictionary).values():
		villager_lines.append_array(line_ids)
	var round_lines: Dictionary = round_data.get("lines", {})
	for line_id: String in round_lines:
		if not villager_lines.has(line_id):
			for line: String in _lines_of(round_lines[line_id]):
				spoken.append_array(_spoken_variants(line, rewards, notables))

	# L'étiquette de la récompense, seule : le bouton de lecture la dit sans la phrase autour.
	for r: String in rewards:
		spoken.append(r)
	for r: String in notables:
		spoken.append(r)

	for w: Dictionary in words:
		spoken.append(SpellingPuzzle.tricky_hint(w))
		spoken.append_array(_fix_label_pieces(w))
	for w: Dictionary in words:
		spoken.append_array(_syllable_typewriter_pieces(w))
	# letter_stamps : un tampon se lit comme sa lettre (lettres des mots et tampons intrus a-z).
	var letters: Dictionary = {}
	for ch: String in "abcdefghijklmnopqrstuvwxyz":
		letters[ch] = true
	for w: Dictionary in words:
		for ch: String in str(w["text"]).to_lower():
			if _is_alpha(ch):
				letters[ch] = true
	var sorted_letters: Array = letters.keys()
	sorted_letters.sort()
	spoken.append_array(PackedStringArray(sorted_letters))
	spoken.append_array(_sort_mail_labels(words))

	for rule: Dictionary in _rules(rule_dirs):
		if not (rule.get("templates", []) as Array).has("parcel_count"):
			continue
		spoken.append(str(rule.get("explanation", "")))
		var sentence: String = "{nombre} {nom}"
		var sentences: Array = rule.get("sentences", [])
		if not sentences.is_empty():
			sentence = str((sentences[0] as Dictionary)["text"])
		for item: Dictionary in rule.get("items", []):
			var singular: PackedStringArray = _split_first(str(item["singular"]))
			var plural: PackedStringArray = _split_first(str(item["plural"]))
			var noun_s: String = singular[singular.size() - 1]
			var noun_p: String = plural[plural.size() - 1]
			for count: int in range(1, MAX_COUNT + 1):
				var number: String = singular[0] if count == 1 and singular.size() > 1 else str(count)
				var answer: String = noun_s if count == 1 else noun_p
				spoken.append(_fill(sentence, number, answer))
				spoken.append(_fill(sentence, number, "___"))  # phrase à trou
				# Étiquettes de choix (PluralChoice.build) : la bonne forme et ses intrus.
				var near: String = noun_p if count == 1 else _swapped_plural(noun_p)
				var far: String = _swapped_plural(noun_p) if count == 1 else noun_s
				spoken.append_array(PackedStringArray([answer, near, far]))
		spoken.append_array(_phrases_of(rule))

	# wet_letter (ConjugationChoice) : la consigne « Le verbe finir, avec nous. », et chaque forme
	# (bonne ou intruse) avec son pronom ; la bonne sert aussi à l'indice « Écoute bien : … ».
	for rule: Dictionary in _rules(rule_dirs):
		if not (rule.get("templates", []) as Array).has("wet_letter"):
			continue
		spoken.append(str(rule.get("explanation", "")))
		for item: Dictionary in rule.get("items", []):
			var pronoun: String = str(item["pronoun"])
			spoken.append("Le verbe %s, avec %s." % [item["infinitive"], pronoun])
			var form: String = ConjugationChoice.phrase(item)
			spoken.append(form)
			spoken.append(ConjugationChoice.lesson_line(item))
			for decoy: Variant in item.get("distractors", []):
				spoken.append("%s %s" % [pronoun, decoy])

	# missing_word (MissingWord) : la phrase à trou lue en suspens, la phrase avec chaque mot proposé
	# (étiquettes de choix, bonne réponse) et l'indice de chaque bonne réponse.
	for rule: Dictionary in _rules(rule_dirs):
		if not (rule.get("templates", []) as Array).has(MissingWord.TEMPLATE):
			continue
		var gaps: Dictionary = rule.get("gaps", {})
		for hint: Variant in (gaps.get("hints", {}) as Dictionary).values():
			spoken.append(str(hint))
		for sentence: Dictionary in gaps.get("sentences", []):
			var text: String = str(sentence["text"])
			spoken.append(MissingWord.spoken_blank(text))
			for word: Variant in [sentence["answer"]] + (sentence.get("decoys", []) as Array):
				spoken.append(MissingWord.filled(text, str(word)))

	for rule: Dictionary in _rules(rule_dirs):
		if (rule.get("templates", []) as Array).has(LivingSentence.TEMPLATE):
			spoken.append_array(LivingSentence.spoken_texts(rule))
		if (rule.get("templates", []) as Array).has(Riddle.TEMPLATE):
			spoken.append_array(Riddle.spoken_texts(rule))

	# La leçon de chaque règle (RuleLesson) : titres, lignes, exemples, et ce que dit chaque étape.
	for rule: Dictionary in _rules(rule_dirs):
		spoken.append_array(RuleLesson.texts(rule))

	var villagers: Dictionary = _characters(data_root)
	var slipped_in: PackedStringArray = _words_and_phrases(week_words, rule_dirs)
	for ctx: Dictionary in _json_files(data_root.path_join("contexts")):
		if not villagers.has(ctx.get("character", "")):
			spoken.append_array(_context_texts(ctx, slipped_in))

	spoken.append_array(_letter_texts(words, data_root))
	spoken.append_array(StoryLetter.spoken_texts(StoryLetter.load_data(data_root.path_join("story.json")), words))
	spoken.append_array(_fixed_lines_of_fix_label())
	spoken.append_array(_fixed_lines_of_typewriter())
	spoken.append_array(_fixed_lines_of_syllable_typewriter(words))

	# Le nom de chaque habitant et le mot de sa demande, sur leurs étiquettes.
	for character: Dictionary in villagers.values():
		spoken.append(str(character["name"]))
		if character.has("speech"):
			spoken.append(str(character["speech"]["word"]["text"]))

	# L'album des cartes postales : la devinette et la phrase de chaque carte, sur leurs étiquettes.
	for card: Variant in _json(data_root.path_join("postcards.json")).get("postcards", []):
		spoken.append(str((card as Dictionary).get("riddle", "")))
		spoken.append(str((card as Dictionary).get("text", "")))

	# L'annonce de chaque étape de croissance du village (data/village_growth.json).
	for step: Variant in _json(data_root.path_join("village_growth.json")).get("steps", []):
		spoken.append(str((step as Dictionary).get("text", "")))
		# Puis la consigne du temps libre qui y mène (« Va voir la boulangerie ! »).
		spoken.append(str((step as Dictionary).get("go", "")))

	return unique_clips(spoken)


## Ce que dit chaque habitant avec sa propre voix : { id: clips }.
static func villager_texts(week: Dictionary, rule_dirs: PackedStringArray = PackedStringArray([RuleCatalog.DIR]), data_root: String = DATA_ROOT) -> Dictionary:
	var week_words: PackedStringArray = week_texts(week)
	var slipped_in: PackedStringArray = _words_and_phrases(week_words, rule_dirs)
	var round_data: Dictionary = _json(data_root.path_join("round.json"))
	var rewards: PackedStringArray = _reward_names(data_root, "rewards")
	var notables: PackedStringArray = _reward_names(data_root, "notable")
	var spoken: Dictionary = {}
	var villagers: Dictionary = _characters(data_root)
	for who: String in villagers:
		spoken[who] = _own_texts(villagers[who], week_words)
	for rule: Dictionary in _rules(rule_dirs):
		spoken[RuleLesson.TEACHER] = spoken.get(RuleLesson.TEACHER, PackedStringArray()) + RuleLesson.texts(rule)
	for ctx: Dictionary in _json_files(data_root.path_join("contexts")):
		var who: String = str(ctx.get("character", ""))
		if spoken.has(who):
			spoken[who] = spoken[who] + _context_texts(ctx, slipped_in)
	var said_by: Dictionary = round_data.get("said_by", {})
	for who: String in said_by:
		for line_id: String in said_by[who]:
			for line: String in _lines_of(round_data["lines"][line_id]):
				spoken[who] = spoken.get(who, PackedStringArray()) + _spoken_variants(line, rewards, notables)
	for who: String in spoken:
		spoken[who] = unique_clips(spoken[who])
	return spoken


## Tous les clips d'une tournée, quelle que soit la voix.
static func round_texts(week: Dictionary, rule_dirs: PackedStringArray = PackedStringArray([RuleCatalog.DIR]), data_root: String = DATA_ROOT) -> PackedStringArray:
	var spoken: PackedStringArray = reader_texts(week, rule_dirs, data_root)
	for texts: PackedStringArray in villager_texts(week, rule_dirs, data_root).values():
		spoken.append_array(texts)
	return unique_clips(spoken)


static func unique_clips(texts: PackedStringArray) -> PackedStringArray:
	var seen: Dictionary = {}
	var out := PackedStringArray()
	for text: String in texts:
		for clip: String in Speech.split_clips(text):
			var key: String = Speech.normalize(clip)
			if not seen.has(key):
				seen[key] = true
				out.append(clip)
	return out


static func _own_texts(character: Dictionary, week_words: PackedStringArray) -> PackedStringArray:
	var speech: Dictionary = character.get("speech", {})
	var out := PackedStringArray([str(speech.get("greeting", "")), str(speech.get("request", ""))])
	out.append_array(PackedStringArray(speech.get("chat", [])))
	out.append(str(character.get("farewell", "")))
	if character.has("party"):
		for word: String in week_words:
			out.append(str(character["party"]).replace("{word}", word))
	return out


static func _characters(data_root: String) -> Dictionary:
	var out: Dictionary = {}
	for character: Dictionary in _json_files(data_root.path_join("characters")):
		out[str(character["id"])] = character
	return out


static func _context_texts(ctx: Dictionary, words: PackedStringArray) -> PackedStringArray:
	var out := PackedStringArray()
	for line: String in _lines_of(ctx.get("lines", {})):
		if "{word}" in line:
			for word: String in words:
				out.append(line.replace("{word}", word))
		else:
			out.append(line)
	return out


static func _reward_names(data_root: String, kind: String) -> PackedStringArray:
	var out := PackedStringArray()
	for reward: Dictionary in _json(data_root.path_join("rewards.json")).get(kind, []):
		out.append(str(reward["text"]))
	return out


static func _spoken_variants(line: String, rewards: PackedStringArray, notables: PackedStringArray) -> PackedStringArray:
	var out := PackedStringArray()
	var action: StringName = _button_action_of(line)
	if "{n}" in line:
		for n: int in range(2, MAX_STAMPS + 1):
			out.append(line.replace("{n}", str(n)))
	elif "{reward}" in line:
		for reward: String in rewards:
			out.append(line.replace("{reward}", reward))
	elif "{notable}" in line:
		for notable: String in notables:
			out.append(line.replace("{notable}", notable))
	elif action != &"":
		for profile: StringName in InputHints.GLYPHS:
			out.append(line.replace("{%s}" % action, InputHints.glyph_for(profile, action)))
	else:
		out.append(line)
	return out


static func _words_and_phrases(week_words: PackedStringArray, rule_dirs: PackedStringArray) -> PackedStringArray:
	var out: PackedStringArray = week_words.duplicate()
	for rule: Dictionary in _rules(rule_dirs):
		out.append_array(_phrases_of(rule))
	return out


## Les bonnes réponses d'une règle, telles qu'un habitant les glisse à la place de `{word}`.
static func _phrases_of(rule: Dictionary) -> PackedStringArray:
	var templates: Array = rule.get("templates", [])
	var out := PackedStringArray()
	if templates.has("parcel_count"):
		for item: Dictionary in rule.get("items", []):
			var singular: PackedStringArray = _split_first(str(item["singular"]))
			var plural: PackedStringArray = _split_first(str(item["plural"]))
			for count: int in range(1, MAX_COUNT + 1):
				var number: String = singular[0] if count == 1 and singular.size() > 1 else str(count)
				out.append("%s %s" % [number, singular[singular.size() - 1] if count == 1 else plural[plural.size() - 1]])
	elif templates.has("wet_letter"):
		for item: Dictionary in rule.get("items", []):
			out.append(ConjugationChoice.phrase(item))
	return out


# --- Les morceaux des exercices (mêmes règles que FixLabelPuzzle et SyllableTypewriterPuzzle) ---


static func _fix_label_pieces(word: Dictionary) -> PackedStringArray:
	var syl := PackedStringArray(word.get("syllables", []))
	var out: PackedStringArray = syl.duplicate()
	for d: Variant in word.get("distractors", []):
		var piece: String = FixLabelPuzzle._piece_from_distractor(syl, str(d))
		if piece != "":
			out.append(piece)
	for s: String in syl:
		out.append_array(FixLabelPuzzle._sound_variants(s))
	return out


static func _syllable_typewriter_pieces(word: Dictionary) -> PackedStringArray:
	var silent: String = SyllableTypewriterPuzzle.SILENT_ENDINGS
	var out := PackedStringArray()
	for piece: String in _fix_label_pieces(word):
		out.append(piece)
		if piece.ends_with("o"):
			out.append(piece.left(-1) + "ô")
		if piece.length() > 1 and silent.contains(piece[-1]) and Syllabifier.VOWELS.contains(piece[-2]):
			out.append(piece.left(-1))
	var syl := PackedStringArray(word.get("syllables", []))
	if not syl.is_empty():
		var last: String = syl[syl.size() - 1]
		if last.length() > 1 and silent.contains(last[-1]) and Syllabifier.VOWELS.contains(last[-2]):
			out.append(last.left(-1))
			out.append(last[-1])
	out.append_array(SyllableTypewriterPuzzle.LETTER_DECOYS)
	return out


static func _sort_mail_labels(words: Array) -> PackedStringArray:
	var out := PackedStringArray()
	for w: Dictionary in words:
		var syl: Array = w.get("syllables", [])
		out.append((str(syl[0]) if not syl.is_empty() else "").to_lower())
	out.append_array(SortMailPlan.SOUNDS)
	return _non_empty(out)


static func _letter_texts(words: Array, data_root: String) -> PackedStringArray:
	var out := PackedStringArray()
	for letter: Dictionary in _json_files(data_root.path_join("letters")):
		out.append(str(letter.get("done", "")))
		for kind: String in [LetterBuilder.KIND_WORD, LetterBuilder.KIND_PHRASE]:
			var kind_words: Array = words.filter(func(w: Dictionary) -> bool: return LetterBuilder.kind_of(w) == kind)
			var kind_templates: Dictionary = letter.get(kind, {})
			var templates: Array = [kind_templates.get("first", ""), kind_templates.get("last", "")]
			templates.append_array(kind_templates.get("frames", []))
			for template: Variant in templates:
				for w: Dictionary in kind_words:
					out.append(str(template).replace(LetterBuilder.PLACEHOLDER, str(w["text"])))
	return _non_empty(out)


## Les répliques par défaut : constantes `*_LINE`, consigne et indices de l'exercice.
static func _fixed_lines_of_fix_label() -> PackedStringArray:
	var consts: Dictionary = (load(FIX_LABEL) as Script).get_script_constant_map()
	var out := _line_constants(consts)
	# La consigne est lue « Consigne : mot. » (fix_label._present) : le clip garde son « : ».
	out.append(str(consts["INSTRUCTION"]).trim_suffix(".") + " :")
	out.append_array(_hint_lines(consts))
	return out


static func _fixed_lines_of_syllable_typewriter(words: Array) -> PackedStringArray:
	var consts: Dictionary = (load(SYLLABLE_TYPEWRITER) as Script).get_script_constant_map()
	var out := _line_constants(consts)
	out.append(str(consts["INSTRUCTION"]))
	out.append_array(_hint_lines(consts))
	# « Complète la lettre. Cher facteur, apporte-moi le gâteau. » : la phrase porte le mot affiché.
	for w: Dictionary in words:
		out.append("%s %s." % [consts["LETTER_LEAD"], w.get("display", w["text"])])
	return out


## Boutons du typewriter (constantes `*_LABEL`) et touches des deux cadrans.
static func _fixed_lines_of_typewriter() -> PackedStringArray:
	var out := PackedStringArray()
	var consts: Dictionary = (load(TYPEWRITER) as Script).get_script_constant_map()
	for name: String in consts:
		if name.ends_with("_LABEL") and consts[name] is String:
			out.append(consts[name])
	var logic: Dictionary = (load(TYPEWRITER_LOGIC) as Script).get_script_constant_map()
	for dial: String in ["LETTERS", "ACCENTS"]:
		for key: String in logic[dial]:
			if _is_alpha(key):
				out.append(key)
	return out


static func _line_constants(consts: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	for name: String in consts:
		if name.ends_with("_LINE") and consts[name] is String:
			out.append(consts[name])
	return out


static func _hint_lines(consts: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	for line: Variant in (consts.get("HINT_LINES", {}) as Dictionary).values():
		out.append(str(line))
	return out


# --- Petits outils ---


static func _swapped_plural(noun: String) -> String:
	if noun.ends_with("x"):
		return noun.left(-1) + "s"
	if noun.ends_with("s"):
		return noun.left(-1) + "x"
	return ""


static func _fill(sentence: String, number: String, noun: String) -> String:
	return sentence.replace("{nombre}", number).replace("{nom}", noun)


## Coupe au premier blanc : « un chapeau » donne [« un », « chapeau »] ; un seul mot reste entier.
static func _split_first(text: String) -> PackedStringArray:
	var parts: PackedStringArray = text.strip_edges().split(" ", false, 1)
	return parts if not parts.is_empty() else PackedStringArray([""])


static func _is_alpha(text: String) -> bool:
	var re := RegEx.new()
	re.compile("^\\p{L}+$")
	return re.search(text) != null


static func _non_empty(items: PackedStringArray) -> PackedStringArray:
	var out := PackedStringArray()
	for t: String in items:
		if t != "":
			out.append(t)
	return out


## Toutes les répliques d'un dictionnaire `lines` (chaînes, listes, sous-dictionnaires).
static func _lines_of(lines: Variant) -> PackedStringArray:
	var out := PackedStringArray()
	if lines is String:
		out.append(lines)
	elif lines is Array:
		for v: Variant in lines:
			out.append_array(_lines_of(v))
	elif lines is Dictionary:
		for v: Variant in (lines as Dictionary).values():
			out.append_array(_lines_of(v))
	return out


static func _rules(dirs: PackedStringArray) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for dir: String in dirs:
		out.append_array(_json_files(dir))
	return out


## Les fichiers JSON d'un dossier, triés par nom.
static func _json_files(dir: String) -> Array[Dictionary]:
	var names: Array = Array(DirAccess.get_files_at(dir)).filter(func(f: String) -> bool: return f.ends_with(".json"))
	names.sort()
	var out: Array[Dictionary] = []
	for file: String in names:
		var data: Dictionary = _json(dir.path_join(file))
		if not data.is_empty():
			out.append(data)
	return out


static func _json(path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return PostmanName.fill_data(parsed) if parsed is Dictionary else {}
