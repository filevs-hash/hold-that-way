extends Node

const Rules=preload("res://core/catalog.gd")
const Delivery=preload("res://game/delivery.gd")
const Rig=preload("res://game/rig_camera.gd")
const Hud=preload("res://controls/hud.gd")
const BUTTONS=["grab","special","jump","interact","swap","throw"]
const BUFFER_SIZE=150
signal finished(report:Dictionary)
signal pause_requested
signal replay_changed(active:bool)

var net
var profile
var audio
var game
var hud
var camera
var coop:=false
var dedicated:=false
var slot:=0
var paused:=false
var controls=[Rules.empty(),Rules.empty()]
var received=[0,0]
var latest:Dictionary={}
var send_tick:=0
var ring:Array=[]
var cursor:=0
var stored:=0
var replay:=-1.0
var replay_seconds:=0.0
var restore_state:Dictionary
var last_replay:=-15.0
var last_hint:=-10.0
var last_speech:=-10.0
var completed:=false

func begin(config:Dictionary,online,server:bool,prefs,director):
	net=online
	coop=net!=null
	dedicated=server
	profile=prefs
	audio=director
	if coop:
		slot=maxi(0,net.slot)
		net.input_received.connect(_packet)
		net.state_received.connect(_state)
	game=Delivery.new()
	add_child(game)
	game.setup(config,not dedicated,coop and not net.authority)
	game.ended.connect(_complete)
	if dedicated:
		print("Старт • ", Rules.WORLDS[game.world], " • ",game.level+1)
		return
	ring.resize(BUFFER_SIZE)
	game.cue.connect(_sound)
	camera=Rig.new()
	game.add_child(camera)
	var layer:=CanvasLayer.new()
	add_child(layer)
	hud=Hud.new()
	layer.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.setup(profile.options,not coop,game.mode==4)
	hud.camera_drag.connect(camera.drag)
	hud.paused.connect(func(): pause_requested.emit())
	audio.subtitle.connect(_subtitle)
	audio.scene(game.world,game.item,[game.movers[0].hero,game.movers[1].hero])
	audio.say(game.movers[slot].hero,"start",profile.data.bonus)
	_present(0.016)

func _subtitle(who:int,line:String):
	if not is_instance_valid(hud): return
	hud.caption(Rules.HEROES[clampi(who,0,3)]+": "+line if line!="" else "")

func _packet(i:int,data:Dictionary):
	var cmd=data.duplicate()
	for k in BUTTONS:
		cmd[k]=cmd[k] or controls[i][k]
	if not cmd.command: cmd.command=controls[i].command
	controls[i]=cmd
	received[i]=Time.get_ticks_msec()

func _state(state:Dictionary):
	if completed or not state.has_all(["t","p","ct","cc","d","o","x","ch","events","r","item","m","cp"]): return
	if not latest.is_empty() and state.t<latest.t: return
	if state.p.size()!=2 or state.item<0 or state.item>29: return
	var first=latest.is_empty()
	latest=state
	if first or not state.r.is_empty():
		game.show_state(latest,1.0)

func _sound(kind:String,hero:int,force:float):
	if kind=="step" or kind=="run":
		var p=game.movers[0] if game.movers[0].hero==hero else game.movers[1]
		var material:String=game.route.surface(p.position.x,p.position.z)
		if material in ["ice","wood","metal","mud"]: kind="step_"+material
	audio.sound(kind,clampf(force,0.2,1.8))
	if kind in ["hit","wood","glass","pot","metal","fall","break"]:
		camera.shake=clampf(force*0.52,0.1,1.0)
		if kind=="fall":
			for person in game.movers:
				if person.hero==hero: game.props.puff(person.position)
		if profile.options.vibration and OS.has_feature("mobile"): Input.vibrate_handheld(46)
	if kind in ["grab","drop","throw","fall","hit","special","stuck","spin","grandpa"] or (kind=="run" and game.time-last_speech>18):
		if game.time-last_speech>3.5 or kind in ["grandpa","fall","spin"]:
			audio.say(hero,kind,profile.data.bonus)
			last_speech=game.time

func _physics_process(dt):
	if not game or completed or replay>=0 or (paused and not coop): return
	var packet=Rules.empty()
	if not dedicated and not paused:
		packet=hud.sample()
		packet.yaw=camera.yaw
	if coop:
		if not dedicated: net.send_input(packet)
		if not net.authority: return
		var robot:=-1
		for i in 2:
			if not net.room.players[i].connected: robot=i
			if Time.get_ticks_msec()-received[i]>360: controls[i]=Rules.empty()
		game.advance(dt,controls.duplicate(true),robot)
		for cmd in controls:
			cmd.command=0
			for key in BUTTONS: cmd[key]=false
	else:
		if packet.swap:
			slot=1-slot
			game.order=0
			game.announce("Управляваш "+Rules.HEROES[game.movers[slot].hero])
		var both=[Rules.empty(),Rules.empty()]
		both[slot]=packet
		game.advance(dt,both,1-slot)
	send_tick+=1
	if send_tick%4==0 or completed:
		if coop:
			net.broadcast(game.snapshot(),completed)
		elif profile.options.replays:
			ring[cursor]=game.snapshot()
			cursor=(cursor+1)%BUFFER_SIZE
			stored=mini(BUFFER_SIZE,stored+1)
			if not completed and game.danger>=4.0 and game.time-last_replay>14.0 and stored>=32: play_replay()

func _complete(report:Dictionary):
	if completed: return
	completed=true
	if dedicated:
		print("Край • ",report.time," • звезди ",report.stars)
		return
	audio.sound("win" if report.success else "fail")
	audio.say(game.movers[slot].hero,"win" if report.success else "fail",profile.data.bonus)
	hud.hide()
	finished.emit(report)

func freeze(flag:bool):
	paused=flag
	hud.visible=not paused and not completed
	if not coop:
		game.cargo.freeze=flag or completed
		game.process_mode=Node.PROCESS_MODE_DISABLED if flag else Node.PROCESS_MODE_INHERIT

func play_replay():
	if coop or stored<2 or replay>=0: return
	last_replay=game.time
	restore_state=game.snapshot()
	restore_state["v"]=game.cargo.linear_velocity
	restore_state["w"]=game.cargo.angular_velocity
	restore_state["h"]=game.hint_end
	replay_seconds=minf(5.5,stored/7.5)
	replay=0.0
	game.cargo.freeze=true
	hud.hide()
	audio.sound("replay")
	replay_changed.emit(true)

func skip_replay():
	if replay<0: return
	replay=-1.0
	game.show_state(restore_state,1.0,false)
	game.cargo.freeze=completed
	game.cargo.linear_velocity=restore_state.v
	game.cargo.angular_velocity=restore_state.w
	game.hint_end=restore_state.h
	game.danger=0.0
	hud.visible=not completed
	replay_changed.emit(false)

func _process(dt):
	if dedicated or not game: return
	if replay>=0.0:
		replay+=dt/replay_seconds
		if replay>=1.0:
			skip_replay()
		else:
			var before=clampi(1+floori((1.0-replay)*replay_seconds*7.5),1,stored)
			var frame=ring[posmod(cursor-before,BUFFER_SIZE)]
			game.show_state(frame,1.0-exp(-dt*26),false)
	elif coop and not net.authority and not latest.is_empty() and not completed:
		game.show_state(latest,1.0-exp(-dt*22))
	if not paused or coop: _present(dt)

func _present(dt:float):
	camera.follow(dt,slot,replay)
	for p in game.movers:
		if completed and game.result.success and replay<0: p.motion="dance"
		p.animate(dt,game)
	var me=game.movers[slot]
	audio.intensity(minf(1,me.velocity.length()*0.16+game.danger*0.22))
	if completed or replay>=0: return
	if game.time-last_speech>22 and me.velocity.length()<0.2:
		audio.say(game.movers[1-slot].hero,"wait",profile.data.bonus)
		last_speech=game.time
	var target:Vector3=game.waypoint-game.cargo.position if me.held else game.handle(me)-me.position
	target=target.rotated(Vector3.UP,-camera.yaw)
	var hint=game.hint
	if game.chaos>=0: hint=Rules.CHAOS[game.chaos]+"   •   "+str(ceili(9-fmod(game.time,15.0)))+" сек."
	elif hint=="" and game.time-last_hint>0.4:
		if me.held:
			for prop in game.props.bodies:
				if prop.collision_layer and prop.position.distance_to(game.cargo.position)<2.8:
					hint="Действие • отвори вратата" if prop.get_meta("prop")=="door" else "Действие • разбий преградата"
					break
		elif game.grips==0: hint="Приближи своя край и натисни „Хвани“"
	var level_name=Rules.WORLDS[game.world]+"   •   "+str(game.level%15+1)
	if game.mode==1: level_name="Цел   "+Rules.pretty(game.limit)
	hud.refresh({"level":level_name,"item":game.cargo.title,"hero":Rules.HEROES[me.hero],"health":game.cargo.health,"time":game.time,
		"held":me.held,"cooldown":me.cooldown,"distance":game.cargo.position.distance_to(game.route.goal),"hint":hint,
		"ping":net.ping if coop else -1,"heading":atan2(target.x,-target.z),"stamina":me.stamina})
