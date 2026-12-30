class_name Palette
extends RefCounted
## Couleurs réservées au jeu (docs/03) : jamais dans les peintures, toujours sur les mots.

const LABEL_BG: Color = Color("#FFFBF0")
const SIGN_PAINT: Color = Color("#F5E8CC")
const TEXT: Color = Color("#241C17")
const SYLLABLE_A: Color = Color("#2E6B3A")
const SYLLABLE_B: Color = Color("#A4492F")

## Peintures (le monde).
const PAPER: Color = Color("#F7F0E1")
const OCHRE: Color = Color("#E9B96E")
const LINDEN: Color = Color("#A7C47A")
const RIVER_BLUE: Color = Color("#7FA7C9")
const TERRACOTTA: Color = Color("#D9826B")
const SEPIA: Color = Color("#4A3B32")
const ARROW_YELLOW: Color = Color("#F2C230")

## Opacité du voile papier derrière un exercice sans cadre de lieu : le lieu reste visible et coloré.
const EXERCISE_VEIL_ALPHA: float = 0.3
