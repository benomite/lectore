# Direction artistique

Décisions au 15/12/2026. Moodboard et charte : https://claude.ai/artifact/RfGVXswHDcJ8CosSSSE51W

## Choix

- **Carnet aquarelle** (piste C). Référence n°1 : *Dordogne*. Aussi : *Season: A Letter to the Future*, *Child of Light*.
- Monde peint à l'aquarelle (papier visible, bords mouillés, pinceau visible).
- **Les mots restent nets**, sur étiquettes blanches, jamais affectés par le filtre peinture.
- Caméra plutôt guidée (plans cadrés), adaptée au rendu peint et à un enfant qui découvre la manette.

## Palette

### Peintures (le monde)

| Nom | Hex |
|---|---|
| Papier | `#F7F0E1` |
| Ocre soleil | `#E9B96E` |
| Vert tilleul | `#A7C47A` |
| Bleu rivière | `#7FA7C9` |
| Terracotta | `#D9826B` |
| Sépia | `#4A3B32` |

### Réservé au jeu (jamais dans les peintures)

| Usage | Hex |
|---|---|
| Étiquettes (fond des mots) | `#FFFFFF` |
| Texte | `#2E2520` |
| Syllabe A (alternance) | `#2E6B3A` (vert) |
| Syllabe B (alternance) | `#A4492F` (rouille) |

Ces couleurs sont réservées pour que les mots ressortent toujours du décor. Elles sont définies une seule fois dans le thème Godot (`ui/theme/lectore_theme.tres`) et dans `scripts/core/palette.gd`.

## Les 5 piliers

1. Le papier se voit (grain + blancs réservés).
2. Bords mouillés, aucun dégradé lisse.
3. Pinceau visible, détail seulement au point d'intérêt.
4. Ombres bleu-violet, soleil chaud de fin d'après-midi venant de la gauche.
5. Encre sépia légère, jamais de contour épais.

## Les mots

- Police : lisible pour un lecteur débutant, lettres bien distinctes (b/d/p/q, I/l). Candidate : **Andika** (SIL, licence OFL, conçue pour l'apprentissage de la lecture). Choix final et question de la cursive : voir [09](09-questions-ouvertes.md).
- Taille minimale à l'écran : équivalent 32 px en 1080p pour un mot à lire, 28 px pour une phrase.
- Étiquette blanche aux coins légèrement arrondis, ombre portée douce, jamais transparente.
- **Syllabes colorées** (aide activable par mot) : alternance vert `#2E6B3A` / rouille `#A4492F`, lettres muettes éventuellement grisées (à tester).
- Un mot visé par `read_aloud` est mis en évidence (soulignement ou léger agrandissement) pendant la lecture, syllabe par syllabe si l'audio le permet.

## Rendu dans Godot (principe)

Le rendu technique est détaillé dans [04](04-architecture-godot.md#rendu-aquarelle). En résumé :

- Géométrie 3D simple, textures peintes (images générées), éclairage stylisé (pas de PBR réaliste).
- Effet aquarelle en post-traitement **du seul monde 3D** (grain papier, bords mouillés, quantification douce de la palette).
- Tous les textes sont dessinés **après** et **par-dessus** ce post-traitement.

## Génération des images

Pipeline complet (Gemini, style `@lectore`, prompt maître, post-traitement, validation) : [07](07-pipeline-assets-voix.md#images).

### Check-list de validation (un seul « non » = on refait)

- Grain papier visible ?
- ≤ 6 couleurs de la palette ?
- Lumière gauche, chaude, ombres bleu-violet ?
- Bords qui bavent ?
- Aucun texte ?
- Même artiste que les ancres ?
- Zone calme pour un mot (décors) ?

## Steam

Contenu généré par IA visible par le joueur → à déclarer (formulaire de divulgation IA de Steam). Le code écrit avec Claude n'est pas concerné.
