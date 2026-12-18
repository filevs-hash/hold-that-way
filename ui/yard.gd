extends Node3D
const Yard=preload("res://art/world/yard.gd")
const Actor=preload("res://art/actors/actor.gd")
const Sofa=preload("res://art/cargo/cargo.gd")
var crew: Array=[]
var couch
var cam
var clock:=0.0
var show_hero:=-1
var tumble:=false

func setup(profile):
	var courtyard=Yard.new()
	add_child(courtyard)
	courtyard.setup(profile.data.paint)
	couch=Sofa.new()
	add_child(couch)
	couch.setup(0,true,true)
	couch.collision_layer=0
	couch.collision_mask=0
	couch.position=Vector3(0.94,0.51,-0.08)
	# Scale the upholstery instead of the physics body of the menu prop.
	for piece in couch.get_children():
		if piece is Node3D and not piece is CollisionShape3D:
			piece.scale.x*=1.68
			piece.position.x*=1.68
	for i in 4:
		var actor=Actor.new()
		add_child(actor)
		actor.setup(i,profile.data.outfit[i])
		actor.position=Vector3([-0.44,0.63,1.58,2.38][i],0,0.10)
		actor.rotation.y=PI
		crew.append(actor)
	cam=Camera3D.new()
	add_child(cam)
	cam.current=true
	cam.fov=43
	cam.near=0.1
	_pose(0.016,true)

func _process(dt):
	clock+=dt
	_pose(dt,false)

func _pose(dt:float,instant:bool):
	var t=fmod(clock,28)
	var flop=show_hero<0 and t>24 and t<26.2
	var k=1.0 if instant else 1.0-exp(-dt*5.0)
	var goal=Vector3(-0.02,1.94,4.90)
	var focus=Vector3(-0.02,1.02,0)
	for i in 4:
		var a=crew[i]
		var selected=show_hero==i
		a.position.z=lerpf(a.position.z,1.52 if selected else (0.18 if i==0 else 0.10),k)
		a.position.y=lerpf(a.position.y,-0.23 if flop else 0.0,k)
		a.pose(dt,0,Vector3.INF,Vector3.INF,"dance" if selected else ("fall" if flop else "sit"))
		if selected:
			goal=Vector3(a.position.x-1.08,1.56,4.86)
			focus=Vector3(a.position.x-1.08,1.16,1.52)
	couch.position.y=lerpf(couch.position.y,0.23 if flop else 0.51,k)
	couch.rotation.z=lerpf(couch.rotation.z,-0.14 if flop else 0.0,k)
	cam.position=cam.position.lerp(goal,k)
	cam.look_at(focus)

