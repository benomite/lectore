# Questions ouvertes

Ce qui n'est pas tranché. Une tâche qui bute sur une de ces questions prend l'hypothèse indiquée et le signale dans sa PR.

| # | Question | Hypothèse de travail | Quand trancher |
|---|---|---|---|
| 1 | **Le facteur** : garçon, fille, ou au choix du joueur ? Son nom ? | Modèle neutre provisoire, nom en donnée (`data/characters/player.json`) | Avant la production des personnages |
| 2 | **Le programme exact de l'année** : à confirmer avec le cahier de leçons ou l'enseignante. | Catalogue calé sur le [programme officiel](https://www.education.gouv.fr/de-nouveaux-programmes-de-francais-et-de-mathematiques-pour-les-eleves-de-la-maternelle-au-ce2-462321) en vigueur depuis la rentrée 2025 | Avant P2 (catalogue de règles complet) |
| 3 | **Le clavier physique** pour la grande livraison | Clavier virtuel uniquement | Après le prototype |
| 4 | **Le plafond du temps libre** : minutes, ou « le facteur rentre quand le soleil se couche » ? | Illimité, réglage prévu mais désactivé | Plus tard |
| 5 | **Police et cursive** : Andika ? Une option en écriture cursive (comme à l'école) ? | Andika, script | Spike rendu P0-03 / avis de l'enseignante |
| 6 | **Convention de découpage syllabique** (e muet final, doubles consonnes) | Convention scolaire écrite (« mai-son », « bal-lon »), suivie par `scripts/learning/syllabifier.gd` (P1-02, règles en tête du fichier). Choix pris : « ille » coupé entre les deux l (« fil-le », certaines méthodes de CP écrivent « fi-lle ») ; i + voyelle reste une syllabe (« a-vion », « pi-tié »). Écarts connus, laissés au parent : diérèse après une seule consonne (« li-on », « vi-o-lon », « pi-a-no » sortent « lion », « vio-lon », « pia-no »), « pa-ys » sort « pays », « cli-ent » sort « client » (lu comme la terminaison verbale de « crient ») | À vérifier sur le cahier de l'enfant |

Questions tranchées : le format des tâches, **issues GitHub** de la cuisine Brigade, [docs/08](08-feuille-de-route.md) gardant la vue des jalons (15/12/2026) ; le moteur, **Godot** (validé le 15/12/2026, [ADR 0001](decisions/0001-moteur-godot.md)).
