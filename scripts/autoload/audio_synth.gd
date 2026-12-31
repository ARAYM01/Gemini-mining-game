extends Node

var muted: bool = false
var _player: AudioStreamPlayer

func _ready() -> void:
	_player = AudioStreamPlayer.new()
	_player.bus = "Master"
	add_child(_player)

func set_muted(value: bool) -> void:
	muted = value
	AudioServer.set_bus_mute(0, muted)

func toggle_mute() -> bool:
	set_muted(not muted)
	return muted

func play_tone(freq: float, duration: float, volume_db: float = -8.0, wave: int = 0) -> void:
	if muted:
		return
	var sample_rate := 22050
	var count := max(1, int(sample_rate * duration))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_8_BITS
	stream.mix_rate = sample_rate
	stream.stereo = false

	var data := PackedByteArray()
	data.resize(count)
	for i in range(count):
		var t := float(i) / float(sample_rate)
		var env := 1.0 - (float(i) / float(count))
		var s := 0.0
		match wave:
			0:
				s = sin(TAU * freq * t)
			1:
				s = 1.0 if sin(TAU * freq * t) >= 0.0 else -1.0
			_:
				s = randf_range(-1.0, 1.0)
		var v := clampi(int((s * env * 0.45 + 0.5) * 255.0), 0, 255)
		data[i] = v

	stream.data = data
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = volume_db
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)

func play_hit() -> void:
	play_tone(140.0 + randf() * 35.0, 0.07, -10.0, 2)

func play_break(rare: bool = false) -> void:
	play_tone(240.0 if rare else 180.0, 0.14, -6.0, 0)
	if rare:
		play_tone(580.0, 0.22, -7.0, 0)

func play_pickup() -> void:
	play_tone(640.0, 0.08, -11.0, 0)

func play_sell() -> void:
	play_tone(520.0, 0.09, -8.0, 0)
	play_tone(780.0, 0.14, -8.0, 0)

func play_upgrade() -> void:
	play_tone(440.0, 0.08, -7.0, 0)
	play_tone(660.0, 0.08, -7.0, 0)
	play_tone(880.0, 0.16, -7.0, 0)
