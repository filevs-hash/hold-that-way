extends SceneTree
# Uses an isolated profile selected by HOME. Never run on a player's save data.
const Main=preload("res://main.tscn")
const Rules=preload("res://core/catalog.gd")
const Profile=preload("res://core/profile.gd")
var app
var passed:=0
var failed:=0

func check(success:bool,what:String):
	if success:
		print("PASS ",what)
		passed+=1
	else:
		push_error(what)
		failed+=1

func _initialize():
	if not OS.get_cmdline_user_args().has("--test-save"):
		printerr("Select an isolated HOME and pass -- --test-save")
		quit(2)
		return
	call_deferred("_test")

func frames(n:int):
	for i in n: await physics_frame

func key(code:int,down:=true):
	var ev=InputEventKey.new()
	ev.keycode=code
	ev.physical_keycode=code
	ev.pressed=down
	root.push_input(ev,true)

func tap(code:int):
	key(code)
	key(code,false)

func click(text:String):
	for b in app.menu.sheet.find_children("*","Button",true,false):
		if b.text==text:
			b.pressed.emit()
			return
	check(false,"Missing button "+text)

func _test():
	app=Main.instantiate()
	root.add_child(app)
	await frames(4)
	check(app.menu.page=="home" and app.yard.crew.size()==4,"Home, 4 actors")
	for page in ["heroes","settings","guide","records","badges","friends","wardrobe","free"]:
		app.menu.show_page(page)
		await frames(2)
		check(app.menu._panel.size.y*app.menu._panel.scale.y<=root.get_visible_rect().size.y,"Layout "+page)
	app.menu.show_page("home")
	click("ИГРАЙ САМ")
	click("ЗАПОЧНИ")
	await frames(6)
	var sim=app.session.game
	check(sim.grips==0,"Start free hands")
	tap(KEY_E)
	await frames(65)
	check(sim.grips==2 and sim.cargo.position.y>0.85,"Both grips, AI lifts sofa")
	var initial=sim.cargo.position
	key(KEY_W)
	await frames(90)
	key(KEY_W,false)
	check(sim.cargo.position.z<initial.z-1,"Two movers translate load")
	key(KEY_X)
	await frames(38)
	key(KEY_X,false)
	await frames(32)
	check(absf(sim.cargo.rotation.y)>0.42 and sim.grips==2,"Twist in both hands")
	key(KEY_T)
	await frames(30)
	key(KEY_T,false)
	check(sim.cargo.position.y>1.16,"Raising")
	tap(KEY_TAB)
	await frames(3)
	check(app.session.slot==1,"Swap")
	tap(KEY_R)
	await frames(3)
	check(sim.grips==0 and sim.movers[0].stats.throws==1 and sim.movers[1].stats.throws==1,"Paired throw")
	app.pause()
	var before=sim.time
	await frames(12)
	check(sim.time==before,"Solo pause")
	app.rescue()
	await frames(12)
	check(sim.cargo.position.y<0.7,"Recovery")
	app.session.play_replay()
	await frames(10)
	check(app.session.replay>=0 and app.menu.page=="replay","Replay starts")
	app.session.skip_replay()
	await frames(5)
	check(app.menu.page=="" and sim.time>before,"Replay restored")
	var coins=app.profile.data.coins
	sim.finish(true)
	await frames(3)
	var reread=Profile.new()
	reread.restore()
	check(reread.data.coins>coins and reread.earned()>0 and reread.data.times[0].size()>0,"Saved progress, badges and leaderboard")
	check(app.menu.page=="results" and app.menu._panel.size.y*app.menu._panel.scale.y<=720,"Results")
	check(reread.equip(1,0) and reread.data.outfit[0]==1,"Wardrobe")
	click("Следващо")
	await frames(2)
	check(app.session.game.level==1,"Next level")
	app.home()
	for id in 4:
		app.menu.hero=id
		app.menu.companion=(id+1)%4
		app.menu.level=0
		app.start_solo(0)
		await frames(5)
		var game=app.session.game
		var p=game.movers[0]
		tap(KEY_Q)
		await frames(3)
		check(p.cooldown>0 and p.skill>0 and p.stats.skills==1,"Special "+Rules.HEROES[id])
		if id==2: check(p.reach>2.0,"Long reach")
		if id==3: check(p.hull.shape.height<0.7,"Sneak")
		if id<2: check(p.velocity.length()>0.3,"Dash")
		game.fall(p,Vector3.LEFT)
		await frames(10)
		check(p.actor.rag and p.actor.rag.bodies.size()>=11 and p.stats.falls==1,"Physical fall "+str(id))
		await frames(108)
		check(p.down<=0 and p.motion!="fall","Get up "+str(id))
	# Regression: when replacing a loaded scene, mover capsules must not
	# sweep from the origin through the new furniture during setup.
	for world in range(7):
		app.menu.level=world*15
		app.start_solo(0)
		await frames(24)
		check(app.session.game.cargo.health==100.0,"No spawn impact " + str(world))
	app.menu.level=0
	app.start_solo(4)
	await frames(3)
	tap(KEY_8)
	await frames(2)
	check(app.session.game.gravity<5.0,"Sandbox gravity")
	tap(KEY_9)
	await frames(2)
	check(app.session.game.extra.size()==1,"Place crate")
	tap(KEY_0)
	await frames(2)
	check(app.session.game.item==1,"Change load")
	app.start_solo(3)
	await frames(908)
	check(app.session.game.chaos>=0,"Chaos start")
	await frames(545)
	check(app.session.game.chaos<0,"Chaos end")
	app.queue_free()
	OS.delay_msec(30)
	await create_timer(0.35).timeout
	OS.delay_msec(220)
	print("Gameplay tests: ",passed," passed, ",failed," failed")
	quit(int(failed>0))
