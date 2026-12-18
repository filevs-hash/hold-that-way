extends SceneTree
# Run with a graphics-capable display, pass an absolute output directory.
var app
var output
func _initialize():
	output=OS.get_cmdline_user_args()[0]
	call_deferred("run")

func capture(title:String,frames:=5):
	for j in frames: await process_frame
	await RenderingServer.frame_post_draw
	var err=root.get_texture().get_image().save_png(output.path_join(title+".png"))
	print(title," save=",err," draw calls ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," triangles ",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))

func run():
	app=load("res://main.tscn").instantiate()
	root.add_child(app)
	await capture("home",16)
	app.menu.show_page("solo")
	await capture("selection",7)
	app.start_solo(0)
	var touch=InputEventScreenTouch.new()
	touch.pressed=false
	touch.index=9
	root.push_input(touch,true)
	await capture("delivery",10)
	var key=InputEventKey.new()
	key.physical_keycode=KEY_E
	key.keycode=KEY_E
	key.pressed=true
	root.push_input(key,true)
	await physics_frame
	key.pressed=false
	root.push_input(key,true)
	await capture("carry",9)
	print("Grabbed: ",app.session.game.grips)
	if "results" in OS.get_cmdline_user_args():
		# Reproduce the report from an actual saved automated delivery.
		var file=FileAccess.open(output.path_join("report.dat"),FileAccess.READ)
		if file:
			app.menu.report=file.get_var()
			app.session.hud.hide()
			app.menu.show_page("results")
			await capture("results",10)
	if "all" in OS.get_cmdline_user_args():
		app.home()
		for page in ["heroes","badges","settings","guide","records","friends","wardrobe"]:
			app.menu.show_page(page)
			await capture(page,9)
		for world in range(1,7):
			app.menu.level=15*world
			app.start_solo(0)
			await capture("world"+str(world),8)
			if not app.session.game.result.is_empty():
				push_error("Unexpected impact at map load")
				quit(1)
				return
	app.queue_free()
	await create_timer(0.28).timeout
	quit()
