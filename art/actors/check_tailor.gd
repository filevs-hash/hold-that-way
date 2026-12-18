extends SceneTree
## Run with godot --headless --script res://art/actors/check_tailor.gd
## For a contact sheet of each pose omit --headless and append -- /path/to/dir.
const Actor := preload("res://art/actors/actor.gd")
var failures := 0
var output := ""
var actors := []

func _init():
	call_deferred("test")

func _require(condition:bool, message:String):
	if not condition:
		failures += 1
		if failures < 10: push_error(message)

func _studio():
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(80,0.2,80)
	floor_body.add_child(shape)
	root.add_child(floor_body)
	floor_body.position.y=-0.1
	if not output: return
	var plan := MeshInstance3D.new()
	plan.mesh = BoxMesh.new()
	plan.mesh.size = shape.shape.size
	plan.material_override = StandardMaterial3D.new()
	plan.material_override.albedo_color=Color("71989a")
	floor_body.add_child(plan)
	var sun := DirectionalLight3D.new()
	root.add_child(sun)
	sun.rotation_degrees = Vector3(-49,-138,0)
	sun.light_energy = 0.854
	sun.shadow_enabled=true
	var camera := Camera3D.new()
	camera.environment = Environment.new()
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color = Color("efe8f4")
	camera.environment.ambient_light_energy = 0.495
	root.add_child(camera)
	camera.position = Vector3(0,1.56,-5.4)
	camera.fov=33
	camera.look_at(Vector3(0,1.07,0))

func _save(sheet:String):
	if not output: return
	await process_frame
	await RenderingServer.frame_post_draw
	var err := root.get_texture().get_image().save_png(output.path_join(sheet+".png"))
	_require(err==OK,"Cannot save %s"%sheet)

func test():
	var args := OS.get_cmdline_user_args()
	if args.size() and DisplayServer.get_name()!="headless":
		output = args[0]
		DirAccess.make_dir_recursive_absolute(output)
	_studio()
	for i in 4:
		var actor := Actor.new()
		root.add_child(actor)
		actor.position.x=[1.926,0.555,-0.73,-1.872][i]
		actor.setup(i,0)
		actors.append(actor)
		_require(actor.rig.get_bone_count()==24,"Skeleton %d" % i)
	for action in ["idle","sit","walk","carry","jump","crouch","special","fall","dance"]:
		for frame in (33 if action=="fall" else 27):
			if action == "fall": await physics_frame
			for actor in actors:
				var aim:Vector3 = actor.position+Vector3(-0.18,1.0,-0.59) if action=="carry" else Vector3.INF
				actor.pose(1.0/60,2.117,aim,aim+Vector3.RIGHT*0.36,action)
				for tf in actor.bones:
					_require(tf.is_finite(),"Invalid bone in "+action)
		await _save(action)
		for actor in actors:
			if action == "fall":
				_require(actor.bones[4].origin.y<1.46,"Head did not drop")
				_require(actor.rag and actor.rag.bodies.size()>=11,"Missing physics bones")
				for rigid in actor.rag.bodies.values():
					_require(rigid.collision_layer==0 and rigid.collision_mask==1,"Unexpected collision layer")
			elif action == "carry":
				for side in 2:
					var target := Vector3(side*0.36-0.18,1.0,-0.59)
					var error:float = actor.bones[15+side*3].origin.distance_to(target)
					_require(error<0.042,"Hand is %0.3f m from handle" % error)
			elif action == "dance":
				_require(not actor.rag,"Ragdoll not cleared")
				_require(actor.bones[4].origin.y>1.17,"Did not stand up")
		print("Actor tests • ",action)
	for outfit in 7:
		for i in 4:
			actors[i].setup(i,outfit)
			_require(actors[i].body.mesh.get_surface_count()==1,"Additional mesh surface")
		await _save("costume"+str(outfit))
	for angle in [90,180]:
		for actor in actors: actor.rotation_degrees.y=angle
		await _save("pose"+str(angle))
	print("Actor tests • 4 heroes, 7 outfits, failures ",failures)
	quit(1 if failures>0 else 0)
