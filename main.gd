extends Node

const Rules=preload("res://core/catalog.gd")
const Profile=preload("res://core/profile.gd")
const Session=preload("res://game/session.gd")
const Online=preload("res://net/online.gd")
const Director=preload("res://audio/director.gd")
const Menu=preload("res://ui/menu.gd")
const Street=preload("res://ui/yard.gd")

var profile=Profile.new()
var net=Online.new()
var audio
var menu
var yard
var session
var dedicated:=false
var streak:=0
var last_check:=0.0
var best_scale:=1.0

func _ready():
	var args=OS.get_cmdline_user_args()
	dedicated=args.has("--server")
	net.name="Online"
	add_child(net)
	net.match_started.connect(start_online)
	net.returned_to_lobby.connect(return_room)
	net.notice.connect(_message)
	if dedicated:
		var port=24567
		for arg in args:
			if arg.begins_with("--port="): port=int(arg.get_slice("=",1))
		if net.start_server(port)!=OK:
			get_tree().quit(1)
			return
		print("ДРЪЖ ОТТАМ! • UDP ",port," • Сървърът е готов")
		return
	profile.restore()
	audio=Director.new()
	add_child(audio)
	apply_settings()
	menu=Menu.new()
	add_child(menu)
	menu.setup(self)
	net.room_changed.connect(_refresh_room)
	net.disconnected.connect(_disconnected)
	home()
	if args.has("--play"): start_solo(0)

func apply_settings():
	var opt=profile.options
	audio.mix(opt.music,opt.voices,opt.ambient,opt.effects)
	Engine.max_fps=30 if opt.graphics==1 else 60
	best_scale=[0.89 if OS.has_feature("mobile") else 1.0,0.65,0.84,1.0][opt.graphics]
	get_viewport().scaling_3d_scale=best_scale
	get_viewport().msaa_3d=Viewport.MSAA_2X if opt.graphics==3 else Viewport.MSAA_DISABLED
	RenderingServer.directional_shadow_atlas_set_size([2048,1024,2048,4096][opt.graphics],true)

func _process(dt):
	if dedicated or profile.options.graphics!=0 or not OS.has_feature("mobile"): return
	last_check+=dt
	if last_check>=3.0:
		last_check=0.0
		var fps=Engine.get_frames_per_second()
		if fps<29: best_scale=maxf(0.61,best_scale-0.09)
		elif fps>53: best_scale=minf(1.0,best_scale+0.04)
		get_viewport().scaling_3d_scale=best_scale

func _message(msg:String):
	if dedicated: print(msg)
	else: menu.note(msg)

func _remove_scene():
	for node in [session,yard]:
		if is_instance_valid(node):
			remove_child(node)
			node.queue_free()
	session=null
	yard=null

func rebuild_yard():
	_remove_scene()
	yard=Street.new()
	add_child(yard)
	yard.setup(profile)

func home():
	net.leave()
	rebuild_yard()
	audio.scene(-1)
	menu.show_page("home")
	streak=0

func start_solo(mode:int):
	var a=menu.hero
	var b=menu.companion
	var config={"level":menu.level,"mode":mode,"players":[Rules.player(a,profile.data.outfit[a]),Rules.player(b,profile.data.outfit[b])]}
	if mode==4: config.item=menu.item
	if mode==2:
		config.seed=randi_range(1,65536)
		config.item=Rules.cargo(menu.level) if streak==0 else (menu.item+randi_range(1,29))%30
		menu.item=config.item
	_start(config,null)

func start_online(config:Dictionary):
	_start(config,net)

func _start(config:Dictionary,network):
	if menu: menu.clear()
	_remove_scene()
	session=Session.new()
	session.name="Shift"
	add_child(session)
	if not dedicated:
		session.finished.connect(_results)
		session.pause_requested.connect(pause)
		session.replay_changed.connect(_replay)
	session.begin(config,network,dedicated,profile,audio)

func _refresh_room():
	if not net.room.started and net.slot>=0 and not session:
		menu.show_page("room")

func _disconnected():
	home()
	menu.show_page("friends")

func return_room():
	_remove_scene()
	if not dedicated:
		rebuild_yard()
		audio.scene(-1)
		menu.show_page("room")

func _results(report:Dictionary):
	if session.game.mode==2 and report.success:
		streak+=1
		profile.data.streak=maxi(profile.data.streak,streak)
	profile.record(report,session.coop)
	menu.report=report
	menu.show_page("results")

func _replay(active:bool):
	if active: menu.show_page("replay")
	elif session.completed: menu.show_page("results")
	else: menu.clear()

func pause():
	if not session or session.completed or session.paused or session.replay>=0: return
	session.freeze(true)
	menu.show_page("pause")

func resume():
	menu.clear()
	session.freeze(false)

func rescue():
	session.game.rescue()
	resume()

func restart():
	var config=session.game.config.duplicate(true)
	streak=0
	_start(config,null)

func next_level():
	var mode=session.game.mode
	if mode==2:
		var new_level:int=randi_range(0,6)*15+mini(14,streak)
		if new_level==menu.level: new_level=(new_level+15)%105
		menu.level=new_level
	else:
		menu.level=(menu.level+1)%105
	start_solo(mode)

func _notification(what):
	if what==NOTIFICATION_APPLICATION_PAUSED and not dedicated and menu:
		if session and not session.coop: pause()
		profile.save()
	if what==NOTIFICATION_WM_GO_BACK_REQUEST and menu:
		if menu.page=="": pause()
		else: menu.go_back()

func _unhandled_input(e):
	if menu and menu.page!="" and e.is_action_pressed("ui_cancel"):
		menu.go_back()
		get_viewport().set_input_as_handled()

