extends Node3D
# A stable index identifies each prop on the server and both clients.
const DATA = {
	"door":["Врата",120,Vector3(2.4,2.4,0.15),"884229","wood"],
	"glass":["Прозорец",80,Vector3(2.0,1.9,0.09),"88dcea","glass"],
	"fence":["Ограда",200,Vector3(2.7,1.25,0.16),"aa673e","wood"],
	"pot":["Саксия",22,Vector3(0.55,0.81,0.55),"d75d32","pot"],
	"table":["Маса",93,Vector3(1.38,0.81,0.87),"98502a","wood"],
	"chair":["Стол",35,Vector3(0.61,1.04,0.61),"ed982b","wood"],
	"crate":["Кашон",18,Vector3(0.78,0.74,0.78),"c38145","wood"],
	"pipe":["Спукана тръба",56,Vector3(0.24,1.3,0.24),"8d9ea2","water"]
}
var bodies:Array = []
var destroyed := PackedInt32Array()
var scraps:Array = []
var materials := {}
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
	parent.add_child(mesh)
	return mesh

func put(kind:String,at:Vector3,yaw:float):
	var body := StaticBody3D.new()
	body.collision_layer=8
	body.collision_mask=0
	var dims:Vector3=DATA[kind][2]
	body.set_meta("prop",kind)
	body.set_meta("id",bodies.size())
	body.position=at+Vector3.UP*dims.y*0.5
	body.rotation.y=yaw
	bodies.append(body)
	add_child(body)
	var hull := CollisionShape3D.new()
	hull.shape=BoxShape3D.new()
	hull.shape.size=dims
	body.add_child(hull)
	if not visual: return
	var paint:String = DATA[kind][3]
	match kind:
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

func smash(idx:int):
	if idx in destroyed: return
	destroyed.append(idx)
	var body = bodies[idx]
	body.collision_layer=0
	body.visible=false
	if not visual: return
	var kind=body.get_meta("prop")
	var shade:String = "37c6fa" if kind=="pipe" else DATA[kind][3]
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
		bit.get_child(1).material_override=materials[shade]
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

