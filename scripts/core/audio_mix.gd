class_name AudioMix
extends RefCounted
## Le mixage du village, en logique pure (testée sans nœuds) : volumes réglés par le parent,
## baisse automatique de la musique pendant la lecture à voix haute, rivière selon la distance.

## Volumes par défaut (0 à 1) : musique discrète, effets présents.
const DEFAULT_MUSIC: float = 0.6
const DEFAULT_SFX: float = 0.9
## Pendant qu'un texte est lu, musique et ambiances tombent à ce niveau (fraction du réglage).
const DUCK_LEVEL: float = 0.25
## Durée de la baisse, et du retour, en secondes : doux, jamais brusque.
const DUCK_SECONDS: float = 0.4
## Les ambiances sont plus discrètes que les effets, au même réglage.
const AMBIENCE_LEVEL: float = 0.5
## Dessous, le volume est coupé net (silence complet).
const MUTE_DB: float = -80.0

## Le réglage de la carte de pause : un seul volume de 0 à `LEVELS` crans, appliqué aux effets ;
## la musique le suit dans la même proportion que ses valeurs par défaut.
const LEVELS: int = 5

## La rivière coule du nord au sud, à l'est de la place : x de son lit, et distance à laquelle on ne
## l'entend plus.
const RIVER_X: float = 38.0
const RIVER_REACH: float = 14.0


## Un réglage de volume valide : un nombre entre 0 et 1, le défaut sinon.
static func sanitize(value: Variant, fallback: float) -> float:
	if value is float or value is int:
		var v: float = float(value)
		if is_finite(v):
			return clampf(v, 0.0, 1.0)
	return fallback


## Le volume d'un bus en décibels pour un réglage (0 à 1) et un facteur de baisse (0 à 1).
static func bus_db(volume: float, factor: float = 1.0) -> float:
	var linear: float = clampf(volume, 0.0, 1.0) * clampf(factor, 0.0, 1.0)
	return MUTE_DB if linear <= 0.001 else maxf(MUTE_DB, linear_to_db(linear))


## Le facteur de baisse visé : tout bas pendant la lecture, plein sinon.
static func duck_target(speaking: bool) -> float:
	return DUCK_LEVEL if speaking else 1.0


## Un pas du facteur de baisse vers sa cible, en `delta` secondes.
static func duck_step(current: float, speaking: bool, delta: float) -> float:
	var span: float = 1.0 - DUCK_LEVEL
	return move_toward(current, duck_target(speaking), span * delta / DUCK_SECONDS)


## L'intensité de la rivière (0 à 1) à une position : pleine au bord de l'eau, muette loin.
static func river_gain(position: Vector3) -> float:
	return clampf(1.0 - absf(position.x - RIVER_X) / RIVER_REACH, 0.0, 1.0)


## Le cran (0 à `LEVELS`) le plus proche d'un volume d'effets.
static func level_of(sfx_volume: float) -> int:
	return clampi(roundi(clampf(sfx_volume, 0.0, 1.0) * LEVELS), 0, LEVELS)


## Le volume des effets d'un cran.
static func sfx_for_level(level: int) -> float:
	return float(clampi(level, 0, LEVELS)) / LEVELS


## Le volume de la musique d'un cran : celui des effets, dans la proportion des valeurs par défaut.
static func music_for_level(level: int) -> float:
	return sfx_for_level(level) * DEFAULT_MUSIC / DEFAULT_SFX
