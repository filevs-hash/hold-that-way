extends Node
## One persistent director on each playing device. No AudioServer bus names
## or scene resources are required from the project that hosts the game.
signal subtitle(hero: int, line: String)

const Dialogue = preload("res://audio/dialogue.gd")
const AMBIENCE = ["city", "city", "wind", "wind", "sea", "city", "wind"]
const SURFACES = ["wood", "mud", "metal", "ice", "wood", "metal", ""]
const REDIRECT = {
	"door":"wood", "fence":"wood", "table":"wood", "chair":"wood",
	"crate":"wood", "break":"wood", "pipe":"water", "window":"glass",
	"bounce":"spring", "slide":"roll", "ready":"click", "stuck":"creak"
}
const SPEECH_ALIASES = {
	"jump":"run", "break":"hit", "glass":"hit", "wood":"hit", "pot":"hit",
	"metal":"hit", "water":"hit", "open":"stuck", "spring":"fall", "step":"",
	"piano":"hit", "idle":"wait", "lift":"grab", "release":"drop"
}
const COOLDOWN = {
	"step":0.12, "hit":0.19, "roll":0.48, "fall":0.38, "spin":0.75,
	"pant":3.8, "wood":0.16, "piano":0.1, "creak":1.3, "effort":0.55,
	"panic":1.7, "laugh":1.5, "grandpa":1.0, "glass":0.24, "water":0.39
}
const GAIN = {
	"step":0.195, "hit":0.55, "jump":0.29, "click":0.28, "grab":0.4,
	"throw":0.42, "special":0.4, "open":0.35, "roll":0.24, "spin":0.28,
	"creak":0.18, "pant":0.21, "effort":0.16, "panic":0.23, "grandpa":0.28,
	"laugh":0.25, "dog":0.32, "hen":0.2, "piano":0.55
}
const POLYPHONY = 10

var _score: AudioStreamPlayer
var _drums: AudioStreamPlayer
var _voice: AudioStreamPlayer
var _air: AudioStreamPlayer
var _weather: AudioStreamPlayer
var _effects: Array[AudioStreamPlayer] = []
var _levels := [0.65, 1.0, 0.6, 0.86]
var _mix_target := 0.0
var _drive := 0.0
var _duck := 1.0
var _drama := 0.0
var _region := -1
var _item := -1
var _heroes: Array = []
var _last_line := {}
var _next_ambient := 0.0
var _clip_end := 0.0
var _caption_left := 0.0
var _speaker := -1
var _quiet_until := 0.0
var _clock := 0.0
var _last_sound := {}
var _recent: Array[String] = []
var _random := RandomNumberGenerator.new()
var _cache := {}


func _ready() -> void:
	_random.randomize()
	_score = _player()
	_drums = _player()
	_air = _player()
	_weather = _player()
	_voice = _player()
	for i in POLYPHONY:
		_effects.append(_player())
	_score.stream = _clip("music")
	_drums.stream = _clip("music_rush")
	# Both layers have an identical 48-bar loop, so changing intensity never
	# restarts a melody. Start on the same audio mix block.
	AudioServer.lock()
	_score.play()
	_drums.play()
	AudioServer.unlock()
	scene(-1)


func _player() -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.volume_db = -80
	add_child(p)
	return p


func _clip(key: String) -> AudioStreamOggVorbis:
	if not _cache.has(key):
		var path := "res://audio/sounds/" + key + ".res"
		if not ResourceLoader.exists(path):
			return null
		_cache[key] = load(path)
	return _cache[key]


func _gain(player: AudioStreamPlayer, amount: float) -> void:
	player.volume_db = -80 if amount < 0.0001 else linear_to_db(amount)


func mix(music: float, voices: float, ambient: float, effects: float) -> void:
	_levels = [clampf(music, 0, 1), clampf(voices, 0, 1),
		clampf(ambient, 0, 1), clampf(effects, 0, 1)]
	if is_node_ready():
		_adjust()
		for p in _effects:
			if p.playing:
				_gain(p, p.get_meta("base", 0.0) * _levels[p.get_meta("channel", 3)])


func _adjust() -> void:
	var score_gain: float = _levels[0] * _duck * (0.22 if _drama > 0 else 1.0)
	_gain(_score, score_gain * (0.38 if _region < 0 else 0.255))
	_gain(_drums, score_gain * 0.29 * _drive)
	_gain(_air, _levels[2] * 0.23 * _duck)
	_gain(_weather, _levels[2] * 0.16 * _duck)
	_gain(_voice, _levels[1] * 0.88)


func scene(world: int, item: int = -1, heroes: Array = []) -> void:
	_item = item
	_heroes = heroes.duplicate()
	_last_line.clear()
	_region = clampi(world, -1, 6)
	_next_ambient = _clock + _random.randf_range(3.0, 8.0)
	_last_sound.clear()
	_mix_target = 0.0
	_drama = 0.0
	_quiet_until = 0.0
	_clear_caption()
	var place: String = "city" if _region < 0 else AMBIENCE[_region]
	_air.stream = _clip("amb_" + place)
	_air.play()
	_weather.stop()
	if _region == 4:
		_weather.stream = _clip("amb_rain")
		_weather.play()
	_adjust()


func intensity(amount: float) -> void:
	_mix_target = clampf(amount, 0, 1)


func _process(delta: float) -> void:
	_clock += delta
	_drama = maxf(0, _drama - delta)
	_drive = move_toward(_drive, _mix_target, delta * 1.45)
	var speaking: bool = _voice.playing and _levels[1] > 0
	_duck = move_toward(_duck, 0.34 if speaking else 1.0, delta * (6 if speaking else 1.7))
	_adjust()
	if _speaker >= 0:
		_caption_left -= delta
		if _voice.playing and _voice.get_playback_position() >= _clip_end:
			_voice.stop()
		if _caption_left <= 0 and not _voice.playing:
			_clear_caption()
	if _clock > _next_ambient:
		_next_ambient = _clock + _random.randf_range(10.0, 22.0)
		if _region == 1:
			sound("hen" if _random.randf() < 0.64 else "dog")
		elif _region < 1:
			sound("dog", 0.48)


func _clear_caption() -> void:
	_voice.stop()
	if _speaker >= 0:
		subtitle.emit(_speaker, "")
	_speaker = -1
	_caption_left = 0


func _relevant(line: Array) -> bool:
	var text: String = line[0]
	if "гардероб" in text:
		return _item == 2
	if "диван" in text:
		return _item in [0, 1]
	if "Бай Гунди" in text:
		return 0 in _heroes
	if "Асансьорът" in text or "входа" in text:
		return _region == 0
	return true


func say(hero: int, occasion: String, bonus: bool = false) -> void:
	if hero < 0 or hero >= Dialogue.LINES.size():
		return
	var tag: String = SPEECH_ALIASES.get(occasion, occasion)
	var lines: Dictionary = Dialogue.LINES[hero]
	if not lines.has(tag) or (tag == "bonus" and not bonus):
		return
	var priority := tag in ["win", "fail", "grandpa"]
	if _clock < _last_line.get(tag, -1.0):
		return
	if not priority and (_speaker >= 0 or _clock < _quiet_until):
		return
	if bonus and tag in ["start", "grab", "wait", "run"] and _random.randf() < 0.25:
		tag = "bonus"
	var pool: Array = lines[tag].filter(_relevant)
	if pool.is_empty():
		return
	_last_line[tag] = _clock + (18.0 if tag == "run" else 4.0)
	# Prefer never-recently-used lines, then the least recent line of this
	# particular character/event pair. Handles repeated collisions gracefully.
	var first := _random.randi_range(0, pool.size() - 1)
	var index := first
	for i in pool.size():
		var candidate: int = (first + i) % pool.size()
		if _recent.find(pool[candidate][0]) < _recent.find(pool[index][0]):
			index = candidate
		if not _recent.has(pool[index][0]):
			break
	var line: Array = pool[index]
	_recent.erase(line[0])
	_recent.append(line[0])
	if _recent.size() > 32:
		_recent.pop_front()
	_clear_caption()
	_speaker = hero
	_caption_left = maxf(1.7, line[2] + 0.25)
	_quiet_until = _clock + _caption_left + (2.9 if tag == "run" else 1.4)
	_clip_end = line[1] + line[2] + 0.065
	if _levels[1] > 0:
		_voice.stream = _clip("voice%d" % hero)
		_voice.play(line[1])
	subtitle.emit(hero, line[0])


func sound(kind: String, intensity: float = 1.0) -> void:
	var tag: String = REDIRECT.get(kind, kind)
	if tag == "run":
		_play("pant", intensity)
		tag = "step"
	if tag.begins_with("step_"):
		_play("step", intensity, tag)
	elif tag == "step":
		var surface: String = "" if _region < 0 else SURFACES[_region]
		_play("step", intensity, "step_" + surface if surface else "step")
	else:
		_play(tag, intensity)
	match tag:
		"grab":
			_play("effort", intensity)
		"drop", "open":
			_play("creak", intensity)
		"fall", "fail":
			_play("panic", intensity)
		"win":
			_play("laugh", intensity)
		"replay":
			_drama = 2.4


func _play(tag: String, strength: float, sample: String = "") -> void:
	if strength <= 0 or _clock < _last_sound.get(tag, -1.0):
		return
	var channel := 2 if tag in ["dog", "hen"] else 3
	if _levels[channel] < 0.001:
		return
	var stream := _clip(sample if sample else tag)
	if not stream or stream.loop:
		return
	_last_sound[tag] = _clock + COOLDOWN.get(tag, 0.07)
	var target: AudioStreamPlayer = _effects[0]
	for p in _effects:
		if not p.playing:
			target = p
			break
		if p.volume_db < target.volume_db:
			target = p
	target.stream = stream
	target.pitch_scale = _random.randf_range(0.94, 1.065)
	if tag == "piano":
		target.pitch_scale = pow(2.0, _random.randi_range(-5, 6) / 12.0)
	if tag in ["win", "fail", "replay"]:
		target.pitch_scale = 1.0
	var base: float = GAIN.get(tag, 0.52) * clampf(strength, 0.05, 1.0)
	target.set_meta("base", base)
	target.set_meta("channel", channel)
	_gain(target, base * _levels[channel])
	target.play()
