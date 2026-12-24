# ADR 0003 : Les voix de la semaine sont générées depuis l'espace parent

- Statut : **acceptée** (#142, épopée #133).

## Contexte

Les voix venaient d'une ligne de commande Python (`tools/voices/generate_week.py`), que le parent ne doit pas avoir à lancer (invariant n°6). Jusqu'ici, CLAUDE.md interdisait tout appel à ElevenLabs depuis le jeu.

## Décision

Le jeu peut appeler ElevenLabs, **à une seule condition** : depuis l'espace parent, quand une semaine est enregistrée.

- **Une fois par clip manquant** : seuls les textes absents de `user://voice/` sont demandés, avec la même clé de cache que `Speech.cache_key` (et `voice_cache.py`). Un clip en cache n'est jamais redemandé.
- **Jamais pendant une tournée**, ni sur l'écran titre, ni au lancement : `Speech` ne contacte toujours que le cache, puis la voix du système.
- **La clé reste sur la machine du parent** : variable `ELEVENLABS_API_KEY`, ou `~/.config/lectore/elevenlabs.key`. Jamais dans le dépôt, dans `res://` ni dans un export ; elle n'apparaît dans aucun message.
- **Jamais bloquant** : sans clé, sans réseau ou sur une erreur d'ElevenLabs, la semaine est enregistrée et l'espace parent dit en clair que la voix sera celle du système. Au premier échec, la génération s'arrête (les clips déjà faits restent) ; elle reprend à l'enregistrement suivant, là où elle s'était arrêtée.
- **Appels l'un après l'autre**, sans parallélisme : une semaine de 10 mots demande environ 600 clips la première fois (11 000 caractères, mesuré avec le même calcul en Python), beaucoup moins ensuite.

La liste des textes est construite en GDScript (`RoundTexts`), port de `round_texts` de `tools/voices/voice_cache.py`. Les deux sont comparés sur `tests/fixtures/round_texts.json` : tout texte lu en jeu qui s'ajoute doit passer dans les deux, et la fixture se régénère par `python3 tools/voices/round_texts_fixture.py`.

## Conséquences

- Le build distribué contient du code qui sait appeler ElevenLabs, mais pas de clé : sans clé sur la machine, il ne fait rien.
- L'outil en ligne de commande reste utile (voix de plusieurs semaines d'un coup, `--dry-run` pour le coût).
- Les règles que le parent aurait sur sa machine (hors `res://data/rules`) s'ajoutent par `RoundTexts.round_texts(week, rule_dirs)` ; le dossier n'existe pas encore.
