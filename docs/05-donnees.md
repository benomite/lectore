# Formats de données

Principes :

- **JSON** lisible, indenté, UTF-8, un champ `"version"` à la racine.
- Données du jeu (éditées par nous) dans `res://data/`, versionnées dans le dépôt, avec un schéma JSON dans `data/schemas/`.
- Données du joueur et du parent dans `user://`, jamais dans le dépôt.
- Identifiants en `snake_case` ASCII ; textes affichés en français avec accents.

## Liste hebdo

C'est la seule donnée saisie chaque semaine. Écrite par l'espace parent ([06](06-espace-parent.md)) dans `user://weeks/<annee>-W<semaine>.json`. La liste active est la plus récente.

### Saisie rapide (texte)

Pour le prototype, et comme raccourci permanent, le jeu accepte un fichier texte `user://weeks/import.txt` (ou collé dans l'espace parent) :

```
# semaine du 14 décembre
règle: pluriel_s_x
chapeau
gâteau
cheval
bateau
oiseau
le château
beaucoup
toujours
il faut
la maison
```

- Une ligne = un mot ou une courte expression (le déterminant est autorisé et conservé pour l'audio).
- `règle:` (optionnel) = identifiant du catalogue.
- Lignes vides et `#` ignorées. Le jeu convertit en JSON, découpe en syllabes et demande validation.

### Format JSON

```json
{
  "version": 1,
  "week": "2026-W51",
  "created_at": "2026-12-14T18:02:00+01:00",
  "rule_id": "pluriel_s_x",
  "words": [
    {
      "id": "chapeau",
      "text": "chapeau",
      "display": "le chapeau",
      "syllables": ["cha", "peau"],
      "tricky": [3, 6],
      "distractors": ["chapo", "chapau"],
      "audio": "user://voice/words/9f2c1a.ogg"
    }
  ]
}
```

| Champ | Obligatoire | Description |
|---|---|---|
| `id` | oui | Identifiant stable du mot (sert de clé de progression, même si la liste change). Dérivé du texte sans accents ni espaces. |
| `text` | oui | Le mot à apprendre, tel qu'écrit dans la dictée. |
| `display` | non | Forme affichée/lue avec déterminant (« le chapeau »). Par défaut `text`. |
| `syllables` | oui | Découpage syllabique écrit. Calculé automatiquement, corrigeable par le parent. La concaténation doit redonner `text` (hors espaces). |
| `tricky` | non | Indices `[début, fin[` du passage difficile dans `text` (pour `tricky_part`). Calculé si absent. |
| `distractors` | non | Intrus orthographiques imposés. Complétés automatiquement. |
| `meaning` | non | Une phrase du village qui emploie le mot et dit ce qu'il veut dire (« Le boulanger sort un gâteau tout chaud du four. »). |
| `tip` | non | L'astuce d'orthographe, dite à l'enfant avec ses mots (« Un chapeau sur le a, et eau à la fin. »). |
| `picture` | non | Nom d'un fichier de `assets/art/mots/` (ou chemin `res://` / `user://`) : l'image peinte du mot, sans aucun texte. |
| `audio` | non | Chemin du fichier voix en cache. Rempli par le pipeline voix. |

Dès qu'un mot a une `meaning` ou une `tip`, la première fois qu'il paraît dans la semaine (`WordPresentation`) le jeu le présente sur une carte : l'image (si la fiche en a une), le mot en syllabes, la phrase et l'astuce, lus à voix haute. Un mot sans image garde sa phrase et son astuce ; un mot sans phrase ni astuce n'est pas présenté.

## Catalogue de règles

`res://data/rules/<rule_id>.json`, calé sur le programme de CE2 en vigueur depuis la rentrée 2025 (liste à confirmer, voir [09](09-questions-ouvertes.md)).

```json
{
  "version": 1,
  "id": "pluriel_s_x",
  "title": "Le pluriel des noms en -s et -x",
  "domain": "accords_gn",
  "templates": ["parcel_count", "odd_one_out", "wet_letter"],
  "explanation": "Quand il y en a plusieurs, on ajoute un s. Les mots en -eau prennent un x.",
  "items": [
    { "singular": "un chat", "plural": "des chats" },
    { "singular": "un bateau", "plural": "des bateaux" }
  ],
  "sentences": [
    { "text": "Le facteur livre trois {plural}.", "slots": ["plural"] }
  ]
}
```

Domaines prévus (premier catalogue) : accords dans le groupe nominal (pluriel en -s et -x, féminin, adjectif), accord sujet-verbe, être et avoir, verbes du 1er groupe et verbes fréquents (faire, aller, dire, venir, pouvoir, voir, vouloir, prendre) au présent, à l'imparfait, au futur et au passé composé, types et formes de phrases.

### La leçon d'une règle (`lesson`, facultatif)

Une règle qui porte `lesson` donne sa leçon avant la première livraison de la semaine : `pages` (un `title` et des `lines`, montrées une à une, chacune `text` et son `example`, une phrase du village), puis `reminder` (1 à 3 lignes) que les tournées suivantes disent à la place, chacune à côté de sa peinture si `reminder_pictures` en nomme une (`farine_etre` pour `assets/art/phrases/farine_etre_v1.png`). Chaque ligne se dit à voix haute avec son exemple ; l'enfant avance avec `interact` et relit n'importe quelle ligne avec le bouton de lecture ; l'affiche du bureau de poste rouvre la leçon complète. Quand la tournée s'ouvre sur « La phrase vivante », l'enfant joue d'abord : seul le rappel est dit, après cette première livraison. Une règle sans `lesson` n'a ni leçon ni affiche. Exemple : `data/rules/etre_avoir_present.json`. Les textes de la leçon entrent dans les clips à générer (`RoundTexts`, `voice_cache.py`).

La structure de `items` dépend du domaine (pluriel, conjugaison, phrase) : chaque domaine a son sous-schéma dans `data/schemas/rules/`. Le planificateur ne joue une règle qu'avec un gabarit de son champ `templates`.

### Domaine `conjugaison`

`data/schemas/rules/conjugaison.schema.json`, joué par `wet_letter` (« La lettre mouillée ») : le pronom et l'infinitif sont affichés, l'enfant choisit la bonne forme conjuguée parmi la forme attendue et 1 ou 2 intrus. Exemple : `data/rules/imparfait_2e_groupe.json`.

```json
{ "pronoun": "nous", "infinitive": "finir", "form": "finissions",
  "syllables": ["fi", "nis", "sions"], "distractors": ["finissaient", "finissiez"] }
```

| Champ | Obligatoire | Rôle |
|---|---|---|
| `pronoun` | oui | `je`, `j'` (devant « ai »), `tu`, `il`, `elle`, `nous`, `vous`, `ils` ou `elles`. |
| `infinitive` | oui | Le verbe, affiché dans le trou « nous ___ (finir) » et lu avec le pronom. |
| `form` | oui | La forme attendue, un seul mot. |
| `syllables` | oui | Son découpage syllabique (invariant 5) ; leur concaténation redonne `form`. |
| `distractors` | oui | 1 ou 2 formes fausses, différentes de `form` ; une seule reste avec l'aide « moins d'intrus ». |

Les syllabes des intrus sont calculées (`Syllabifier`). L'id de l'item, clé de progression, est « pronom_forme » (`nous_finissions`). `tools/validate_data.py` refuse un item sans `syllables`, ou dont les syllabes ne redonnent pas la forme.

### Phrases vivantes (`living`)

Une règle qui liste `living_sentence` (« La phrase vivante ») dans ses `templates` porte un champ `living` : l'indice de chaque verbe et des scènes. Chaque scène a un personnage peint, trois fois : seul, avec l'objet (avoir), déguisé en l'objet (être), dans `assets/art/phrases/<personnage>_<seul|avoir|etre>_v1.png`. Le schéma est dans `data/schemas/rule.schema.json`, l'exemple dans `data/rules/etre_avoir_present.json`.

### Devinettes peintes (`riddles`)

Une règle qui liste `riddle` (« La devinette peinte ») dans ses `templates` porte un champ `riddles` et un champ `gaps`, dont les indices servent aussi aux verbes des devinettes. Chaque animal de `creatures` a sa peinture dans `assets/art/devinettes/<painting>_v1.png`, une phrase avec avoir, une phrase avec être, puis la réponse à deviner parmi deux autres animaux peints du même nombre (« le chat » ne se mêle pas aux « lapins »). Le schéma est dans `data/schemas/rule.schema.json`, l'exemple dans `data/rules/etre_avoir_present.json`.

### Phrases à trou (`gaps`)

Une règle qui liste `missing_word` (« Le mot envolé ») dans ses `templates` porte aussi un champ `gaps` : des phrases de lettre d'habitant où manque un mot, et l'indice de chaque bonne réponse. Exemple : `data/rules/etre_avoir_present.json`.

```json
"gaps": {
  "hints": { "a": "On peut dire « avait » ? Alors c'est « a »." },
  "sentences": [
    { "text": "Papi Gaston ___ un grand potager.", "answer": "a", "decoys": ["est"] }
  ]
}
```

| Champ | Obligatoire | Rôle |
|---|---|---|
| `hints` | oui | Pour chaque bonne réponse, l'indice lu après une erreur. |
| `sentences[].text` | oui | La phrase, avec un seul trou `___`, jamais en tête. Elle parle des habitants et des lieux du village, et prend un mot de la liste hebdo quand il va : une livraison préfère les phrases qui contiennent un mot de la semaine. |
| `sentences[].answer` | oui | Le mot du trou. |
| `sentences[].decoys` | oui | 1 ou 2 mots qui se confondent avec lui (a / est, a / à, est / et). |

La phrase se lit le trou en suspens (« Papi Gaston … un grand potager »), chaque étiquette de choix se lit dans sa phrase. L'id de l'item est celui de la phrase complète (`papi_gaston_a_un_grand_potager`).

## Contextes de mission

`res://data/contexts/<context_id>.json`

```json
{
  "version": 1,
  "id": "boulangerie_gateau",
  "place": "boulangerie",
  "character": "mme_farine",
  "templates": ["fix_label", "odd_one_out", "letter_stamps"],
  "parcel": "carton_rond",
  "lines": {
    "intro": "Bonjour petit facteur ! Tu as mon colis ?",
    "hint": "Écoute bien le mot : {word}.",
    "error": ["Oh ! Ce n'est pas mon colis, ça sent la chaussette !"],
    "success": ["Merci ! Tiens, un croissant pour la route."]
  }
}
```

- Chaque réplique est une **voix fixe** générée une fois (voir [07](07-pipeline-assets-voix.md#voix)), sauf les emplacements `{word}`, `{plural}`… qui jouent l'audio du mot inséré.
- Une bulle ≤ 10 mots, vocabulaire CE2.
- Un contexte de livraison (`"place": "maison"`) a en plus `lines.greeting` : la réplique d'ouverture de l'habitant à la porte, lue avant l'exercice : elle dit pourquoi on le fait dans l'histoire (« La pluie a effacé le verbe de ma lettre, aide-moi ! ») et demande quelque chose à l'enfant. Chaque habitant de maison a un contexte pour chaque gabarit de livraison ; la phrase n'a pas de « : » (la voix coupe un clip après chaque deux-points). `tools/validate_data.py` vérifie que l'habitant existe, que le salut est là et que chaque réplique tient en 10 mots.
- Une tournée tire un contexte par livraison (`ContextPicker`) : celui du gabarit qui n'a pas servi depuis le plus longtemps, jamais deux fois le même dans une tournée. Il faut donc au moins trois contextes par gabarit pour qu'aucun ne revienne avant trois tournées. Les ids tirés sont gardés dans `plan.contexts` de l'historique.

## Habitants

`res://data/characters/<id>.json` : `id`, `name`, `place` (le bâtiment où il vit : `HouseA` boulangerie de Mme Farine, `HouseB` atelier de Zoé au bord de la rivière, `HouseC` jardin de Papi Gaston, `HouseD` moulin de Basile, `HouseE` ferme de Rose, `HouseF` bibliothèque de Mila : ces trois-là sont au-delà de la place, et une tournée va toujours au moins à l'une d'elles ; une livraison à cette maison se joue avec ses contextes), `personality` (une phrase), `portrait` (`res://assets/art/perso/<id>_portrait_v1.png`, le visage neutre), `expressions` (`happy` : `<id>_happy_v1.png`, sa joie à une bonne réponse ; `puzzled` : `<id>_puzzled_v1.png`, sa tête perplexe et drôle à une erreur ; ces peintures servent à la leçon de Mila et à la lettre dictée ; ailleurs on voit son corps), `color` (le rond qui remplace le portrait tant que l'image n'existe pas). `farewell` est la phrase qu'il dit quand on lui a remis le dernier colis de la tournée. Sa voix est dans `data/voice.json` (`villager_voices`).

Chaque habitant se tient dehors à `spot` ([x, z] au sol). L'enfant lui parle avec `interact` : son `speech` dit d'abord `greeting` et `request` (une demande qui fait lire `word`, avec ses `syllables`), puis une phrase de `chat` à chaque nouvelle fois. La bulle est une étiquette nette, relue par `read_aloud`, et ses textes sont dans `round_texts`. Celui qui n'a pas de maison (`place: "Village"`, ex. `leon_pecheur`) ne reçoit pas de colis : il apparaît quand son étape `inhabitant` de `village_growth.json` est franchie, pour de bon.

## Ce qui se touche dans le village

Une chose répond par un geste et au plus un bruit, sans phrase. Pour en rendre une vivante, lui poser une `Curiosity` dans `VillageCuriosities` (`scenes/world/curiosities/`). Seuls les passants parlent : leurs phrases sont dans `lines.passer_by` de `res://data/round.json`.

## Qui dit quoi

Dans `res://data/round.json`, `said_by` donne, pour chaque habitant, les phrases de `lines` qui sont à lui. Les répliques d'un contexte sont à son habitant, la leçon est à Mila. Tout le reste est à l'oiseau bleu.

## Plan du village

`res://data/village_map.json` est le seul endroit où se placent les choses du village ([ADR 0006](decisions/0006-plan-du-village-en-donnees.md)). Positions en mètres `[x, z]` : `x` vers l'est, `z` vers le sud, la place en `[0, 0]`. Un angle (`yaw`) de 0 regarde vers le sud, vers le joueur ; la porte d'un lieu à livrer reste tournée vers le sud, à 0,45 près. `footprint` est l'emprise au sol `[x, z, largeur, profondeur]` autour du pas de la porte. Une rue est une suite de points, adoucie par le moteur ; `way` est la direction d'un pont.

Après un changement, repeindre le plan et la carte du jeu : `python3 tools/village/draw_map.py --font assets/fonts/Andika-Bold.ttf`.

## Le moulin

- `data/mill/map.json` : le plan du lieu, en mètres (x vers l'est, z vers le sud). `tools/mill/draw_map.py` en tire `docs/plans/moulin.png`. `signposts` y place les poteaux fléchés : chaque flèche a son mot et le point vers lequel elle se tourne.
- `data/mill/texts.json` : `texts` contient chaque écrit (`hand`, la main qui écrit, et `pages`), `louise` les répliques dites à voix haute. Changer une réplique demande de régénérer sa voix (`tools/voices/voice_cache.py`). ⚠️ Ce fichier raconte l'histoire.

## Croissance du village

`res://data/village_growth.json` (schéma `data/schemas/village_growth.schema.json`, vérifié par `tools/validate_data.py`) : ce que le village gagne au fil des tournées. `{"version": 1, "steps": [...]}`, chaque étape a :
- `id` : identifiant unique (`a-z`, chiffres, `_`) ;
- `kind` : `light` (une maison s'allume), `inhabitant` (quelqu'un emménage), `place` (un lieu ouvre) ou `gift` (l'habitant `target` donne le vélo à la 3e tournée : `GameState.bike_due`, phrase `bike_gift` de `round.json` qui nomme le bouton `bell`) ;
- `target` : le nom du nœud de la maison ou du lieu (`HouseA`, `Riverside`, `Pond`…), ou l'id de l'habitant (`zoe_peintre`) ;
- `rounds` : le nombre de tournées finies (tout l'historique, pas seulement la semaine) qui la débloque ;
- `text` : l'annonce en français (« Mme Farine a allumé sa lanterne. »). Elle entre dans `RoundTexts` / `voice_cache.py` (donc dans `tests/fixtures/round_texts.json`) : elle se lit à voix haute comme les répliques de tournée.

Un lieu de sorte `place` qui a un nœud `VillagePlace` dans le monde (`Pond`, l'étang) commence fermé : clôture, barrière et panneau « Fermé… pour l'instant ! » (`lines.closed_sign` de `data/round.json`). L'étape débloquée (`GameState.open_places()`), la barrière disparaît, le panneau porte son nom (`lines.places.<target>`), et la carte du village le liste.

Rythme : ~3 tournées par semaine ; une étape de chaque sorte avant la 3e tournée, puis une toutes les 2 à 4 tournées sur environ huit semaines. Une étape ne se perd jamais : `GameState.unlocked_growth()` compte l'historique des tournées, que `start_new_week()` ne vide pas, et rien n'est sauvegardé en plus. `GameState.new_growth_since(n)` rend les étapes franchies entre `n` tournées et l'historique actuel ; `finish_round` émet `village_grown(steps)` quand il y en a.

## Progression

`user://save/progress.json`

```json
{
  "version": 1,
  "words": {
    "chapeau": {
      "stage": "rebuild",
      "box": 2,
      "help_level": 1,
      "next_review": "2026-12-18",
      "first_seen": "2026-12-14",
      "streak_first_try": 1,
      "history": [
        { "date": "2026-12-14", "template": "fix_label", "success": true, "attempts": 1, "wrong": [] }
      ]
    }
  }
}
```

`wrong` : chaque mauvaise réponse que l'enfant a choisie ou construite et validée, dans l'ordre, telle qu'elle lui était montrée (« chapo », ou l'assemblage « chapo » d'un fix_label). Vide pour une réussite du premier coup. Les anciennes entrées sans `wrong` restent valides (lues comme vides).

## Historique des tournées

`user://save/history.jsonl` : une ligne JSON par tournée : `date`, `week`, `role`, `seed`, `plan` (gabarits, contextes, items), `results` (par item : `item_id`, `success`, `attempts`, `help_used`, `wrong`, `duration_s`), `duration_s`, `free_time_s`. `duration_s` est le vrai chrono de la tournée (du tri au retour) : c'est lui qui dit, au playtest, si une tournée tient en 10 à 15 minutes.

## Tournée et récompenses

- `res://data/round.json` : les répliques de la tournée (`lines`) : aller livrer, une par maison (`go_delivery` : `HouseA`…), mauvaise porte (`wrong_door`), rentrer (`go_return`), écran du retour (`return_title`, `stamp_one`, `stamp_many` avec `{n}`, `reward` avec `{reward}`, `continue`) et temps libre (`free`).
- `res://data/rewards.json` : `rewards`, une liste de `{ "id", "kind", "text" }` (`kind` : `stamp`, `decoration` ou `bike_part` ; `text` complète « Tu gagnes … ! » et sert, avec une majuscule, d'étiquette en grand au retour). Les récompenses `decoration` se posent autour du bureau de poste à la tournée suivante (`PostOfficeDecor.SPOTS` donne leur forme). Au retour, la première récompense pas encore gagnée, sinon une déjà vue, à tour de rôle ; jamais selon le nombre d'erreurs. Les ids gagnés vont dans `profile.json` (`rewards`). La peinture d'une récompense (ordinaire ou notable) n'est pas dans le JSON : elle se déduit de l'`id`, `res://assets/art/objets/reward_<id>_v1.png` (`RoundReturn.REWARD_PICTURE_PATH`). Sans peinture, l'écran du retour montre le nom seul et journalise un avertissement.

## Listes fournies (Steam)

`res://data/wordlists/<niveau>/<liste>.json`, même format que la liste hebdo, avec audio pré-généré dans `res://assets/audio/voice/wordlists/`. Utilisées quand aucun parent n'a saisi de liste.
