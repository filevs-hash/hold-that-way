extends Node3D
## Bounded, visual-only Jolt ragdoll. Dynamic bones collide with architecture,
## never with game objects, movers, their own collision capsule, or each other.
const Pattern := preload("res://art/actors/pattern.gd")
const PARTS := [0,1,4,7,8,10,11,13,14,16,17]
var bodies := {}
var offsets := {}
var children := {}
var scale_factor := 1.0

func start(suit, pose:Array[Transform3D], speed:float):
	top_level = true
	global_transform = Transform3D.IDENTITY
	var root:Transform3D = get_parent().global_transform
	scale_factor = root.basis.get_scale().x
	var wide:bool = suit.id < 2
	var velocity := -root.basis.z.normalized()*(0.78+minf(speed,5.1)*0.513)
	var material := PhysicsMaterial.new()
	material.bounce = 0.265 if suit.id == 0 else 0.072
	material.friction = 0.84
	for i in pose.size():
		var loose:bool = (i == 20 and suit.id == 1) or (i == 21 and suit.id == 0)
		if not i in PARTS and not loose:
			var parent:int = Pattern.PARENTS[i]
			children[i] = pose[parent].affine_inverse()*pose[i]
			continue
		var body := RigidBody3D.new()
		body.collision_mask = 1
		body.collision_layer = 0
		body.continuous_cd = true
		body.physics_material_override = material
		body.angular_damp = 2.46
		body.linear_damp = 0.519
		var collider := CollisionShape3D.new()
		var shape := CapsuleShape3D.new()
		var offset := Vector3.ZERO
		var height:float
		var radius:float
		if loose:
			height = 0.149
			radius = 0.071
			body.mass = 0.16
		elif i == 0:
			height = 0.388
			radius = 0.218 if wide else 0.142
			body.mass = 14.0
		elif i == 1:
			var delta:Vector3 = suit.p[3]-suit.p[1]
			offset = delta*0.471+Vector3(0,0,-0.044)
			height = delta.length()+0.149
			radius = 0.314 if wide else 0.174
			body.mass = 29.0 if wide else 16.0
		elif i == 4:
			height = 0.488
			radius = 0.233 if wide else 0.193
			body.mass = 5.86
		else:
			var length:float = suit.arm if i >= 13 else suit.leg
			offset = Vector3.DOWN*length*0.5
			height = length+0.101
			radius = (0.117 if wide else 0.071) * (0.78 if i >= 13 else 1.0)
			body.mass = 2.8 if i>=13 else 5.2
		shape.radius = radius*scale_factor
		shape.height = maxf(height,2.0*radius)*scale_factor
		collider.shape = shape
		body.add_child(collider)
		add_child(body)
		var tf := root*pose[i]
		var at := tf*offset
		body.global_transform = Transform3D(tf.basis.orthonormalized(),at)
		body.linear_velocity = velocity*(1.08 if i <= 4 else 0.55)
		body.angular_velocity = root.basis*Vector3(-2.01 if i < 5 else -0.46,0.16,0.56)
		bodies[i] = body
		offsets[i] = offset
		if loose:
			body.linear_velocity += root.basis*Vector3(0.716 if i == 20 else -0.851,1.476,-0.658)
			body.angular_velocity = Vector3(12.126,6.11,4.52)
			continue
		if i == 0: continue
		var link := PinJoint3D.new()
		add_child(link)
		link.global_position = root*pose[3].origin if i == 4 else tf.origin
		var parent:int = 1 if i == 4 else Pattern.PARENTS[i]
		link.node_a = link.get_path_to(bodies[parent])
		link.node_b = link.get_path_to(body)

func follow(pose:Array[Transform3D]):
	var local:Transform3D = get_parent().global_transform.affine_inverse()
	for i in pose.size():
		if bodies.has(i):
			var tf:Transform3D = bodies[i].global_transform
			tf.basis = tf.basis.scaled(Vector3.ONE*scale_factor)
			tf.origin -= tf.basis*offsets[i]
			pose[i] = local*tf
		else:
			pose[i] = pose[Pattern.PARENTS[i]]*children[i]
