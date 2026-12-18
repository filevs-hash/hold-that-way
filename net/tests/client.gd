extends SceneTree
# Drive a full application client, including its lobby and HUD, against a separate executable.
var app
var owner:=false
var announced:=false
var started:=false
var countdown:=0
var stopping:=false
var once:=false

func _initialize():
	call_deferred("_launch")

func _launch():
	var args=OS.get_cmdline_user_args()
	app=load("res://main.tscn").instantiate()
	root.add_child(app)
	app.menu.show_page("friends")
	owner=args[1]=="owner"
	app.menu.hero=0 if owner else 2
	app.menu.addr="127.0.0.1:"+args[0]
	app.menu.code="" if owner else args[2]
	app.menu._connect_room(1 if owner else 2)

func key(k:int,down:=true):
	var event=InputEventKey.new()
	event.physical_keycode=k
	event.keycode=k
	event.pressed=down
	root.push_input(event,true)

func _physics_process(_dt):
	if stopping or not app: return false
	if Time.get_ticks_msec()>125000:
		push_error("Integrated game stalled")
		quit(1)
	if app.menu.page=="room" and not announced:
		announced=true
		print("CODE ",app.net.room.code)
		app.net.ready_up(true)
	if app.session and not app.session.latest.is_empty():
		var sim=app.session.game
		if not started:
			started=true
			key(KEY_E)
			key(KEY_E,false)
		if sim.grips==2:
			if not once:
				once=true
				key(KEY_W)
				key(KEY_SHIFT)
			if countdown<=0:
				key(KEY_F)
				key(KEY_F,false)
				countdown=30
			countdown-=1
		if app.menu.page=="results":
			stopping=true
			var r=app.menu.report
			if not r.success or r.stars<1 or not once:
				push_error("Invalid result")
				quit(1)
				return false
			print("CLIENT PASS ",r.time," ",r.health," ",r.stars," ",sim.cargo.position," ",app.net.ping)
			_close()
	return false

func _close():
	await create_timer(0.5).timeout
	app.queue_free()
	await create_timer(0.25).timeout
	quit()
