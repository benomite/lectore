<a href="https://benomite.github.io/brigade/"><picture><source media="(prefers-color-scheme: dark)" srcset="https://benomite.github.io/brigade/badge-cooked-by-brigade-sombre.svg"><source media="(prefers-color-scheme: light)" srcset="https://benomite.github.io/brigade/badge-cooked-by-brigade-clair.svg"><img alt="Cooked by Brigade" src="https://benomite.github.io/brigade/badge-cooked-by-brigade-clair.svg" height="28"></picture></a>

# Lectore

Jeu vidéo 3D (Godot 4) pour aider un enfant de 8 ans, en CE2, à lire et à apprendre ses mots de dictée de la semaine.

> Tu es le facteur d'un petit village peint à l'aquarelle : pour livrer le courrier, il faut lire.

PC et Mac, manette d'abord, publiable sur Steam à terme.

## État

Une tournée se joue en entier : l'accueil, trois livraisons dans un village 3D peint à l'aquarelle, le retour à la Poste, un tampon et une lettre. Les premiers exercices portent sur **être** et **avoir** au présent (« La phrase vivante », puis « La lettre mouillée »), suivis des dix mots de la semaine. Suite : [la feuille de route](docs/08-feuille-de-route.md).

## Exporter un build (Windows, Mac)

Avec Godot 4.8 et ses modèles d'export installés : `bash tools/export.sh` (ou `windows` / `mac`). Les builds arrivent dans `build/` (ignoré par git) : `build/windows/Lectore.exe` (x86_64, un seul fichier) et `build/mac/Lectore.zip` (universel, non signé : au premier lancement, clic droit > Ouvrir). Aucun secret ni fichier de développement n'y entre. La manette est reconnue par la base SDL de Godot ; toutes les actions du prototype y sont liées.

## Documentation

| Document | Contenu |
|---|---|
| [CLAUDE.md](CLAUDE.md) | Règles pour les agents de code : conventions, invariants, comment travailler dans ce dépôt |
| [docs/00-vision.md](docs/00-vision.md) | Pitch, public, intentions, principes non négociables |
| [docs/01-game-design.md](docs/01-game-design.md) | Univers, personnages, boucle de jeu, jeu libre, contrôles, caméra |
| [docs/02-moteur-exercices.md](docs/02-moteur-exercices.md) | Contenu × gabarit × contexte, gabarits, progression par mot, rythme de la semaine |
| [docs/03-direction-artistique.md](docs/03-direction-artistique.md) | Carnet aquarelle, palette, piliers, rendu des mots |
| [docs/04-architecture-godot.md](docs/04-architecture-godot.md) | Structure du projet Godot, autoloads, scènes, conventions de code |
| [docs/05-donnees.md](docs/05-donnees.md) | Formats de fichiers : liste hebdo, catalogue de règles, progression, sauvegarde |
| [docs/06-espace-parent.md](docs/06-espace-parent.md) | Saisie de la liste hebdo, suivi, réglages |
| [docs/07-pipeline-assets-voix.md](docs/07-pipeline-assets-voix.md) | Images Gemini, post-traitement, voix ElevenLabs, cache audio |
| [docs/08-feuille-de-route.md](docs/08-feuille-de-route.md) | Jalons et tâches découpées, avec critères d'acceptation |
| [docs/09-questions-ouvertes.md](docs/09-questions-ouvertes.md) | Ce qui n'est pas encore tranché |
| [docs/10-installer-a-la-maison.md](docs/10-installer-a-la-maison.md) | Pour le parent : installer le build Mac, saisir la semaine, lancer une tournée |
| [docs/glossary.md](docs/glossary.md) | Vocabulaire du projet (tournée, gabarit, contexte…) |
| [docs/decisions/](docs/decisions/) | Décisions d'architecture (ADR) |

## Sources

- Document de concept (Claude Doc) : https://claude.ai/artifact/1Bevy8ncAdi18p39JEqGDQ
- Moodboard et charte DA : https://claude.ai/artifact/RfGVXswHDcJ8CosSSSE51W

En cas de divergence, **ce dépôt fait foi** pour le développement ; les changements de concept sont reportés ici.
