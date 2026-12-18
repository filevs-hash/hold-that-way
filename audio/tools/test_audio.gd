extends SceneTree

const Director = preload("res://audio/director.gd")
const Lines = preload("res://audio/dialogue.gd").LINES

var captions := []
var failures := []
var capture := AudioEffectCapture.new()


func _initialize() -> void:
	run.call_deferred()


func _check(condition: bool, label: String) -> void:
	if not condition:
		failures.append(label)
		printerr("FAIL ", label)


func _peak() -> float:
	var peak := 0.0
	for frame in capture.get_buffer(capture.get_frames_available()):
		peak = maxf(peak, absf(frame.x))
	return peak


func _decode(bank: AudioStream, start: float, length: float) -> float:
	var playback := bank.instantiate_playback()
	playback.start(start)
	var frames := playback.mix_audio(1.0, roundi(length * AudioServer.get_mix_rate()))
	playback.stop()
	var peak := 0.0
	for i in range(0, frames.size(), 11):
		peak = maxf(peak, absf(frames[i].x))
	return peak


func run() -> void:
	capture.buffer_length = 1.0
	AudioServer.add_bus_effect(0, capture)
	var d := Director.new()
	root.add_child(d)
	d.subtitle.connect(func(hero: int, line: String): captions.append([hero, line]))
	var unique := {}
	for hero in 4:
		var bank := d._clip("voice%d" % hero)
		_check(bank != null and not bank.loop, "voice bank %d" % hero)
		var prev := -0.5
		for event in Lines[hero]:
			for line in Lines[hero][event]:
				_check(line[1] >= prev + 0.45, line[0] + " needs safe gap")
				_check(line[2] > 0.25, line[0] + " too short")
				prev = line[1] + line[2]
				_check(prev < bank.get_length(), line[0] + " past end")
				_check(not unique.has(line[0]), line[0] + " duplicate")
				_check(_decode(bank, line[1], line[2]) > .1, line[0] + " silent")
				_check(_decode(bank, prev + .17, .15) < .02, line[0] + " unsafe cut")
				unique[line[0]] = true
	_check(unique.size() >= 150, "not enough voice lines")
	var loaded := 0
	for fname in DirAccess.get_files_at("res://audio/sounds/"):
		if not fname.ends_with(".res"):
			continue
		var resource := d._clip(fname.get_basename())
		_check(resource and resource.get_length() > 0.06, fname)
		_check(_decode(resource, 0, minf(1, resource.get_length())) > .01, fname + " silent")
		loaded += 1
	_check(loaded >= 44, "incomplete pack")
	_check(d._score.stream.loop and d._drums.stream.loop, "music looping")
	_check(is_equal_approx(d._score.stream.get_length(), d._drums.stream.get_length()), "layer duration")
	for world in range(-1, 7):
		d.scene(world)
		_check(d._air.stream.loop, "ambient loop")
		_check(d._weather.playing == (world == 4), "rain")
		if world >= 0 and world < 6:
			_check(d._clip("step_" + d.SURFACES[world]) != null, "step")
		d.sound("run")
		d.intensity(1)
	print("audio: ", loaded, " clips, ", unique.size(), " unique voice lines")
	await create_timer(.48).timeout
	var peak := _peak()
	print("audio: music and steps peak ", peak)
	_check(peak > 0.01 and peak < 0.99, "music and steps mix")
	_check(d._drive > .3, "adaptive music")
	d.mix(0, 0, 0, 0)
	d.scene(0)
	for hero in 4:
		d.say(hero, "start")
		_check(captions[-1][0] == hero and captions[-1][1] != "", "caption while muted")
		_check(not d._voice.playing, "mute")
		d.scene(1)
		_check(captions[-1][1] == "", "caption clear")
	d.say(0, "bonus")
	_check(captions[-1][1] == "", "locked phrase")
	d.say(0, "bonus", true)
	_check(captions[-1][1] != "", "unlocked phrase")
	d.scene(1)
	for cycle in 24:
		var rotations := {}
		for i in 3:
			d.say(3, "grab")
			rotations[captions[-1][1]] = true
			d.say(2, "throw")
			_check(captions[-1][0] == 3, "speaker interrupted")
			d.scene(1)
		_check(rotations.size() == 3, "phrase repeated")
	d.scene(2, 1, [1, 2])
	_check(d._relevant(["Това нашият диван ли е?"]), "sofa missing")
	_check(not d._relevant(["Кой купи гардероба?"]), "wrong item")
	_check(not d._relevant(["Бай Гунди!"]), "wrong colleague")
	await create_timer(.3).timeout
	capture.clear_buffer()
	await create_timer(.14).timeout
	_check(_peak() < .001, "mute level")
	d.mix(0, 1, 0, 0)
	for hero in 4:
		d.scene(0)
		d.say(hero, "grandpa")
		await create_timer(.43).timeout
		peak = _peak()
		print("audio: role ", hero, " voice peak ", peak, " at ", d._voice.get_playback_position())
		_check(peak > .01 and peak < .99, "speech capture %d" % hero)
		_check(d._voice.get_playback_position() > 50, "speech seek")
	_check(d._speaker == 3, "subtitle hero")
	await create_timer(d._caption_left + .18).timeout
	_check(not d._voice.playing, "voice stop")
	_check(captions[-1][1] == "", "subtitle expiry")
	d.mix(0, 0, 0, 1)
	for tag in ["click", "step", "run", "jump", "grab", "drop", "throw", "fall",
			"special", "hit", "win", "fail", "wood", "glass", "pot", "metal", "water",
			"spin", "piano", "grandpa", "spring", "break", "open", "replay"]:
		d.sound(tag)
		_check(d._last_sound.has(d.REDIRECT.get(tag, tag)) or tag == "run", "effect " + tag)
	_check(d._effects.size() == 10, "voice limit")
	await create_timer(.18).timeout
	print("audio: final mixed peak ", _peak())
	print("audio: ", "OK" if failures.is_empty() else failures)
	AudioServer.remove_bus_effect(0, 0)
	d.queue_free()
	# Let the audio mixer release active streaming playbacks before shutdown.
	await create_timer(.2).timeout
	quit(0 if failures.is_empty() else 1)
