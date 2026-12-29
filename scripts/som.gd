class_name Som
extends RefCounted
## Atalhos de audio. Sons 3D passam pelo canal "Corredor", com eco.

static func prepara() -> void:
	if AudioServer.get_bus_index("Corredor") >= 0: return
	AudioServer.add_bus(); var i := AudioServer.bus_count - 1
	AudioServer.set_bus_name(i, "Corredor"); AudioServer.set_bus_send(i, "Master")
	var r := AudioEffectReverb.new(); r.room_size = .75; r.damping = .55; r.wet = .28; r.dry = .9; r.hipass = .1
	AudioServer.add_bus_effect(i, r)

static func fluxo(nome: String, laco := false) -> AudioStream:
	var s: AudioStreamWAV = load("res://assets/sfx/%s.wav" % nome)
	if laco and s.loop_mode == AudioStreamWAV.LOOP_DISABLED:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD; s.loop_begin = 0; s.loop_end = int(s.get_length() * s.mix_rate)
	return s

static func toca(pai: Node, nome: String, db := 0.0, tom := 1.0) -> void:
	var p := AudioStreamPlayer.new(); p.stream = fluxo(nome); p.volume_db = db; p.pitch_scale = tom
	pai.add_child(p); p.finished.connect(p.queue_free); p.play()

static func toca3d(pai: Node, onde: Vector3, nome: String, db := 0.0, tom := 1.0, alcance := 30.0) -> void:
	var p := AudioStreamPlayer3D.new(); p.stream = fluxo(nome); p.volume_db = db; p.pitch_scale = tom; p.max_distance = alcance; p.unit_size = 4; p.bus = "Corredor"
	pai.add_child(p); p.global_position = onde; p.finished.connect(p.queue_free); p.play()

static func laco3d(pai: Node3D, nome: String, db := 0.0, tom := 1.0, alcance := 22.0) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new(); p.stream = fluxo(nome, true); p.volume_db = db; p.pitch_scale = tom; p.max_distance = alcance; p.unit_size = 3; p.bus = "Corredor"
	pai.add_child(p); p.play(randf() * p.stream.get_length()); return p
