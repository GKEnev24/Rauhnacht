extends Node
## Autoload: music with crossfades, looping ambience layers and one-shot effects.

const PATH := "res://assets/audio/%s.ogg"

var _cache := {}
var _music: AudioStreamPlayer
var _music_name := ""
var _loops := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for b: String in ["Music", "Sfx", "World", "Voice", "Wind"]:
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, b)
		AudioServer.set_bus_send(i, "Sfx" if b in ["World", "Wind"] else "Master")
	var rev := AudioEffectReverb.new()
	rev.room_size = 0.55
	rev.wet = 0.10
	rev.damping = 0.6
	AudioServer.add_bus_effect(AudioServer.get_bus_index("World"), rev)
	Game.settings_changed.connect(apply_volumes)
	apply_volumes()


func apply_volumes() -> void:
	for pair: Array in [["Master", "master"], ["Music", "music"], ["Sfx", "sfx"], ["Voice", "voice"], ["Wind", "wind"]]:
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index(pair[0]), linear_to_db(maxf(Game.settings[pair[1]], 0.0001)))


func stream(name: String, loop := false) -> AudioStream:
	if not _cache.has(name):
		if not ResourceLoader.exists(PATH % name):
			push_warning("no sound: " + name)
			return AudioStreamGenerator.new()
		var s: AudioStreamOggVorbis = load(PATH % name)
		s.loop = loop
		_cache[name] = s
	return _cache[name]


func music(name: String, fade := 2.5, volume := -5.0) -> void:
	if name == _music_name:
		return
	_music_name = name
	if _music:
		var old := _music
		var t := create_tween()
		t.tween_property(old, "volume_db", -50.0, fade)
		t.tween_callback(old.queue_free)
		_music = null
	if name == "":
		return
	_music = AudioStreamPlayer.new()
	_music.stream = stream(name, true)
	_music.bus = "Music"
	_music.volume_db = -40.0
	add_child(_music)
	_music.play()
	create_tween().tween_property(_music, "volume_db", volume, fade).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)


## A looping layer (wind, blizzard) whose level can be driven continuously. 0 is silent.
func layer(name: String, level: float) -> void:
	if not _loops.has(name):
		var p := AudioStreamPlayer.new()
		p.stream = stream(name, true)
		p.bus = "Wind"
		p.volume_db = -60.0
		add_child(p)
		p.play()
		_loops[name] = p
	_loops[name].volume_db = linear_to_db(maxf(level, 0.001))


func play(name: String, volume := 0.0, pitch := 1.0) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = stream(name)
	p.bus = "Sfx"
	p.volume_db = volume
	p.pitch_scale = pitch
	p.finished.connect(p.queue_free)
	add_child(p)
	p.play()


func play_at(name: String, where: Node3D, volume := 0.0, pitch := 1.0, reach := 30.0) -> void:
	var p := emitter(name, volume, reach, false)
	p.pitch_scale = pitch
	p.finished.connect(p.queue_free)
	where.get_tree().current_scene.add_child(p)
	p.global_position = where.global_position
	p.play()


func emitter(name: String, volume: float, reach: float, loop := true) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = stream(name, loop)
	p.bus = "World"
	p.volume_db = volume
	p.max_distance = reach
	p.unit_size = reach * 0.18
	p.autoplay = loop
	return p
