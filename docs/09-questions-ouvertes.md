# Questions ouvertes

Ce qui n'est pas tranché. Une tâche qui bute sur une de ces questions prend l'hypothèse indiquée et le signale dans sa PR.

| # | Question | Hypothèse de travail | Quand trancher |
|---|---|---|---|
| 1 | **Le facteur** : garçon, fille, ou au choix du joueur ? Son nom ? | Modèle neutre provisoire, nom en donnée (`data/characters/player.json`) | Avant la production des personnages |
| 2 | **Le programme exact de l'année** : à confirmer avec le cahier de leçons ou l'enseignante. | Catalogue calé sur le [programme officiel](https://www.education.gouv.fr/de-nouveaux-programmes-de-francais-et-de-mathematiques-pour-les-eleves-de-la-maternelle-au-ce2-462321) en vigueur depuis la rentrée 2025 | Avant P2 (catalogue de règles complet) |
| 3 | **Le clavier physique** pour la grande livraison | Clavier virtuel uniquement | Après le prototype |
| 4 | **Le plafond du temps libre** : minutes, ou « le facteur rentre quand le soleil se couche » ? | Illimité, réglage prévu mais désactivé | Plus tard |
| 5 | **Police et cursive** : Andika ? Une option en écriture cursive (comme à l'école) ? | Andika, script | Spike rendu P0-03 / avis de l'enseignante |
| 6 | **Convention de découpage syllabique** (e muet final, doubles consonnes) | Convention scolaire écrite (« mai-son », « bal-lon ») | À vérifier sur le cahier de l'enfant |
| 7 | **Outil de développement « brigade »** : la doc et le découpage des tâches doivent-ils suivre un format particulier ? | Tâches au format de [08](08-feuille-de-route.md) | Dès que possible |

Question tranchée : le moteur, **Godot** (validé le 15/12/2026, [ADR 0001](decisions/0001-moteur-godot.md)).
