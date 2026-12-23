class_name SHSfxManager
extends Node

## Gestor de sonido opcional. Sintetiza tonos cortos (AudioStreamWAV) en codigo
## para no depender de assets de audio; si esta desactivado o no hay dispositivo
## de audio, play() es un no-op seguro. El cofre / level-up / cristales lo usan.

@export var enabled: bool = true
@export var volume_db: float = -8.0

var _players: Array[AudioStreamPlayer] = []
var _streams: Dictionary = {}


func _ready() -> void:
	_streams["chest_open"] = _chime([880.0, 1320.0, 1760.0], 0.5)
	_streams["level_up"] = _chime([523.0, 659.0, 784.0, 1046.0], 0.6)
	_streams["crystal"] = _chime([1568.0, 2093.0], 0.18)
	_streams["chest_spawn"] = _chime([660.0, 990.0], 0.35)
	for i: int in 6:
		var p := AudioStreamPlayer.new()
		p.volume_db = volume_db
		add_child(p)
		_players.append(p)


func play(name: String) -> void:
	if not enabled or not _streams.has(name):
		return
	for p: AudioStreamPlayer in _players:
		if not p.playing:
			p.stream = _streams[name]
			p.play()
			return


## Suma de senos amortiguados -> WAV 16-bit mono 22050 Hz.
func _chime(freqs: Array, dur: float) -> AudioStreamWAV:
	var rate := 22050
	var n := int(rate * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i: int in n:
		var t := float(i) / rate
		var env := exp(-3.5 * t / dur)
		var v := 0.0
		for f: float in freqs:
			v += sin(TAU * f * t) / float(freqs.size())
		var s := int(clampf(v * env, -1.0, 1.0) * 32000.0)
		data[i * 2] = s & 0xFF
		data[i * 2 + 1] = (s >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.data = data
	return wav