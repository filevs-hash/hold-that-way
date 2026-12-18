extends SceneTree
## Standalone integration check. Run from the project directory with
## godot --headless --fixed-fps 60 --script res://art/cargo/test_cargo.gd
const Cargo = preload("res://art/cargo/cargo.gd")
const STEP = 1.0/60
var objects := []
var replicas := []
var events := {}
var errors := 0

func _initialize():
	call_deferred("_run")

func check(condition:bool, message:String):
	if not condition:
		errors += 1
		push_error(message)

func _run():
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(180,1,16)
	ground.add_child(shape)
	root.add_child(ground)
	ground.position.y = -0.5
	var labels := {}
	for i in 30:
		var obj = Cargo.new()
		root.add_child(obj)
		obj.setup(i,true,false)
		obj.position = Vector3((i-14.5)*5.0,obj.half.y+1.6,0)
		obj.event.connect(_event.bind(i))
		events[i] = []
		objects.append(obj)
		check(not labels.has(obj.title),"Repeated title at item %d" % i)
		labels[obj.title] = true
		check(obj.parts.main.mesh.get_surface_count() > 0,"No mesh on item %d" % i)
		check(obj.parts.main.mesh.get_aabb().size.x > 1,"Missing scale for item %d" % i)
		var client = Cargo.new()
		root.add_child(client)
		client.setup(i,true,true)
		client.position = obj.position + Vector3.BACK*14
		client.collision_layer = 0
		replicas.append(client)

	# Actual Jolt contacts, never directly invoking the damage function.
	for k in 120:
		await physics_frame
		for i in 30:
			var host = objects[i]
			host.advance(STEP,k*STEP,0)
			var client = replicas[i]
			client.apply_snapshot(host.snapshot())
			check(client.health == host.health and host.title == client.title,"Broken replica %d" % i)
			check(host.transform.is_finite(),"Invalid transform %d" % i)
	for i in 30:
		var obj = objects[i]
		check(obj.health < 100 and obj.health > 0,"Unexpected damage %.1f at %d" % [obj.health,i])
		check("hit" in events[i],"No impact event %d" % i)
		check(replicas[i].freeze,"Replica is simulating %d" % i)
	for pair in [[1,"open"],[3,"open"],[6,"piano"],[23,"grandpa"]]:
		check(pair[1] in events[pair[0]],"Missing event %s" % pair[1])
	check(objects[1].parts.extension.position.z > 0.8, "Sofa not extended")
	check(objects[3].parts.door.rotation.y < -1.5,"Door did not open")
	check(objects[3].snapshot().size() == 5,"Did not spill three tins")
	check(replicas[3].parts.food2.global_position.is_equal_approx(objects[3].parts.food2.global_position),"Food desync")
	var visitor := CharacterBody3D.new()
	root.add_child(visitor)
	visitor.add_to_group("movers")
	visitor.global_position = objects[16].to_global(Vector3.UP*0.36)
	objects[16].advance(STEP,5,0)
	check(visitor.velocity.y > 8 and "spring" in events[16],"No trampoline response")
	objects[4].advance(STEP,7.5,0)
	check(objects[4].spinning and "spin" in events[4],"Spin cycle missing")
	objects[4].advance(STEP,11.5,0)
	check(not objects[4].spinning, "Spin cycle stuck")
	var tank = objects[7]
	tank.rotation.z = PI/2.0
	for k in 300:
		tank.advance(STEP,k*STEP,0)
	check(tank.water < .2 and tank.health <= 0 and "water" in events[7],"Aquarium did not spill")
	var ice = objects[28]
	ice.advance(241.0,243.0,0)
	check(ice.ice <= 0 and ice.health <= 0, "Ice timer failed")
	var jar = objects[29]
	jar.linear_velocity = Vector3.RIGHT*4
	jar.advance(STEP,2.1,1)
	check(jar.physics_material_override.friction < .2 and jar.snapshot()[2].length() > 0,"Jar did not wobble")
	print("Cargo checks: 30 models, 30 falls, 30 replicas, 9 special mechanics. Errors = ",errors)
	quit(1 if errors else 0)

func _event(kind:String,_strength:float,i:int):
	events[i].append(kind)
