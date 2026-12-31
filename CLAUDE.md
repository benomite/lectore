# CLAUDE.md – Lectore

Instructions pour tout agent (Claude Code ou autre) qui travaille dans ce dépôt. `AGENTS.md` renvoie ici.

## Le projet en 5 lignes

- Jeu 3D Godot 4 (GDScript) pour un enfant de 8 ans en difficulté de lecture et d'orthographe.
- Le joueur est le facteur d'un village aquarelle : **livrer = lire**. La lecture est la mécanique principale, pas une porte vers le jeu.
- Sessions (« tournées ») de 10 à 15 min, ~3 par semaine, sur la liste de 10 mots de dictée de la semaine + une règle de grammaire.
- Langue du jeu : **français**. Langue de la doc et des commentaires : français. Identifiants de code : anglais.
- Lire d'abord : [docs/00-vision.md](docs/00-vision.md), puis le document lié à la tâche.

## Invariants (ne jamais casser)

1. **Aucune erreur n'est punitive** : pas de vie perdue, pas de chrono qui sanctionne, pas de son d'échec agressif. Une erreur déclenche une réaction drôle, une réécoute et un indice, puis on réessaie.
2. **L'audio est partout** : tout texte lisible en jeu peut être lu à voix haute via l'action `read_aloud`. Un texte sans audio est un bug. **Exception : le moulin**, où un écrit du monde se lit avec les yeux et une parole s’entend ([ADR 0007](docs/decisions/0007-moulin-jeu-d-exploration.md)).
3. **Les mots restent nets** : les lettres ne sont jamais filtrées par l'aquarelle (pas de shader, pas de post-process, pas de grain). Un texte est écrit à l'encre `#241C17` sur une feuille de papier opaque `#FFFBF0` (bord lavé et petite ombre permis, forme selon l'usage) : à l'écran, au-dessus du filtre ; sur une planche du village, dans la scène 3D, à la même encre sur une peinture à la chaux opaque `#F5E8CC` (contraste d'au moins 12), où le filtre laisse les mots intacts ([ADR 0004](docs/decisions/0004-mots-poses-dans-le-decor.md)). Au moulin, les mots gravés dans le bois s'ouvrent en page nette quand on les touche.
4. **Aucun texte dans les images** : les images générées n'ont jamais de lettres ; tout texte est ajouté par le moteur.
5. **La syllabe est l'unité** : tout mot manipulé en jeu a un découpage syllabique (`syllables`), utilisé pour l'affichage coloré et les exercices.
6. **Le parent ne touche jamais au code** : la liste hebdo passe par l'espace parent ou un fichier de données, jamais par une modification de script ou de scène.
7. **Aucun secret dans le dépôt ni dans le build** : la clé ElevenLabs reste sur la machine du parent (variable d'environnement ou fichier hors dépôt). Voir [docs/07](docs/07-pipeline-assets-voix.md).
8. **Contrôles minimalistes** : au début, stick + un bouton d'action + le bouton de lecture. Chaque nouveau bouton est introduit en jeu.

## Conventions

- Godot **4.8.x** (version épinglée dans `project.godot`, ne pas monter de version mineure sans décision).
- GDScript typé statiquement (`var x: int`, fonctions typées). Pas de C#.
- Arborescence, autoloads et conventions de nommage : [docs/04-architecture-godot.md](docs/04-architecture-godot.md).
- Données de jeu en **JSON** lisible (pas de `.tres` pour les données éditées par un humain) : [docs/05-donnees.md](docs/05-donnees.md).
- Tests : GUT (Godot Unit Test) pour la logique pure (moteur d'exercices, progression, découpage syllabique). Toute logique du moteur d'exercices a des tests.
- Les scènes `.tscn` sont du texte : les garder petites et composables, une responsabilité par scène.
- Pas d'asset binaire lourd non suivi : images et audio sous `assets/`, voir la doc pipeline.

## Comment prendre une tâche

1. Les tâches sont des **issues GitHub**, mises sur le rail et qualifiées par la cuisine Brigade (voir la section « Équipe multi-agents » en fin de fichier). [docs/08-feuille-de-route.md](docs/08-feuille-de-route.md) reste la vue d'ensemble des jalons ; chaque issue reprend l'identifiant de sa tâche (`P1-03`…), ses dépendances et ses critères d'acceptation.
2. Une issue = une branche = une PR, qui ferme l'issue (`Closes #N`). Ne pas déborder du périmètre de l'issue.
3. Une PR est terminée quand les critères d'acceptation sont vérifiés et que les gates passent (`.claude/brigade/gates.sh`, qui lance les tests GUT dès qu'ils existent).
4. Si une tâche révèle un trou dans la doc, mettre à jour la doc dans la même PR, ou noter la question dans [docs/09-questions-ouvertes.md](docs/09-questions-ouvertes.md).
5. Une décision structurante (dépendance, format, architecture) donne lieu à un ADR dans `docs/decisions/`.
6. Vocabulaire : [docs/glossary.md](docs/glossary.md).

## Ce qu'il ne faut pas faire

- Inventer du contenu pédagogique hors catalogue (règles, banques de mots) sans le signaler dans la PR.
- Ajouter une mécanique de pression (temps limité, score qui baisse, classement).
- Afficher une information importante uniquement par une icône : le jeu doit faire lire.
- Appeler ElevenLabs depuis une tournée, depuis l'écran titre ou à chaque lancement : l'audio est généré une fois puis mis en cache. Seul l'espace parent le fait (`VoiceGenerator`), à l'enregistrement d'une semaine, pour les clips qui manquent, avec la clé de la machine du parent ([ADR 0003](docs/decisions/0003-voix-depuis-espace-parent.md)).

## Équipe multi-agents (plugin brigade)

The bold labels of the bindings below stay in French: Brigade looks them up by these exact words.

- **Branche d'intégration** : `main`
- **Worktrees** : `<parent of the repo>/lectore-wt/<n>-<slug>` — a sibling of the repo, the parent is computed (`dirname "$(git rev-parse --show-toplevel)"`)
- **Setup worktree** : `.claude/brigade/worktree-setup.sh <n> <WT>`
- **Gates** : `.claude/brigade/gates.sh <WT>`
- **Zones de fichiers** : scenes/ (world, player, exercises, ui, parent), scripts/ (core, learning, exercises), shaders/, data/ (JSON), assets/, tools/ (Python), tests/, docs/
- **Dev local** : Open the project in Godot 4.8 (Godot.app) or run `.claude/brigade/godot.sh --path .`; unit tests: `.claude/brigade/godot.sh --headless -s addons/gut/gut_cmdln.gd -gexit`, one script with `-gdir=res://tests/unit/<dir> -gselect=<script>`. A cook's sandbox runs only the commands of `.claude/brigade/bac-a-sable.json`: call Godot through `.claude/brigade/godot.sh`, never `godot`
- **Doc vivante** : docs/00-vision.md
- **Captures** : `.claude/brigade/godot.sh --path . --resolution 1280x720 -s res://tools/capture_scene.gd -- <res://scène.tscn> <sortie.png>` — needs a real window (not `--headless`), so it does not run inside a sandbox that blocks the macOS window server.
