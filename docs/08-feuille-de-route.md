# Feuille de route

Chaque tâche est autonome, a un identifiant, ses dépendances et des critères d'acceptation vérifiables. Chaque tâche devient une issue GitHub, prise par la cuisine Brigade : une issue = une branche = une PR (voir [CLAUDE.md](../CLAUDE.md)).

Légende : 🤖 faisable par un agent seul · 👤 demande Benoît (génération d'images, clé API, playtest, choix).

## Jalon P0 : socle technique

| ID | Tâche | Dépend de | Qui |
|---|---|---|---|
| P0-01 | Projet Godot vide | – | 🤖 |
| P0-02 | Tests et CI | P0-01 | 🤖 |
| P0-03 | Spike rendu aquarelle + textes nets | P0-01 | 🤖 + 👤 (2 aquarelles de test) |
| P0-04 | Spike voix ElevenLabs + cache | P0-01 | 🤖 + 👤 (clé, choix de voix) |

### P0-01 Projet Godot vide
- `project.godot` en Godot 4.8.x, Forward+, 1920×1080, arborescence de [04](04-architecture-godot.md#arborescence-cible), autoloads vides déclarés, InputMap de [01](01-game-design.md#contrôles).
- `.gitignore` Godot + `*.key`, `.env`, `assets/_inbox/`.
- **Acceptation** : le projet s'ouvre sans erreur ni avertissement, une scène `Main` lance un écran vide ; `godot --headless --quit` passe.

### P0-02 Tests et CI
- GUT installé dans `addons/gut/`, un test exemple.
- Schémas JSON dans `data/schemas/` pour liste hebdo, règle, contexte ; script de validation.
- GitHub Actions : import headless, tests GUT, validation JSON.
- **Acceptation** : la CI est verte sur la PR ; un JSON invalide la fait échouer.

### P0-03 Spike rendu aquarelle
- Scène de test : sol, une maison, le bureau de poste en géométrie simple, textures peintes, ombres bleu-violet, post-traitement aquarelle sur la 3D seulement.
- Un `WorldText` (« Boulangerie ») et un `WordLabel` UI par-dessus.
- **Acceptation** : capture comparée aux ancres DA ; les textes sont pixel-nets (aucun grain) ; 60 i/s sur la machine cible ; ADR 0002 « rendu aquarelle » rédigé avec la méthode retenue.

### P0-04 Spike voix
- Autoload `Speech` : `speak(text)`, lecture depuis cache, secours `DisplayServer.tts_speak`.
- `tools/voices/generate_week.py` : lit une liste hebdo JSON, génère les mots manquants via ElevenLabs, remplit le cache et l'index.
- **Acceptation** : un mot généré une fois n'est jamais régénéré (vérifié par `--dry-run`) ; sans clé, le jeu parle quand même (TTS système) ; aucune clé dans le dépôt ni les logs.

## Jalon P1 : prototype « une tournée »

But : une seule tournée jouable de bout en bout, sans finition, pour répondre à une question : **l'enfant a-t-il envie d'en refaire une ?**

| ID | Tâche | Dépend de | Qui |
|---|---|---|---|
| P1-01 | Données : liste hebdo (import texte + JSON) et `WordBank` | P0-02 | 🤖 |
| P1-02 | Découpage syllabique automatique | P0-02 | 🤖 |
| P1-03 | `WordLabel` / `WorldText` + action `read_aloud` | P0-03, P0-04 | 🤖 |
| P1-04 | Village de test : bureau de poste + 3 maisons, `CameraZone` | P0-03 | 🤖 |
| P1-05 | Facteur à pied, contrôle manette | P1-04 | 🤖 |
| P1-06 | Base `Exercise`, request/result, registre | P0-02 | 🤖 |
| P1-07 | Gabarit `find_address` | P1-03, P1-06 | 🤖 |
| P1-08 | Gabarit `fix_label` | P1-02, P1-03, P1-06 | 🤖 |
| P1-09 | Gabarit `parcel_count` (+ règle `pluriel_s_x`) | P1-03, P1-06 | 🤖 |
| P1-10 | `Progress` + `SessionPlanner` (version simple) | P1-01, P1-06 | 🤖 |
| P1-11 | `SessionDirector` : tri → 3 livraisons → retour | P1-05, P1-07…P1-10 | 🤖 |
| P1-12 | Sauvegarde + historique des tournées | P1-10 | 🤖 |
| P1-13 | Export Mac et Windows | P1-11 | 🤖 |
| P1-14 | Playtest avec l'enfant | P1-13 | 👤 |

### Critères d'acceptation clés

- **P1-01** : `import.txt` de [05](05-donnees.md#saisie-rapide-texte) converti en JSON valide ; ids stables ; tests GUT.
- **P1-02** : ≥ 95 % de bonnes coupes sur un jeu de 200 mots de CE2 en fixture (`tests/fixtures/syllables_ce2.json`) ; la concaténation redonne toujours le mot.
- **P1-03** : tout `WordLabel` et `WorldText` est lisible par `read_aloud` ; textes jamais affectés par le post-traitement ; syllabes colorées activables.
- **P1-05** : stick + `interact` + `read_aloud` suffisent pour tout le prototype.
- **P1-07 à P1-09** : chaque gabarit respecte le [contrat](02-moteur-exercices.md#contrat-dun-gabarit) : consignes lues, erreur non punitive (réaction, réécoute, indice, réessai, réponse montrée au bout de 3 essais), résultats renvoyés.
- **P1-10** : un plan de tournée est déterministe pour une graine donnée ; pas deux fois le même gabarit ; tests GUT.
- **P1-11** : une tournée complète en 10 à 15 min avec la vraie liste de la semaine, sans blocage possible.
- **P1-13** : builds lancés sur un Mac et un PC, manette reconnue.
- **P1-14** : compte rendu : ce qui l'amuse, ce qui le bloque, ce qu'il fait quand personne ne lui dit quoi faire. Décisions reportées dans la doc.

## Jalon P2 : après le playtest (à préciser)

Pistes, à reprioriser selon le playtest :

- Espace parent ([06](06-espace-parent.md)) : saisie, vérification, suivi.
- Gabarits restants, `tricky_part` et `letter_stamps` en priorité (écriture sans corvée).
- Rythme de la semaine complet (tournées 1-2-3, grande livraison, `typewriter`).
- Habitants et contextes de mission (objectif ~30 contextes, ~12 habitants).
- Jeu libre : carte à compléter, cartes postales cachées à devinette, vélo.
- Production des aquarelles définitives.
- Chapitres mensuels.
