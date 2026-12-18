extends Node3D
# A stable index identifies each prop on the server and both clients.
const DATA = {
	"bucket":["Кофа",8,Vector3(0.54,0.54,0.54),"3176b5","metal"],
	"lamp":["Лампа",65,Vector3(0.64,1.72,0.64),"ffd473","glass"],
	"shelf":["Библиотека",145,Vector3(1.38,1.78,0.52),"943e27","wood"],
	"frame":["Картина",44,Vector3(1.16,1.1,0.13),"bd7c37","wood"],
	"door":["Врата",120,Vector3(2.4,2.4,0.15),"884229","wood"],
	"glass":["Прозорец",80,Vector3(2.0,1.9,0.09),"88dcea","glass"],
	"fence":["Ограда",200,Vector3(2.7,1.25,0.16),"aa673e","wood"],
	"pot":["Саксия",22,Vector3(0.55,0.81,0.55),"d75d32","pot"],
	"table":["Маса",93,Vector3(1.38,0.81,0.87),"98502a","wood"],
	"chair":["Стол",35,Vector3(0.61,1.04,0.61),"ed982b","wood"],
	"crate":["Кашон",18,Vector3(0.78,0.74,0.78),"c38145","wood"],
	"pipe":["Спукана тръба",56,Vector3(0.24,1.3,0.24),"8d9ea2","water"]
}
var drops := {}
var bodies:Array = []
var opened := PackedInt32Array()
var destroyed := PackedInt32Array()
var scraps:Array = []
var materials := {}
var models := {}
var dust:CPUParticles3D
var visual:bool

func piece(parent:Node3D, size:Vector3, center:Vector3, color:String, roundness:=0.0):
	var mesh := MeshInstance3D.new()
	if roundness>0:
		var cyl := CylinderMesh.new()
		cyl.top_radius=size.x*0.5
		cyl.bottom_radius=cyl.top_radius*roundness
		cyl.height=size.y
		cyl.radial_segments=12
		mesh.mesh=cyl
	else:
		var box := BoxMesh.new()
		box.size=size
		mesh.mesh=box
	if not materials.has(color):
		var mat := StandardMaterial3D.new()
		mat.albedo_color=Color(color)
		if color=="88dcea":
			mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.albedo_color.a=0.56
			mat.roughness=0.14
		materials[color]=mat
	mesh.material_override=materials[color]
	mesh.position=center
	mesh.visibility_range_end=34.0
	parent.add_child(mesh)
	return mesh

func put(kind:String,at:Vector3,yaw:float):
	var body := StaticBody3D.new()
	body.collision_layer=8
	body.collision_mask=0
	var dims:Vector3=DATA[kind][2]
	body.set_meta("prop",kind)
	body.set_meta("id",bodies.size())
	body.position=at+Vector3.UP*(1.62 if kind=="frame" else dims.y*0.5)
	body.rotation.y=yaw
	bodies.append(body)
	add_child(body)
	var hull := CollisionShape3D.new()
	hull.shape=BoxShape3D.new()
	hull.shape.size=dims
	body.add_child(hull)
	if not visual: return
	if models.has(kind):
		_attach(body,models[kind])
		return
	var paint:String = DATA[kind][3]
	match kind:
		"bucket":
			piece(body,dims,Vector3.ZERO,paint,0.82)
			piece(body,Vector3(0.49,0.015,0.49),Vector3.UP*0.28,"84dbfc",1)
			piece(body,Vector3(0.19,0.56,0.07),Vector3(0.13,0.29,0),"edc58e").rotation.z=-0.42
		"lamp":
			piece(body,Vector3(0.57,0.08,0.57),Vector3.DOWN*0.82,"392f32",1)
			piece(body,Vector3(0.064,1.42,0.064),Vector3.DOWN*0.13,"634330",1)
			piece(body,Vector3(0.38,0.56,0.38),Vector3.UP*0.57,paint,1.79)
			piece(body,Vector3(0.7,0.058,0.7),Vector3.UP*0.29,"cb651f",0.97)
		"shelf":
			for i in 2:
				piece(body,Vector3(0.08,1.78,0.52),Vector3.RIGHT*(i-0.5)*1.3,paint)
			for i in 5:
				piece(body,Vector3(1.34,0.062,0.52),Vector3.UP*(i-2)*0.43,"b76534")
				if i==4: continue
				for j in 8:
					var height=0.28+0.03*((i+j)%3)
					piece(body,Vector3(0.13,height,0.34),Vector3((j-3.5)*0.15,(i-2)*0.43+0.03+height*0.5,0),["195476","d25828","dfb657","2b8a78"][(i+j)%4])
		"frame":
			piece(body,dims,Vector3.ZERO,paint)
			piece(body,Vector3(1,0.94,0.04),Vector3.BACK*0.08,"61b1c6")
			piece(body,Vector3(1,0.34,0.05),Vector3(0,-0.3,0.09),"468254")
			piece(body,Vector3(0.26,0.05,0.26),Vector3(0.21,0.16,0.1),"ffd356",1.0).rotation.x=PI*0.5
		"pot","pipe":
			piece(body,dims*Vector3(1,0.72,1),Vector3(0,-0.12,0),paint,0.74 if kind=="pot" else 1.0)
			piece(body,dims*Vector3(1.12,0.09,1),Vector3.UP*0.14,paint,1.0)
			if kind=="pot":
				for k in 6:
					var v := Vector3.RIGHT.rotated(Vector3.UP,k*PI/3.0)
					var leaf = piece(body,Vector3(0.2,0.42,0.1),v*0.15+Vector3.UP*0.32,"459552",0.15)
					leaf.rotation=Vector3(0,k*PI/3.0,-0.64)
		"chair","table":
			var high := 0.53 if kind=="chair" else 0.80
			var y := dims.y * (-0.5)
			piece(body,Vector3(dims.x,0.1,dims.z),Vector3.UP*(high+y),paint)
			for s in [-1,1]:
				for t in [-1,1]:
					piece(body,Vector3(0.08,high,0.08),Vector3(s*dims.x*0.39,y+high/2,t*dims.z*0.38),"7e4326")
			if kind=="chair": piece(body,Vector3(0.61,0.5,0.09),Vector3(0,0.25,-0.26),paint)
		"fence":
			for i in 12:
				piece(body,Vector3(0.18,1.24,0.08),Vector3((i-5.5)*0.22,0,0),paint)
			for s in [-1,1]:
				piece(body,Vector3(2.72,0.11,0.08),Vector3(0,s*0.35,0.07),"854226")
		_:
			piece(body,dims,Vector3.ZERO,paint)
			if kind=="crate":
				piece(body,dims*Vector3(0.18,1.012,1.01),Vector3.ZERO,"f6d79d")
			else:
				for s in [-1,1]:
					piece(body,Vector3(0.09,dims.y,0.19),Vector3.RIGHT*s*dims.x/2,"603220")
					piece(body,Vector3(dims.x,0.1,0.19),Vector3.UP*s*dims.y/2,"603220")
				if kind=="door":
					for x in [-0.56,0.56]:
						for y in [-0.56,0.56]:
							piece(body,Vector3(0.97,0.91,0.17),Vector3(x,y,0),"ae6236")
					piece(body,Vector3(0.26,0.08,0.30),Vector3(0.22,0,0),"ffc248")

	# Keep transparent glass separate from the opaque frame. Everything else
	# uses one cached vertex-coloured surface per prop instead of per detail.
	if kind!="glass":
		var builder=SurfaceTool.new()
		builder.begin(Mesh.PRIMITIVE_TRIANGLES)
		var offset:=0
		for child in body.get_children():
			if child is MeshInstance3D:
				var arrays=child.mesh.get_mesh_arrays()
				var points:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
				var normals:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
				for j in points.size():
					builder.set_normal(child.basis*normals[j])
					builder.set_color(child.material_override.albedo_color)
					builder.add_vertex(child.transform*points[j])
				for v in arrays[Mesh.ARRAY_INDEX]: builder.add_index(v+offset)
				offset+=points.size()
				child.free()
		var surface=StandardMaterial3D.new()
		surface.vertex_color_use_as_albedo=true
		surface.vertex_color_is_srgb=true
		builder.set_material(surface)
		models[kind]=builder.commit()
		_attach(body,models[kind])

func _attach(parent:Node3D,model:ArrayMesh):
	var display=MeshInstance3D.new()
	display.mesh=model
	display.visibility_range_end=34
	parent.add_child(display)

func puff(at:Vector3):
	if not visual: return
	if not dust:
		dust=CPUParticles3D.new()
		dust.emitting=false
		dust.one_shot=true
		dust.explosiveness=0.93
		dust.amount=18
		dust.lifetime=0.51
		dust.initial_velocity_min=0.9
		dust.initial_velocity_max=2.1
		dust.direction=Vector3.UP
		dust.spread=76
		dust.gravity=Vector3.DOWN*2.7
		dust.scale_amount_min=0.34
		dust.scale_amount_max=1.35
		var material=StandardMaterial3D.new()
		material.vertex_color_use_as_albedo=true
		material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		material.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED
		material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		var sprite=QuadMesh.new()
		sprite.size=Vector2(0.13,0.13)
		sprite.material=material
		dust.mesh=sprite
		dust.color_ramp=Gradient.new()
		dust.color_ramp.colors=PackedColorArray([Color("ffe5b6b0"),Color("fae2c700")])
		add_child(dust)
	dust.position=at
	dust.restart()

func smash(idx:int):
	if idx in destroyed: return
	destroyed.append(idx)
	var body = bodies[idx]
	body.collision_layer=0
	body.visible=false
	if not visual: return
	var kind=body.get_meta("prop")
	puff(body.position)
	var shade:String = "37c6fa" if kind in ["pipe","bucket"] else DATA[kind][3]
	if kind in ["pipe","bucket"]:
		var puddle=piece(self,Vector3(1.9,0.012,1.9),body.position-Vector3.UP*(DATA[kind][2].y*0.5-0.014),shade,1)
		puddle.scale.z=0.65
	for i in 8:
		var bit:RigidBody3D
		if scraps.size()>=24:
			bit=scraps.pop_front()
		else:
			bit=RigidBody3D.new()
			bit.collision_layer=0
			bit.collision_mask=1
			var hull:=CollisionShape3D.new()
			hull.shape=SphereShape3D.new()
			hull.shape.radius=0.07
			bit.add_child(hull)
			add_child(bit)
			piece(bit,Vector3(0.18,0.13,0.07),Vector3.ZERO,shade)
		if not materials.has(shade):
			var mat := StandardMaterial3D.new()
			mat.albedo_color=Color(shade)
			materials[shade]=mat
		if kind=="shelf":
			shade=["195476","d25828","dfb657","2b8a78"][i%4]
		bit.get_child(1).material_override=materials[shade]
		bit.get_child(1).scale=Vector3(1.8,1.8,1.0) if kind=="shelf" else Vector3.ONE
		bit.position=body.position+Vector3(randf_range(-0.15,0.15),0,0)
		bit.linear_velocity=Vector3(randf_range(-3,3),randf_range(1,4),randf_range(-3,3))
		bit.angular_velocity=bit.linear_velocity*2.7
		scraps.append(bit)

func restore(ids:PackedInt32Array):
	for idx in destroyed.duplicate():
		if not ids.has(idx):
			bodies[idx].visible=true
			bodies[idx].collision_layer=8
			destroyed.erase(idx)
	for idx in ids:
		smash(idx)


func open_near(at:Vector3) -> bool:
	var changed=false
	for body in bodies:
		if body.get_meta("prop")!="door" or not body.collision_layer: continue
		var point:Vector3=body.to_local(at)
		if absf(point.z)>2.7 or absf(point.x)>3.2 or absf(point.y)>1.65: continue
		opened.append(body.get_meta("id"))
		body.collision_layer=0
		changed=true
	return changed

func doors(dt:float):
	for idx in opened:
		var body=bodies[idx]
		if not body.has_meta("rest"): body.set_meta("rest",body.position)
		var rest:Vector3=body.get_meta("rest")
		var side=1 if rest.x>0 else -1
		for other in opened:
			var spot=bodies[other].get_meta("rest",bodies[other].position)
			if other!=idx and absf(spot.z-rest.z)<0.02 and absf(spot.x-rest.x)<2.5:
				side=signf(rest.x-spot.x)
		body.position=body.position.move_toward(rest+Vector3.RIGHT*side*2.45,dt*6.7)

func set_doors(ids:PackedInt32Array):
	for idx in opened:
		if idx not in ids:
			var body=bodies[idx]
			body.position=body.get_meta("rest",body.position)
			body.collision_layer=8
	opened=ids.duplicate()

func fall_from_sky(idx:int,floor_y:float):
	drops[idx]=[floor_y+0.37,0.0]
	bodies[idx].position.y=floor_y+9.0

func advance_drops(dt:float):
	for idx in drops.keys():
		var body=bodies[idx]
		drops[idx][1]+=dt*9.81
		body.position.y-=dt*drops[idx][1]
		if body.position.y<=drops[idx][0]:
			body.position.y=drops[idx][0]
			drops.erase(idx)
