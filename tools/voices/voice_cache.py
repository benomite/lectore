"""Cache de voix ElevenLabs : clé de cache, plan, génération (docs/07).

La clé de cache DOIT rester identique à celle de scripts/core/speech.gd :
sha1("\n".join([texte normalisé, voice_id, modèle, langue, "stability=0.50;similarity=0.75"])).
"""
import hashlib
import json
import os
import re
import sys
import urllib.error
import urllib.request
from datetime import datetime, timezone
from pathlib import Path


def normalize(text):
    return " ".join(text.lower().split())


def settings_string(cfg):
    return "stability=%.2f;similarity=%.2f" % (cfg["stability"], cfg["similarity"])


def cache_key(text, cfg):
    payload = "\n".join([normalize(text), cfg["voice_id"], cfg["model"], cfg["language"], settings_string(cfg)])
    return hashlib.sha1(payload.encode("utf-8")).hexdigest()


def spoken_form(text, cfg):
    return cfg.get("spoken_as", {}).get(normalize(text), text).replace("___", "\u2026")


def split_clips(text):
    """Découpe un texte lu en clips : une phrase (ou un « … : ») par clip, point final retiré.

    DOIT rester identique à Speech.split_clips (scripts/core/speech.gd) ; les deux sont
    testés sur tests/fixtures/voice_clips.json."""
    out = []
    for part in re.split(r"(?<=[.!?\u2026:])\s+", " ".join(text.split())):
        part = part.strip()
        if part.endswith("."):
            part = part[:-1].rstrip()
        if part:
            out.append(part)
    return out


def week_texts(week):
    """Textes à dire pour une liste hebdo : mot seul et avec déterminant."""
    seen, out = set(), []
    for w in week["words"]:
        for t in (w["text"], w.get("display")):
            if t and normalize(t) not in seen:
                seen.add(normalize(t))
                out.append(t)
    return out


def presentation_text(word):
    """Port de WordPresentation.spoken : le mot, sa phrase, son astuce, chacun fini par un point ; "" sans phrase ni astuce."""
    meaning = word.get("meaning", "").strip()
    tip = word.get("tip", "").strip()
    if not meaning and not tip:
        return ""
    parts = []
    for text in (word.get("display", word.get("text", "")), meaning, tip):
        text = text.strip()
        if text:
            parts.append(text if text[-1] in ".!?\u2026:" else text + ".")
    return " ".join(parts)


def presentation_texts(week):
    """Ce que les fiches de la semaine font dire à la présentation d'un mot (WordPresentation.spoken_texts)."""
    return [t for t in (presentation_text(w) for w in week["words"]) if t]


MAX_STAMPS = 20  # « {n} tampons » : une voix par nombre de tampons possible
MAX_COUNT = 5  # PluralChoice.MAX_COUNT


POSTMAN_PLACEHOLDER = "{prenom}"
POSTMAN_FALLBACK = "le facteur"


def fill_postman(text, first_name=""):
    """Port de PostmanName.fill : le prénom de l'enfant, ou « le facteur » (majuscule en début de phrase)."""
    out = ""
    rest = text
    while POSTMAN_PLACEHOLDER in rest:
        before, rest = rest.split(POSTMAN_PLACEHOLDER, 1)
        out += before
        trimmed = out.rstrip(" ")
        starts_sentence = trimmed == "" or trimmed[-1] in ".!?…"
        if first_name.strip():
            out += first_name.strip()
        else:
            out += POSTMAN_FALLBACK[0].upper() + POSTMAN_FALLBACK[1:] if starts_sentence else POSTMAN_FALLBACK
    return out + rest


def fill_postman_data(data):
    if isinstance(data, str):
        return fill_postman(data)
    if isinstance(data, list):
        return [fill_postman_data(v) for v in data]
    if isinstance(data, dict):
        return {k: fill_postman_data(v) for k, v in data.items()}
    return data


def load_data(path):
    return fill_postman_data(json.loads(Path(path).read_text()))


def _lines_of(lines):
    """Toutes les répliques d'un dictionnaire `lines` (chaînes, listes, sous-dictionnaires)."""
    if isinstance(lines, str):
        yield lines
    elif isinstance(lines, list):
        for v in lines:
            yield from _lines_of(v)
    elif isinstance(lines, dict):
        for v in lines.values():
            yield from _lines_of(v)


# Port de FixLabelPuzzle (scenes/exercises/fix_label/fix_label_puzzle.gd) : mêmes groupes de sons.
SOUND_GROUPS = [["eau", "au", "o"], ["ain", "ein", "in"], ["an", "en"], ["é", "er", "ez"], ["ai", "è", "ê"],
                ["ç", "ss"], ["ph", "f"], ["qu", "k"], ["om", "on"], ["am", "em"]]
VOWELS = "aàâäeéèêëiîïoôöuùûüyÿœæ"


def _same_sound_at(low, at, member):
    after = at + len(member)
    nxt = low[after] if after < len(low) else ""
    nxt2 = low[after + 1] if after + 1 < len(low) else ""
    if member[-1] not in VOWELS:
        return True
    if nxt and nxt in "nm" and (not nxt2 or nxt2 not in VOWELS):
        return False
    if member == "o" and nxt and nxt in "iu":
        return False
    return True


def _sound_variants(syllable):
    out, low = [], syllable.lower()
    for group in SOUND_GROUPS:
        for member in group:
            at = low.find(member)
            if at < 0:
                continue
            if not _same_sound_at(low, at, member):
                break
            for other in group:
                variant = syllable[:at] + other + syllable[at + len(member):]
                if other != member and variant != syllable and variant not in out:
                    out.append(variant)
            break
    return out


def _ambiguous_span(syllable):
    low = syllable.lower()
    for group in SOUND_GROUPS:
        for member in group:
            at = low.find(member)
            if at < 0:
                continue
            if not _same_sound_at(low, at, member):
                break
            return at, at + len(member)
    return -1, -1


def tricky_hint(word):
    """Port de SpellingPuzzle.tricky_hint : le passage difficile du mot, dit après une erreur d'orthographe."""
    text = word["text"].strip()
    span = None
    given = word.get("tricky", [])
    if len(given) == 2 and 0 <= given[0] < given[1] <= len(text):
        span = (given[0], given[1])
    syl = word.get("syllables") or [text]
    start = 0
    for s in syl:
        if span:
            break
        a, b = _ambiguous_span(s)
        if a >= 0:
            span = (start + a, start + b)
        start += len(s)
    if not span:
        last = syl[-1]
        span = (max(len(text) - len(last), 0), len(text))
    return "Attention à « %s » dans %s." % (text[span[0]:span[1]], text)


def lesson_line(item):
    """Port de ConjugationChoice.lesson_line : la règle de la personne dans les mots d'un enfant."""
    pronoun = item["pronoun"]
    spoken_pronoun = "je" if pronoun == "j'" else pronoun
    joiner = "" if pronoun.endswith("'") else " "
    return "Avec %s, %s fait %s : %s%s%s." % (spoken_pronoun, item["infinitive"], item["form"], pronoun, joiner, item["form"])


def _piece_from_distractor(syl, distractor):
    word = distractor.replace(" ", "")
    for k in range(len(syl)):
        head, tail = "".join(syl[:k]), "".join(syl[k + 1:])
        if len(word) <= len(head) + len(tail):
            continue
        if word.startswith(head) and word.endswith(tail):
            middle = word[len(head):len(word) - len(tail)]
            if middle != syl[k]:
                return middle
    return ""


def fix_label_pieces(word):
    """Tous les morceaux que fix_label peut poser pour un mot : bons morceaux et intrus possibles."""
    syl = word.get("syllables") or []
    out = list(syl)
    for d in word.get("distractors", []):
        piece = _piece_from_distractor(syl, d)
        if piece:
            out.append(piece)
    for s in syl:
        out += _sound_variants(s)
    return out


SILENT_ENDINGS = "stxdzp"
LETTER_DECOYS = ["s", "t", "x", "d", "z", "p"]


def syllable_typewriter_pieces(word):
    """Toutes les puces que syllable_typewriter peut proposer pour un mot (port de SyllableTypewriterPuzzle) :
    les pièces de fix_label, leurs formes en « ô » et sans lettre muette, et les lettres seules."""
    out = []
    for piece in fix_label_pieces(word):
        out.append(piece)
        if piece.endswith("o"):
            out.append(piece[:-1] + "ô")
        if len(piece) > 1 and piece[-1] in SILENT_ENDINGS and piece[-2] in VOWELS:
            out.append(piece[:-1])
    syl = word.get("syllables") or []
    if syl and len(syl[-1]) > 1 and syl[-1][-1] in SILENT_ENDINGS and syl[-1][-2] in VOWELS:
        out += [syl[-1][:-1], syl[-1][-1]]
    return out + LETTER_DECOYS


def _fixed_lines_of_syllable_typewriter(root, week):
    """Répliques par défaut de syllable_typewriter : consigne, phrase de la lettre avec chaque mot, indice."""
    path = Path(root) / "scenes/exercises/syllable_typewriter/syllable_typewriter.gd"
    if not path.is_file():
        return []
    src = path.read_text()
    out = re.findall(r'^const (?!LETTER_LEAD)\w+_LINE: String = "([^"]*)"', src, re.M)
    out += re.findall(r'^const INSTRUCTION: String = "([^"]*)"', src, re.M)
    block = re.search(r"const HINT_LINES: Dictionary = \{(.*?)\n\}", src, re.S)
    if block:
        out += re.findall(r':\s*"([^"]*)"', block.group(1))
    lead = re.search(r'^const LETTER_LEAD: String = "([^"]*)"', src, re.M)
    if lead:
        # « Complète la lettre. Cher facteur, apporte-moi le gâteau. » : la phrase porte le mot affiché.
        out += ["%s %s." % (lead.group(1), w.get("display") or w["text"]) for w in week["words"]]
    return out


def _swapped_plural(noun):
    if noun.endswith("x"):
        return noun[:-1] + "s"
    if noun.endswith("s"):
        return noun[:-1] + "x"
    return ""


def _fixed_lines_of_fix_label(root):
    """Répliques par défaut de fix_label (constantes de son script)."""
    path = Path(root) / "scenes/exercises/fix_label/fix_label.gd"
    if not path.is_file():
        return []
    src = path.read_text()
    out = re.findall(r'^const \w+_LINE: String = "([^"]*)"', src, re.M)
    # La consigne est lue « Consigne : mot. » (fix_label._present) : le clip garde son « : ».
    out += [m.rstrip(".") + " :" for m in re.findall(r'^const INSTRUCTION: String = "([^"]*)"', src, re.M)]
    block = re.search(r"const HINT_LINES: Dictionary = \{(.*?)\n\}", src, re.S)
    if block:
        out += re.findall(r':\s*"([^"]*)"', block.group(1))
    return out


def _fixed_lines_of_typewriter(root):
    """Textes fixes du typewriter : boutons (constantes `*_LABEL`) et touches des deux cadrans."""
    base = Path(root) / "scenes/exercises/typewriter"
    out = []
    script = base / "typewriter.gd"
    if script.is_file():
        out += re.findall(r'^const \w+_LABEL: String = "([^"]*)"', script.read_text(), re.M)
    logic = base / "typewriter_logic.gd"
    if logic.is_file():
        for block in re.findall(r"^const (?:LETTERS|ACCENTS): PackedStringArray = \[(.*?)\]", logic.read_text(), re.M | re.S):
            out += [k for k in re.findall(r'"([^"]+)"', block) if k.isalpha()]
    return out


def letter_words_by_kind(week):
    """Les mots de la semaine rangés comme LetterBuilder.kind_of : `phrase` s'il a une espace, `word` sinon."""
    return {
        "word": [w for w in week["words"] if " " not in w["text"]],
        "phrase": [w for w in week["words"] if " " in w["text"]],
    }


def letter_texts(root, week):
    """Les phrases de la lettre de la grande livraison (data/letters/*.json), avec chaque mot de la
    semaine à la place du blanc : la consigne « lettre écrite » en plus.
    Le jeu lit la lettre phrase après phrase (Typewriter._read_finished_letter)."""
    out = []
    for path in sorted((Path(root) / "data/letters").glob("*.json")):
        letter = json.loads(path.read_text())
        out.append(letter.get("done", ""))
        for kind, kind_words in letter_words_by_kind(week).items():
            templates = [letter[kind].get(k, "") for k in ("first", "last")] + list(letter[kind].get("frames", []))
            out += [t.replace("{word}", w["text"]) for t in templates if t for w in kind_words]
    return [t for t in out if t]


def story_texts(root, week):
    """Les lettres d'histoire du retour (data/story.json) : chaque chapitre de chaque récit, avec chaque
    mot de la semaine en mot de départ et le suivant derrière lui, puis les mots difficiles seuls."""
    path = Path(root) / "data/story.json"
    if not path.is_file():
        return []
    data = json.loads(path.read_text())
    words = [w.get("display") or w["text"] for w in week["words"]]
    out = []
    if words:
        for story in data.get("stories", []):
            for chapter in story["chapters"]:
                for first in range(len(words)):
                    out.append(chapter.replace("{word}", words[first]).replace("{next}", words[(first + 1) % len(words)]))
        out += list(data.get("hard_words", {}))
    return out


def sort_mail_labels(root, week):
    """Les étiquettes des cases du tri (sort_mail) : la première syllabe de chaque mot de la semaine,
    et les sons proposés (constante SOUNDS de SortMailPlan). Les colis portent les mots, déjà lus."""
    out = [(w.get("syllables") or [""])[0].lower() for w in week["words"]]
    path = Path(root) / "scripts/learning/sort_mail_plan.gd"
    if path.is_file():
        block = re.search(r"const SOUNDS: PackedStringArray = \[(.*?)\]", path.read_text(), re.S)
        if block:
            out += re.findall(r'"([^"]+)"', block.group(1))
    return [t for t in out if t]


BUTTON_ACTIONS = ("interact", "bell", "read_aloud", "move")


def _button_action_of(line):
    """L'action dont le nom du bouton est à remplir dans `line` (`{interact}`…), ou None."""
    return next((a for a in BUTTON_ACTIONS if "{%s}" % a in line), None)


def action_buttons(root, action):
    """Le nom du bouton de `action` de chaque manette et du clavier (GLYPHS de InputHints), dans l'ordre de la table."""
    source = (Path(root) / "scripts/core/input_hints.gd").read_text()
    return re.findall(r'&"%s": "([^"]+)"' % action, source)


def living_sentence_texts(rule):
    living = rule["living"]
    texts = []
    for scene in living["scenes"]:
        for verb in ("avoir", "être"):
            texts += [scene[verb]["clue"], living["hints"][verb], "%s %s." % (scene[verb]["words"], scene["thing"])]
    return texts


def riddle_texts(rule):
    told = rule["riddles"]
    names = {creature["painting"]: creature["name"] for creature in told["creatures"]}
    texts = [told["opening"]]
    for creature in told["creatures"]:
        verb_lines = [(line, rule["gaps"]["hints"][line["answer"]]) for line in (creature["avoir"], creature["être"])]
        others = [name for painting, name in names.items() if painting in creature["guess"]["decoys"]]
        guess = {"text": creature["guess"]["text"], "answer": creature["name"], "decoys": others}
        for line, hint in verb_lines + [(guess, told["hint"])]:
            texts += [hint, line["text"].replace("___", "\u2026")]
            texts += [line["text"].replace("___", word) for word in [line["answer"]] + line["decoys"]]
    return texts


TEACHER = "mila_bibliothecaire"


def lesson_texts(rule):
    """Les textes de la leçon d'une règle : miroir de `RuleLesson.texts` (leçon complète, puis rappel)."""
    lesson = rule.get("lesson")
    if not lesson:
        return []
    pages, reminder = lesson["pages"], lesson["reminder"]
    out = []
    for page in pages:
        shown = []
        for raw in page["lines"]:
            example = raw.get("example", "")
            shown.append((raw["text"], example, raw["text"] if example == "" else "%s. %s" % (raw["text"], example)))
            out.append(page["title"])
            for text, shown_example, _ in shown:
                out += [text, shown_example]
            out.append(shown[-1][2])
    out.append(rule.get("title", ""))
    for text in reminder:
        out += [text, ""]
    out.append(" ".join(reminder))
    return [text for text in out if text != ""]


def reader_texts(root, week):
    """Ce que lit l'oiseau bleu pendant une tournée sur `week` (docs/07), un clip par phrase, sans doublon.

    Sources : mots de la semaine, répliques de data/round.json (nombres de tampons et
    récompenses), répliques des contextes (avec chaque mot), phrases des règles
    (parcel_count) et répliques par défaut de fix_label."""
    root = Path(root)
    spoken = list(week_texts(week))
    words = list(spoken)
    spoken += presentation_texts(week)

    round_data = load_data(root / "data/round.json")
    rewards, notables = _reward_names(root)
    villager_lines = {line_id for ids in round_data["said_by"].values() for line_id in ids}
    for line_id, lines in round_data["lines"].items():
        if line_id not in villager_lines:
            for line in _lines_of(lines):
                spoken += _spoken_variants(root, line, rewards, notables)

    # L'étiquette de la récompense, seule : le bouton de lecture la dit sans la phrase autour.
    spoken += rewards
    spoken += notables

    for w in week["words"]:
        spoken.append(tricky_hint(w))
        spoken += fix_label_pieces(w)
    spoken += [p for w in week["words"] for p in syllable_typewriter_pieces(w)]
    # letter_stamps : un tampon se lit comme sa lettre (lettres des mots et tampons intrus a-z).
    spoken += sorted({ch for w in week["words"] for ch in w["text"].lower() if ch.isalpha()} | set("abcdefghijklmnopqrstuvwxyz"))
    spoken += sort_mail_labels(root, week)

    for rule_path in sorted((root / "data/rules").glob("*.json")):
        rule = load_data(rule_path)
        if "parcel_count" not in rule.get("templates", []):
            continue
        spoken.append(rule.get("explanation", ""))
        sentence = (rule.get("sentences") or [{"text": "{nombre} {nom}"}])[0]["text"]
        for item in rule.get("items", []):
            singular, plural = item["singular"].split(None, 1), item["plural"].split(None, 1)
            noun_s, noun_p = singular[-1], plural[-1]
            for count in range(1, MAX_COUNT + 1):
                number = singular[0] if count == 1 and len(singular) > 1 else str(count)
                answer = noun_s if count == 1 else noun_p
                spoken.append(sentence.format(nombre=number, nom=answer))
                spoken.append(sentence.format(nombre=number, nom="___"))  # phrase à trou
                # Étiquettes de choix (PluralChoice.build) : la bonne forme et ses intrus.
                near = noun_p if count == 1 else _swapped_plural(noun_p)
                far = _swapped_plural(noun_p) if count == 1 else noun_s
                spoken += [answer, near, far]
        spoken += _phrases_of(rule)

    # wet_letter (ConjugationChoice) : la consigne « Le verbe finir, avec nous. », et chaque forme
    # (bonne ou intruse) avec son pronom ; la bonne sert aussi à l'indice « Écoute bien : … ».
    for rule_path in sorted((root / "data/rules").glob("*.json")):
        rule = load_data(rule_path)
        if "wet_letter" not in rule.get("templates", []):
            continue
        spoken.append(rule.get("explanation", ""))
        for item in rule.get("items", []):
            pronoun = item["pronoun"]
            spoken.append("Le verbe %s, avec %s." % (item["infinitive"], pronoun))
            answer = "%s %s" % (pronoun, item["form"])
            spoken.append(answer)
            spoken.append(lesson_line(item))
            spoken += ["%s %s" % (pronoun, d) for d in item["distractors"]]

    # missing_word (MissingWord) : la phrase à trou lue en suspens, la phrase avec chaque mot proposé
    # (étiquettes de choix, bonne réponse) et l'indice de chaque bonne réponse.
    for rule_path in sorted((root / "data/rules").glob("*.json")):
        rule = load_data(rule_path)
        if "missing_word" not in rule.get("templates", []):
            continue
        gaps = rule.get("gaps", {})
        spoken += list(gaps.get("hints", {}).values())
        for sentence in gaps.get("sentences", []):
            text = sentence["text"]
            spoken.append(text.replace("___", "\u2026"))
            spoken += [text.replace("___", word) for word in [sentence["answer"]] + sentence["decoys"]]

    for rule_path in sorted((root / "data/rules").glob("*.json")):
        rule = load_data(rule_path)
        if "living_sentence" in rule.get("templates", []):
            spoken += living_sentence_texts(rule)
        if "riddle" in rule.get("templates", []):
            spoken += riddle_texts(rule)

    # La leçon de chaque règle (RuleLesson) : titres, lignes, exemples, et ce que dit chaque étape.
    for rule_path in sorted((root / "data/rules").glob("*.json")):
        spoken += lesson_texts(load_data(rule_path))

    phrases = _rule_phrases(root)
    villagers = _characters(root)
    for ctx in _contexts(root):
        if ctx.get("character") not in villagers:
            spoken += _context_texts(ctx, words + phrases)

    spoken += letter_texts(root, week)
    spoken += story_texts(root, week)
    spoken += _fixed_lines_of_fix_label(root)
    spoken += _fixed_lines_of_typewriter(root)
    spoken += _fixed_lines_of_syllable_typewriter(root, week)

    # Le nom de chaque habitant et le mot de sa demande, sur leurs étiquettes.
    for character in villagers.values():
        spoken.append(character["name"])
        if "speech" in character:
            spoken.append(character["speech"]["word"]["text"])

    # L'album des cartes postales : la devinette et la phrase de chaque carte, sur leurs étiquettes.
    for card in json.loads((root / "data/postcards.json").read_text()).get("postcards", []):
        spoken += [card.get("riddle", ""), card.get("text", "")]

    # L'annonce de chaque étape de croissance du village (data/village_growth.json).
    growth_path = root / "data/village_growth.json"
    if growth_path.is_file():
        for s in json.loads(growth_path.read_text()).get("steps", []):
            # L'annonce, puis la consigne du temps libre qui y mène.
            spoken += [s.get("text", ""), s.get("go", "")]

    return unique_clips(spoken)


def villager_texts(root, week):
    """Ce que dit chaque habitant avec sa propre voix : { id: [clips] }."""
    root = Path(root)
    words = week_texts(week)
    phrases = _rule_phrases(root)
    round_data = load_data(root / "data/round.json")
    rewards, notables = _reward_names(root)
    spoken = {}
    for who, character in _characters(root).items():
        speech = character.get("speech", {})
        spoken[who] = [speech.get("greeting", ""), speech.get("request", ""), *speech.get("chat", []), character.get("farewell", "")]
        spoken[who] += [character["party"].replace("{word}", w) for w in words] if character.get("party") else []
    for rule_path in sorted((root / "data/rules").glob("*.json")):
        spoken.setdefault(TEACHER, []).extend(lesson_texts(load_data(rule_path)))
    for ctx in _contexts(root):
        if ctx.get("character") in spoken:
            spoken[ctx["character"]] += _context_texts(ctx, words + phrases)
    for who, line_ids in round_data["said_by"].items():
        for line_id in line_ids:
            for line in _lines_of(round_data["lines"][line_id]):
                spoken.setdefault(who, []).extend(_spoken_variants(root, line, rewards, notables))
    return {who: unique_clips(texts) for who, texts in spoken.items()}


def round_texts(root, week):
    """Tous les clips d'une tournée, quelle que soit la voix."""
    spoken = reader_texts(root, week)
    for texts in villager_texts(root, week).values():
        spoken += texts
    return unique_clips(spoken)


def _phrases_of(rule):
    """Les bonnes réponses d'une règle, telles qu'un habitant les glisse à la place de `{word}`."""
    templates = rule.get("templates", [])
    if "parcel_count" in templates:
        phrases = []
        for item in rule.get("items", []):
            singular, plural = item["singular"].split(None, 1), item["plural"].split(None, 1)
            for count in range(1, MAX_COUNT + 1):
                number = singular[0] if count == 1 and len(singular) > 1 else str(count)
                phrases.append("%s %s" % (number, singular[-1] if count == 1 else plural[-1]))
        return phrases
    if "wet_letter" in templates:
        return ["%s %s" % (item["pronoun"], item["form"]) for item in rule.get("items", [])]
    return []


def _rule_phrases(root):
    return [p for path in sorted((root / "data/rules").glob("*.json")) for p in _phrases_of(load_data(path))]


def mill_lines(root):
    return list(load_data(Path(root) / "data/mill/texts.json")["louise"].values())


def voice_of(cfg, who):
    return dict(cfg, voice_id=cfg.get("villager_voices", {}).get(who, cfg["voice_id"]))


def _characters(root):
    return {c["id"]: c for c in (load_data(p) for p in sorted((root / "data/characters").glob("*.json")))}


def _contexts(root):
    return [load_data(p) for p in sorted((root / "data/contexts").glob("*.json"))]


def _context_texts(ctx, words):
    texts = []
    for line in _lines_of(ctx.get("lines", {})):
        texts += [line.replace("{word}", w) for w in words] if "{word}" in line else [line]
    return texts


def _reward_names(root):
    data = json.loads((root / "data/rewards.json").read_text())
    return [r["text"] for r in data["rewards"]], [r["text"] for r in data.get("notable", [])]


def _spoken_variants(root, line, rewards, notables):
    if "{n}" in line:
        return [line.replace("{n}", str(n)) for n in range(2, MAX_STAMPS + 1)]
    if "{reward}" in line:
        return [line.replace("{reward}", r) for r in rewards]
    if "{notable}" in line:
        return [line.replace("{notable}", r) for r in notables]
    action = _button_action_of(line)
    if action:
        return [line.replace("{%s}" % action, b) for b in action_buttons(root, action)]
    return [line]


def unique_clips(texts):
    seen, out = set(), []
    for text in texts:
        for clip in split_clips(text):
            if normalize(clip) not in seen:
                seen.add(normalize(clip))
                out.append(clip)
    return out


def default_cache_dir():
    env = os.environ.get("LECTORE_VOICE_DIR")
    if env:
        return Path(env)
    home = Path.home()
    if sys.platform == "darwin":
        base = home / "Library/Application Support/Godot/app_userdata/Lectore"
    elif sys.platform == "win32":
        base = Path(os.environ.get("APPDATA", str(home))) / "Godot/app_userdata/Lectore"
    else:
        base = home / ".local/share/godot/app_userdata/Lectore"
    return base / "voice"


def read_key():
    key = os.environ.get("ELEVENLABS_API_KEY", "").strip()
    if key:
        return key
    path = Path.home() / ".config/lectore/elevenlabs.key"
    if path.is_file():
        return path.read_text().strip()
    return ""


def fetch_elevenlabs(text, cfg, key):
    body = json.dumps({
        "text": spoken_form(text, cfg),
        "model_id": cfg["model"],
        "language_code": cfg["language"],
        "voice_settings": {"stability": cfg["stability"], "similarity_boost": cfg["similarity"]},
    }).encode("utf-8")
    req = urllib.request.Request(
        "https://api.elevenlabs.io/v1/text-to-speech/%s?output_format=mp3_44100_128" % cfg["voice_id"],
        data=body,
        headers={"xi-api-key": key, "Content-Type": "application/json", "Accept": "audio/mpeg"},
    )
    try:
        with urllib.request.urlopen(req, timeout=60) as resp:
            return resp.read()
    except urllib.error.HTTPError as e:
        # Jamais d'en-têtes ni de requête dans le message : la clé y est.
        raise RuntimeError("ElevenLabs a répondu HTTP %d" % e.code) from None


def generate(texts, cfg, cache_dir, dry_run=False, fetch=None, key=""):
    """Génère uniquement ce qui manque. Renvoie (a_generer, deja_en_cache)."""
    cache_dir = Path(cache_dir)
    missing, cached = [], []
    for t in texts:
        (cached if (cache_dir / (cache_key(t, cfg) + ".mp3")).is_file() else missing).append(t)
    if dry_run or not missing:
        return missing, cached
    if not key:
        raise RuntimeError("Pas de clé ElevenLabs (ELEVENLABS_API_KEY ou ~/.config/lectore/elevenlabs.key)")
    if not cfg["voice_id"]:
        raise RuntimeError("voice_id vide dans data/voice.json")
    fetch = fetch or fetch_elevenlabs
    cache_dir.mkdir(parents=True, exist_ok=True)
    index_path = cache_dir / "index.json"
    index = json.loads(index_path.read_text()) if index_path.is_file() else {}
    for t in missing:
        h = cache_key(t, cfg)
        (cache_dir / (h + ".mp3")).write_bytes(fetch(t, cfg, key))
        index[h] = {"text": normalize(t), "voice": cfg["voice_id"],
                    "date": datetime.now(timezone.utc).isoformat()}
        index_path.write_text(json.dumps(index, ensure_ascii=False, indent=2))
    return missing, cached


def main(argv=None):
    import argparse
    p = argparse.ArgumentParser(description="Génère toutes les voix d'une tournée sur la liste hebdo (cache, jamais deux fois).")
    p.add_argument("week", help="fichier JSON de la liste hebdo")
    p.add_argument("--config", default="data/voice.json")
    p.add_argument("--cache-dir", default=None)
    p.add_argument("--dry-run", action="store_true", help="liste ce qui serait généré et son coût")
    a = p.parse_args(argv)
    cfg = json.loads(Path(a.config).read_text())
    root = Path(__file__).resolve().parent.parent.parent
    week = json.loads(Path(a.week).read_text())
    spoken = [(cfg, reader_texts(root, week))]
    spoken += [(voice_of(cfg, who), texts) for who, texts in villager_texts(root, week).items()]
    spoken += [(voice_of(cfg, "louise"), mill_lines(root))]
    cache_dir = a.cache_dir or default_cache_dir()
    try:
        missing, cached = [], []
        for voice, texts in spoken:
            written, ready = generate(texts, voice, cache_dir, a.dry_run, key=read_key())
            missing += written
            cached += ready
    except RuntimeError as e:
        print("Erreur : %s" % e, file=sys.stderr)
        return 1
    print(summary(missing, cached, a.dry_run))
    for t in missing:
        print("  - %s" % t)
    return 0


def summary(missing, cached, dry_run=False):
    verb = "à générer" if dry_run else "générés"
    return "%d clips %s (%d caractères), %d venus du cache" % (
        len(missing), verb, sum(len(t) for t in missing), len(cached))


if __name__ == "__main__":
    sys.exit(main())
