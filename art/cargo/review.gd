extends SceneTree
## Render a catalogue sheet with the actual game meshes. Use a graphical
## Godot session with --resolution 1800x1500 --script res://art/cargo/review.gd
const Cargo = preload("res://art/cargo/cargo.gd")
const STEP = 3.3

func _initialize():
	call_deferred("run")

func run():
	var sun := DirectionalLight3D.new()
	root.add_child(sun)
	sun.rotation_degrees = Vector3(-42,-33,0)
	sun.light_energy = .84
	sun.shadow_enabled = true
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.position = Vector3(0,0,20)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = STEP*5
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("233550")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("f5efff")
	env.ambient_light_energy = .45
	camera.environment = env
	for i in 30:
		var c = Cargo.new()
		root.add_child(c)
		c.setup(i,true,true)
		c.position = Vector3((i%6-2.5)*STEP,(2-i/6)*STEP+.16,0)
		c.rotation_degrees = Vector3(24,-28,0)
		var caption := Label3D.new()
		root.add_child(caption)
		caption.text = c.title
		caption.position = c.position + Vector3(0,-1.45,3)
		caption.font = load("res://assets/NotoSans-Bold.ttf")
		caption.font_size = 34
		caption.pixel_size = .0064 if c.title.length()<20 else .0051
		caption.modulate = Color("fff5d5")
		caption.outline_size = 0
	await process_frame
	await RenderingServer.frame_post_draw
	var err := root.get_texture().get_image().save_png("res://art/cargo/review.png")
	quit(0 if err == OK else 1)
