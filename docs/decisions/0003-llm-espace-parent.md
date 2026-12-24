# ADR 0003 : LLM dans l'espace parent seulement

- Statut : **acceptée** (#141, épic #133).

## Contexte

Le parent construit la semaine (≈ 10 mots) par une courte conversation avec un LLM. Quelques requêtes par semaine, par un seul adulte.

## Décision

1. **Jamais pendant une tournée** : `LlmClient` n'est appelé que depuis l'espace parent. L'enfant ne déclenche aucune requête ; le jeu marche sans réseau ni clé.
2. **Aucun secret dans le dépôt ni dans le build** (invariant 7) : fournisseur, modèle, endpoint et nom de la variable de clé sont dans `~/.config/lectore/llm.json` (ou le chemin de `LECTORE_LLM_SETTINGS`) ; la clé est dans la variable d'environnement nommée par `api_key_env`, ou dans `~/.config/lectore/llm.key`. `*.key` est ignoré par git et exclu des exports.
3. **Deux adaptateurs** (Anthropic Messages, par défaut ; chat-completions compatible OpenAI) et un `mock` (réponses prêtes, sans clé). Changer de fournisseur = éditer le fichier de réglages.
4. Simple : pas de file d'attente, pas de limitation de débit, pas de streaming.

## Code

`scripts/learning/llm_config.gd` (pur : réglages, forme des requêtes, lecture des réponses) et `scripts/core/llm_client.gd` (envoi HTTP). Format du fichier : [docs/07](../07-pipeline-assets-voix.md).
