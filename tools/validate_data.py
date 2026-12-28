#!/usr/bin/env python3
"""Valide les JSON de données du jeu contre data/schemas/ (stdlib seule).

Usage :
  tools/validate_data.py                       # valide tout data/
  tools/validate_data.py --kind week f.json    # valide un fichier précis

Code de sortie : 0 = tout est valide, 1 = au moins une erreur.
Sous-ensemble de JSON Schema géré : type, const, enum, pattern, minLength,
minimum, minItems, maxItems, required, properties, additionalProperties, items.
"""
import argparse
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SCHEMAS = ROOT / "data" / "schemas"
KINDS = {
    "week": "week.schema.json",
    "rule": "rule.schema.json",
    "context": "context.schema.json",
    "character": "character.schema.json",
    "rewards": "rewards.schema.json",
    "postcards": "postcards.schema.json",
    "village_growth": "village_growth.schema.json",
}
# Dossier de data/ -> type de schéma.
FOLDERS = {"weeks": "week", "wordlists": "week", "rules": "rule", "contexts": "context", "characters": "character"}
# Une réplique d'habitant tient en une bulle (docs/05).
MAX_LINE_WORDS = 10
HOUSE_PLACE = "maison"

TYPES = {
    "object": lambda v: isinstance(v, dict),
    "array": lambda v: isinstance(v, list),
    "string": lambda v: isinstance(v, str),
    "integer": lambda v: isinstance(v, int) and not isinstance(v, bool),
    "number": lambda v: isinstance(v, (int, float)) and not isinstance(v, bool),
    "boolean": lambda v: isinstance(v, bool),
}


def check_schema(value, schema, path="$"):
    """Retourne la liste des erreurs de `value` face à `schema`."""
    errors = []
    if "type" in schema and not TYPES[schema["type"]](value):
        return [f"{path}: attendu {schema['type']}"]
    if "const" in schema and value != schema["const"]:
        errors.append(f"{path}: doit valoir {schema['const']!r}")
    if "enum" in schema and value not in schema["enum"]:
        errors.append(f"{path}: valeur hors de {schema['enum']}")
    if isinstance(value, str):
        if "minLength" in schema and len(value) < schema["minLength"]:
            errors.append(f"{path}: texte trop court")
        if "pattern" in schema and not re.search(schema["pattern"], value):
            errors.append(f"{path}: {value!r} ne respecte pas {schema['pattern']}")
    if isinstance(value, (int, float)) and not isinstance(value, bool):
        if "minimum" in schema and value < schema["minimum"]:
            errors.append(f"{path}: doit être >= {schema['minimum']}")
    if isinstance(value, list):
        if "minItems" in schema and len(value) < schema["minItems"]:
            errors.append(f"{path}: au moins {schema['minItems']} élément(s)")
        if "maxItems" in schema and len(value) > schema["maxItems"]:
            errors.append(f"{path}: au plus {schema['maxItems']} élément(s)")
        if "items" in schema:
            for i, item in enumerate(value):
                errors += check_schema(item, schema["items"], f"{path}[{i}]")
    if isinstance(value, dict):
        props = schema.get("properties", {})
        for key in schema.get("required", []):
            if key not in value:
                errors.append(f"{path}: champ obligatoire manquant « {key} »")
        for key, sub in value.items():
            if key in props:
                errors += check_schema(sub, props[key], f"{path}.{key}")
            elif schema.get("additionalProperties") is False:
                errors.append(f"{path}: champ inconnu « {key} »")
    return errors


def check_week_semantics(data):
    """Règles de docs/05-donnees.md que le schéma ne peut pas dire."""
    errors = []
    seen = set()
    for i, word in enumerate(data.get("words", [])):
        if not isinstance(word, dict):
            continue
        path = f"$.words[{i}]"
        wid, text, syl = word.get("id"), word.get("text"), word.get("syllables")
        if isinstance(wid, str):
            if wid in seen:
                errors.append(f"{path}: id « {wid} » en double")
            seen.add(wid)
        if isinstance(text, str) and isinstance(syl, list) and all(isinstance(s, str) for s in syl):
            if "".join(syl).lower() != text.replace(" ", "").lower():
                errors.append(f"{path}: les syllabes {syl} ne redonnent pas « {text} »")
        tricky = word.get("tricky")
        if isinstance(text, str) and isinstance(tricky, list) and len(tricky) == 2 \
                and all(isinstance(t, int) for t in tricky):
            if not (0 <= tricky[0] < tricky[1] <= len(text)):
                errors.append(f"{path}: tricky {tricky} hors de « {text} »")
    return errors


def check_context_semantics(data, characters_dir):
    """Contexte de livraison (place « maison ») : un habitant qui existe, un salut, des bulles ≤ 10 mots."""
    errors = []
    lines = data["lines"]
    for key, value in lines.items():
        for text in value if isinstance(value, list) else [value]:
            # La ponctuation seule (le « ! » de « mot ! ») n'est pas un mot.
            if sum(any(ch.isalnum() for ch in token) for token in text.split()) > MAX_LINE_WORDS:
                errors.append(f"$.lines.{key}: « {text} » dépasse {MAX_LINE_WORDS} mots")
    if data["place"] == HOUSE_PLACE:
        if "greeting" not in lines:
            errors.append("$.lines: un contexte de maison a besoin d'un salut (« greeting »)")
        if not (characters_dir / f"{data['character']}.json").is_file():
            errors.append(f"$.character: l'habitant « {data['character']} » n'existe pas dans data/characters/")
    return errors


def check_character_semantics(data):
    """Habitant du village (`speech`) : le mot de sa demande a ses syllabes (invariant 5) et y figure."""
    errors = []
    party = data.get("party")
    if party and sum(any(ch.isalnum() for ch in token) for token in party.split()) > MAX_LINE_WORDS:
        errors.append(f"$.party: « {party} » dépasse {MAX_LINE_WORDS} mots")
    speech = data.get("speech")
    if speech:
        word = speech["word"]
        if "".join(word["syllables"]).lower() != word["text"].replace(" ", "").lower():
            errors.append(f"$.speech.word.syllables: {word['syllables']} ne redonne pas « {word['text']} »")
        if word["text"] not in speech["request"]:
            errors.append(f"$.speech.request: la demande ne dit pas le mot « {word['text']} »")
        if "spot" not in data:
            errors.append("$.spot: un habitant qui parle a besoin d'une place dans le village (« spot »)")
    return errors


def validate_file(path, kind, characters_dir=ROOT / "data" / "characters"):
    try:
        data = json.loads(Path(path).read_text(encoding="utf-8"))
    except (OSError, ValueError) as exc:
        return [f"JSON illisible : {exc}"]
    schema = json.loads((SCHEMAS / KINDS[kind]).read_text(encoding="utf-8"))
    errors = check_schema(data, schema)
    if kind == "week" and not errors:
        errors += check_week_semantics(data)
    if kind == "rule" and not errors:
        errors += check_rule_items(data)
        errors += check_rule_origin_and_templates(data, in_catalogue=Path(path).resolve().parent.name == "rules")
    if kind == "character" and not errors:
        errors += check_character_semantics(data)
    if kind == "context" and not errors:
        errors += check_context_semantics(data, characters_dir)
    return errors


def registry_templates():
    """Les ids des gabarits déclarés dans scripts/exercises/registry.gd (ExerciseRegistry.TEMPLATES)."""
    source = (ROOT / "scripts" / "exercises" / "registry.gd").read_text(encoding="utf-8")
    return set(re.findall(r'^\t"([a-z0-9_]+)": \{"path"', source, re.MULTILINE))


def check_rule_origin_and_templates(data, in_catalogue):
    """Une règle de data/rules est du catalogue (pas « llm ») ; ses gabarits existent dans le registre."""
    errors = []
    if in_catalogue and data.get("origin", "catalogue") != "catalogue":
        errors.append("$.origin: une règle de data/rules est du catalogue ; « llm » est réservé à user://rules")
    known = registry_templates()
    for template in data["templates"]:
        if known and template not in known:
            errors.append(f"$.templates: le gabarit « {template} » n'est pas dans le registre des exercices")
    return errors


def check_rule_items(data):
    """Les `items` d'une règle suivent le sous-schéma de leur domaine (data/schemas/rules/)."""
    domain_schema = SCHEMAS / "rules" / f"{data['domain']}.schema.json"
    if not domain_schema.exists():
        return []
    schema = json.loads(domain_schema.read_text(encoding="utf-8"))
    errors = []
    for i, item in enumerate(data["items"]):
        item_errors = check_schema(item, schema, f"$.items[{i}]")
        errors += item_errors
        if data["domain"] == "conjugaison" and not item_errors:
            errors += check_conjugation_semantics(item, f"$.items[{i}]")
    return errors


def check_conjugation_semantics(item, path):
    """Une forme conjuguée : ses syllabes la redonnent, et aucun intrus ne l'égale (docs/05)."""
    errors = []
    if "".join(item["syllables"]).lower() != item["form"].lower():
        errors.append(f"{path}: les syllabes {item['syllables']} ne redonnent pas « {item['form']} »")
    if item["form"] in item["distractors"]:
        errors.append(f"{path}: « {item['form']} » est aussi un intrus")
    return errors


def discover(data_dir):
    found = []
    for folder, kind in FOLDERS.items():
        for path in sorted((data_dir / folder).rglob("*.json")):
            found.append((path, kind))
    if (data_dir / "rewards.json").is_file():
        found.append((data_dir / "rewards.json", "rewards"))
    if (data_dir / "postcards.json").is_file():
        found.append((data_dir / "postcards.json", "postcards"))
    if (data_dir / "village_growth.json").is_file():
        found.append((data_dir / "village_growth.json", "village_growth"))
    return found


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--kind", choices=sorted(KINDS), help="type des fichiers donnés")
    parser.add_argument("--data-dir", type=Path, default=ROOT / "data")
    parser.add_argument("files", nargs="*", type=Path)
    args = parser.parse_args(argv)
    if args.files:
        if not args.kind:
            parser.error("--kind est obligatoire avec des fichiers")
        targets = [(f, args.kind) for f in args.files]
    else:
        targets = discover(args.data_dir)
    failed = 0
    for path, kind in targets:
        errors = validate_file(path, kind, args.data_dir / "characters")
        if errors:
            failed += 1
            print(f"ERREUR {path} ({kind})")
            for err in errors:
                print(f"  - {err}")
        else:
            print(f"ok     {path}")
    print(f"{len(targets)} fichier(s), {failed} en erreur")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
