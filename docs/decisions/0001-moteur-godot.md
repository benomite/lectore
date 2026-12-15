# ADR 0001 : Moteur Godot 4

- Statut : **acceptée** (15/12/2026, validée par Benoît)

## Contexte

Jeu 3D stylisé (village aquarelle), PC et Mac, Steam, développé par des agents IA sous la direction de Benoît. Besoin d'un projet lisible et modifiable en texte.

## Décision

Godot 4 (4.8.x au démarrage), GDScript typé.

## Raisons

- Scènes (`.tscn`) et scripts en **texte**, lisibles et modifiables proprement par un agent.
- Gratuit, licence MIT, aucune redevance.
- 3D suffisante pour un petit village peint ; éditeur léger.
- Export PC, Mac, Linux, publication Steam éprouvée.

## Alternatives écartées

| Moteur | Pourquoi pas |
|---|---|
| Unity 6 | Projet plus opaque pour un agent, plus lourd ; préférable seulement si une sortie Switch devient un vrai objectif |
| Unreal 5 | Taillé pour les grosses équipes et le photoréalisme ; C++ et Blueprints |
| Bevy, Defold, Stride, O3DE, Three.js | Trop jeunes, centrés 2D ou sans chaîne Steam éprouvée |

## Conséquences

- Switch : pas de support officiel, possible via un prestataire (W4 Games) ; il faut de toute façon être accepté par Nintendo.
- Moins d'assets prêts à l'emploi que Unity : le rendu aquarelle est à construire (spike P0-03).
