class_name Chime
extends RefCounted
## Le petit carillon joyeux du tampon (docs/01 « Le retour »). Synthétisé ici : une montée de
## trois notes douces (do, mi, sol), sans fichier audio ni aucune note grave ou sèche.

const RATE: int = 22050
const NOTES_HZ: Array[float] = [523.25, 659.25, 783.99]
const NOTE_S: float = 0.16
const TAIL_S: float = 0.35


## Le son, en mono 16 bits.
static func make() -> AudioStreamWAV:
	var total: int = int((NOTE_S * (NOTES_HZ.size() - 1) + TAIL_S) * RATE)
	var samples := PackedByteArray()
	samples.resize(total * 2)
	for i: int in total:
		var t: float = float(i) / RATE
		var value: float = 0.0
		for n: int in NOTES_HZ.size():
			var local: float = t - n * NOTE_S
			if local < 0.0:
				continue
			# Attaque très courte, puis une décroissance douce : jamais de claquement.
			var envelope: float = minf(local / 0.01, 1.0) * exp(-local * 6.0)
			value += sin(TAU * NOTES_HZ[n] * local) * envelope * 0.3
		samples.encode_s16(i * 2, int(clampf(value, -1.0, 1.0) * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.stereo = false
	stream.data = samples
	return stream
