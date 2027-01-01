# Architecture technique (Godot)

Décision moteur : [ADR 0001](decisions/0001-moteur-godot.md).

## Socle

- **Godot 4.8.x**, renderer **Forward+** (desktop). Version épinglée : on ne change pas de version mineure sans ADR.
- **GDScript typé** uniquement. Pas de C#, pas de GDExtension sans ADR.
- Cibles d'export : Windows x86_64, macOS universel. Linux / Steam Deck en bonus.
- Résolution de référence 1920×1080, `stretch_mode = canvas_items`, `aspect = expand`.
- Langue : français (textes en données, pas en dur dans les scènes, pour permettre d'autres listes plus tard).

## Arborescence cible

```
lectore/
├── project.godot
├── CLAUDE.md, AGENTS.md, README.md
├── docs/                         # cette documentation
├── addons/
│   └── gut/                      # tests unitaires
├── assets/
│   ├── art/                      # images validées (post-traitées), par lieu / type
│   │   ├── decors/ objets/ personnages/ ui/
│   ├── audio/
│   │   ├── voice/fixed/          # voix fixes du jeu (habitants, consignes), versionnées
│   │   ├── sfx/ music/
│   └── fonts/
├── data/                         # données éditées par des humains (JSON)
│   ├── rules/                    # catalogue de règles + banques de mots/phrases
│   ├── contexts/                 # contextes de mission
│   ├── characters/               # habitants
│   ├── wordlists/                # listes fournies (Steam) et exemple de liste hebdo
│   └── rewards.json
├── scenes/
│   ├── main/                     # Main, boot, transitions
│   ├── world/                    # village, bâtiments, zones de caméra
│   ├── player/                   # facteur, contrôleur, vélo
│   ├── exercises/<id>/           # un dossier par gabarit
│   ├── ui/                       # étiquettes de mots, bulles, HUD, menus
│   └── parent/                   # espace parent
├── scripts/
│   ├── core/                     # autoloads, palette, utilitaires
│   ├── learning/                 # logique pure : progression, planner, syllabes, intrus
│   └── exercises/                # base Exercise, request/result
├── shaders/                      # aquarelle, papier
├── tests/                        # tests GUT (miroir de scripts/)
└── tools/                        # scripts hors jeu (Python) : post-traitement images, voix ; tools/mill/monkey.gd (Godot) joue au hasard et relève les pièges : `--headless --fixed-fps 60 -s tools/mill/monkey.gd -- <graine> <secondes>`
```

Les données **utilisateur** (liste hebdo saisie, progression, sauvegarde, cache audio généré) vivent dans `user://` (dossier utilisateur Godot), **jamais** dans `res://`.

## Autoloads (singletons)

| Autoload | Rôle |
|---|---|
| `GameState` | Sauvegarde / chargement, profil joueur, réglages. Seul à écrire dans `user://save/`. |
| `WordBank` | Charge la liste hebdo active, les listes passées, le catalogue de règles. Expose des `WordItem` / `RuleItem`. |
| `Progress` | Fiches de progression par mot (étape, boîte, aide, historique). Logique dans `scripts/learning/`. |
| `SessionDirector` | Déroule une tournée : demande un `SessionPlan` au planner, enchaîne tri → livraisons → retour, collecte les résultats. |
| `Speech` | Point d'entrée unique de l'audio parlé : `speak(text_or_id)`. Choisit la voix de l'habitant présent quand la phrase est la sienne, sinon celle de l'oiseau (`who_says`), et annonce qui parle (`voiced`). Résout cache → fichier → TTS système en secours. |
| `ReadAloud` | Action `read_aloud` : lit le `WordLabel` visé (focalisé, sous le curseur, ou `WorldText` le plus proche de la visée) ; sans cible, relit le dernier texte offert à la lecture (`set_instruction`) ; en marchant, l'adresse du colis. |
| `Sound` | Musique, ambiances et effets du village ; baisse la musique pendant la lecture ; volumes réglés par le parent (voir [07](07-pipeline-assets-voix.md#sons-et-musique)). |
| `InputHints` | Détecte la manette, fournit les glyphes de boutons, gère l'introduction progressive des actions. |
| `Events` | Bus de signaux globaux (`word_read`, `exercise_finished`, `delivery_done`…). |

La logique d'apprentissage (`scripts/learning/`) est en **classes pures** (`RefCounted`), sans dépendance aux nœuds, pour être testée en headless.

## Exercices

```gdscript
# scripts/exercises/exercise.gd
class_name Exercise extends Node

signal finished(results: Array[ExerciseResult])

## Appelé par SessionDirector après instanciation de la scène du gabarit.
func start(request: ExerciseRequest) -> void:
    pass
```

- `ExerciseRequest` (`RefCounted`) : `template_id`, `items: Array[WordItem]` (ou `RuleItem`), `help_level: int`, `context: MissionContext`, `seed: int`.
- `ExerciseResult` (`RefCounted`) : `item_id`, `success: bool`, `attempts: int`, `help_used: Array[String]`, `duration_s: float`.
- Un gabarit = `scenes/exercises/<id>/<id>.tscn` + script qui étend `Exercise`. Enregistré dans `scripts/exercises/registry.gd` avec les étapes de mot qu'il couvre.
- Les gabarits n'écrivent jamais dans `Progress` : ils renvoient des résultats, `SessionDirector` les transmet.

## Texte et lecture à voix haute

- Un seul composant pour tout texte lisible : `WordLabel` (mot) / `SentenceLabel` (phrase), dans `scenes/ui/`. Ils gèrent l'étiquette blanche, les syllabes colorées, la surbrillance, et s'enregistrent comme cibles de `read_aloud`.
- Les textes « dans le monde » (panneaux, enseignes) sont des `WorldText` (Node3D) : une feuille et ses lettres, posées dans la scène 3D. `CrispWords`, sur le conteneur du monde, donne au filtre aquarelle la place de chaque feuille à l'écran, et le filtre en laisse les mots intacts (invariant n°3, [ADR 0004](decisions/0004-mots-poses-dans-le-decor.md)). Pas de `Label3D` en dehors de `WorldText`.
- `read_aloud` : la cible est le `WordLabel` focalisé (UI) ou le `WorldText` visible le plus proche de l'axe de visée du facteur.
- Un `WordLabel` peut dire plus qu'il ne montre (`spoken_text`) : une consigne fait entendre le mot à recomposer sans l'écrire (`fix_label`).

## Le moulin

L'écran-titre est dans `scenes/title/` : `TitleScreen` écrit les mots, `BarePaper` est la feuille qui laisse voir le tableau. **Le tableau est le lieu lui-même** : `main.gd` prépare `MillScene` et `RoundScene` derrière la feuille blanche (`waits_on_the_title`), `LivingPainting` en accroche un et endort l'autre, et le clic le réveille (`wake`). Il n'y a donc rien à charger au moment d'entrer. Chaque lieu a son propre `World3D`.

**Aucun mur invisible** : ce qui arrête le facteur se voit. Le bord de chaque lieu est un muret (`scenes/world/nature/enclosure/`), avec une barrière sur chaque route et une clôture en travers de la rivière ; son tracé est `enclosure` dans la carte du lieu.

`scenes/mill/` est un lieu complet et indépendant du village ; `MillScene` (`mill.gd`) l'assemble.

| Dossier ou fichier | Rôle |
|---|---|
| `works/` | la mécanique : `MillWorks` (logique pure de l'eau, de la roue, du rouet et du panier, testée seule), vannes, roue |
| `land/` | plan, relief, sol et eaux, tirés de `data/mill/map.json` ; `MillCurrents` dit où l'eau emporte ce qui flotte, `WaterPassage` le fait passer sous la vanne ou par la roue |
| `outdoors/`, `indoors/` | ce qui se voit et se touche dehors et dedans ; `outdoors/boat/` : la barque, ses rames et le corps du rameur |
| `loose/` | les petites choses qu'on ramasse et qu'on lance : `LooseThing` (vol, rebond, flottaison), `LooseThings` (celles du lieu), `PlayingHand` (la main du facteur), `LivingAnswers` (qui réagit) |
| `reading/` | les papiers et la page qu'on lit |
| `bag/` | la besace : le carnet et les objets trouvés, qu'on en sort à la main |
| `threshold/` | la porte qu'on pousse et qu'on franchit |
| `people/` | l'habitante : ses humeurs, ses gestes, ses promenades ; elle ne parle que par ses enregistrements (`Speech.play_recording`) |
| `mill_story.gd` | ce qui a été lu et fait, sauvegardé dans `user://save/mill.json` |
| `mill_curiosities.gd` | la liste de tout ce qui répond quand on le touche |
| `mill_daylight.gd`, `free_camera.gd` | la lumière qui avance avec l'histoire, la caméra que le joueur tourne |

## Voix et colis dans le monde

[ADR 0005](decisions/0005-voix-et-colis-dans-le-monde.md).

- `VillageVoices` (`scenes/world/voices/`) relie `Speech` aux corps : la bulle suit la tête de celui qui parle, il bouge en parlant, et le son vient de sa place à l'écran.
- `Doorstep.welcome` place l'habitant et le facteur face à face devant la porte. `become_a_stage` les cache quand un exercice joue sa propre scène.
- `ParcelLoad` (`scenes/player/carrying/`) est la pile de colis : devant la Poste, dans les bras, à l'arrière du vélo ou sur la tête dans l'eau. Un `AddressedParcel` porte son étiquette (`WorldText`) ; seule celle du dessus se voit. `CarryingArms` avance les bras.
- `GuidedCamera.look_closely` montre l'étiquette de près au départ et quand l'enfant demande à la lire.

## Rendu aquarelle

Approche de départ, à valider par un spike ([08](08-feuille-de-route.md), tâche P0-03) :

1. Géométrie low-poly, matériaux non éclairés ou toon (`shading_mode = unshaded` ou lumière en paliers) avec textures peintes.
2. Ombres teintées bleu-violet (couleur d'ombre stylisée plutôt que noire).
3. Post-traitement du rendu 3D par un shader sur le conteneur de la vue : touches de pinceau, bords séchés, granulation dans les creux du papier, plus une couche d’auréoles accrochée au monde ([ADR 0002](decisions/0002-rendu-aquarelle.md))
4. UI et textes de l'écran dans des `CanvasLayer`, rendus après : jamais affectés. Les mots du village sont laissés intacts par le filtre.

Critère du spike : une maison + le bureau de poste, lisibles et « peints » à 60 i/s sur une machine modeste (Mac Apple Silicon d'entrée de gamme, PC avec iGPU récent).

## Caméra

`CameraZone` (Area3D) posées dans le niveau : quand le facteur entre dans une zone, la caméra interpole vers le point de vue de la zone (position, cible, FOV) et suit le joueur dans des limites. Pas de contrôle caméra par le joueur au départ. Quand une maison, un arbre ou une colline cache le facteur, `GuidedCamera` prend la première de ses places (`STANCES`) d'où on le voit, et revient quand la voie est libre.

## Relief

`VillageRelief.height_at` donne la hauteur du sol partout, `walk_height_at` celle où l'on marche (le tablier du pont compris), `water_depth_at` la profondeur de l'eau. Tout ce qu'on pose dans le village passe par `on_ground` ou `on_walkway` : aucune hauteur écrite à la main.

## Sauvegarde

- `user://save/profile.json` : profil, réglages, récompenses, carte découverte.
- `user://save/progress.json` : fiches de progression par mot.
- `user://save/history.jsonl` : une ligne par tournée jouée (plan + résultats) : sert au suivi parent et au débogage.
- Écriture atomique (fichier temporaire puis renommage), versionnée (`"version": 1`) avec migrations.

Formats détaillés : [05](05-donnees.md).

## Tests

- **GUT** pour `scripts/learning/` (planner, progression, syllabes, intrus) et les parseurs de données.
- Commande : `godot --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests -gexit`.
- CI GitHub Actions (à poser en P0) : import du projet + tests headless + validation des JSON de `data/` contre leurs schémas.

## Conventions de code

- Fichiers et dossiers en `snake_case`, classes en `PascalCase` (`class_name`), signaux au passé (`delivery_done`).
- Un script par scène, nommé comme la scène.
- Pas de chemins `res://` en dur hors des registres et des autoloads : utiliser des `@export` ou des constantes centralisées.
- Textes visibles par le joueur : toujours issus des données, jamais littéraux dans le code (sauf debug).

## L'essai du ruisseau (`scenes/brook/`)

Une scène à part, `scenes/brook/brook_scene.tscn`, pour éprouver la construction avec l'eau avant de la faire entrer au moulin. Le moulin n'en dépend pas.

| Dossier | Rôle |
|---|---|
| `water/` | `FlowingWater` calcule l'eau sur une grille (niveau, profondeur, courant) ; `BrookSurface` la peint, avec le sol. |
| `land/` | `BrookPlan` lit `data/brook/place.json` ; `MovingGround` est le sol qu'on creuse, avec les `BrookPiece` posées dessus (pierre, rondin, planche) ; `BrookLand` plante le décor. |
| `hands/` | `BrookHand` fait agir le facteur ; `Spade` est la pelle ; `AtHand` est une chose à sa portée et ce qu'elle lui permet. |
| `works/` | La roue, sa corde (`WheelRope`) et ce qu'elle tire par un `RopeHook` : la cloche, la scie. |
| `life/` | Ce qui répond à l'eau : poissons, feuilles, fleurs. |

- **Un outil pour chaque geste.** Mains nues, le clic prend, touche et lit ; il ne creuse que pelle en main. `change_tool` (clic droit, E, gâchette haute droite) range la pelle dans le dos ou la reprend ; un mot l'explique quand on la trouve.
- **Chaque matière a son rôle.** La terre remuée part avec le courant ou s'affaisse sous l'eau profonde ; les pierres tiennent ; une planche fait vanne.
- **Ajouter une machine**, c'est lui donner un `RopeHook` et l'ajouter à `WheelRope.hooks`.

Rien n'est scripté : la roue, les poissons et les fleurs ne lisent que `depth_at` et `current_at`.
