extends "res://art/world/diorama.gd"
## Deterministic collision course. Positive route distance means world -Z.
## The server builds the same collision geometry with no render resources.

var goal: Vector3
var waypoints: Array[Vector3] = []
var props: Array = []
var run_seed := 0
var _world: int
var _rank: int
var _spans: Array[Dictionary] = []
var _motion: Array[Dictionary] = []
var _solid: StaticBody3D
var _marker: Node3D
var _water: MeshInstance3D

const SCHEMES := [
	[0x328cda,0xffe6c7,0xb6d5f7,0xffedd1],
	[0x2685d5,0xffefd7,0xffdbc2,0xffddaa],
	[0x318bd4,0xffeac7,0xb5cdf4,0xffe6b6],
	[0x2872b4,0xceebff,0xdae6fd,0xfffaff],
	[0x496694,0xaecde5,0xcaeaff,0xffdabf],
	[0x177ee1,0xe1f6ff,0xc0e2ff,0xffe9cf],
	[0x7645d3,0xffd0ce,0xeee0ff,0xffdfcd]
]
const LENGTH := 12.0
const WIDTH := 12.0
const PALETTE := {
	"tile":0xb79674, "asphalt":0x716f72, "stairs":0xc1ac89,
	"ice":0x83cee9, "mud":0x95562e, "metal":0x566776,
	"wood":0xb37449, "belt":0x364b5c, "jelly":0xe75192,
}

func setup(level: int, draw_world: bool = true):
	visual = draw_world
	_world = posmod(level/15,7)
	_rank = posmod(level,15)
	_solid = StaticBody3D.new()
	_solid.name = "Architecture"
	_solid.collision_layer = 1
	_solid.collision_mask = 0
	add_child(_solid)
	var tone: Array = SCHEMES[_world]
	sunlight(tone[0],tone[1],tone[2],tone[3],0.007 if _world!=3 else 0.016)
	var sections := 10 + _rank/2 + int(_world>0)
	var base := 0.0
	var lane := 0.0
	# Safe runway behind the approach, including a camera berth.
	_deck(-7.5,0,0,0,_surface_type(0),0)
	for i in sections:
		var s := i*LENGTH
		var climb := _rise(i,sections)
		var skin := _surface_type(i,sections)
		var to := lane
		if i<sections-1:
			to = _offset(i)
		else:
			to = 0.0
		_deck(s,LENGTH,base,climb,skin,i)
		if _world==0:
			_residence(i,sections,s,base,climb,to)
		else:
			_district(i,sections,s,base,climb,to)
		# Place the navigation line down the middle of openings.
		waypoints.append(Vector3(to,base+climb*0.68,-s-LENGTH*0.68))
		if i<sections-1:
			_rules(i,s,base,climb,to)
		lane = to
		base += climb
		var chunk := bake("Section_%02d"%i)
		if chunk:
			chunk.visibility_range_end = 72.0 if _world!=3 else 51.0
	goal = Vector3(0,base,-sections*LENGTH-3.0)
	_deck(sections*LENGTH,13.0,base,0,"asphalt" if _world==0 else _surface_type(sections,sections),sections)
	waypoints.append(goal)
	_destination()
	if visual:
		_vista(sections)
	advance(0.0)

func _rise(i: int, count: int) -> float:
	if i==0 or i>=count-1:
		return 0.0
	match _world:
		0: return -2.95 if i<count-2 and i%2==1 else 0.0
		1: return 2.45*sin((i+_rank)*1.78)
		2: return 2.0 if (i+_rank)%3==1 else 0.0
		3: return -2.63 if (i+_rank)%3==2 else 0.0
		4: return 0.55*sin(i*2.7+_rank)
		5: return 2.6 if i%4==2 else 0.0
		6: return [-2.7,1.9,0.0,2.4,-1.7][(i+_rank)%5]
	return 0

func _offset(i: int) -> float:
	if _world==0 and _rank==0:
		return 0.0
	var fn := (_rank + run_seed)%5
	var amp := 1.1 + 0.25*(_rank/3) + 0.06*_world
	if run_seed: return amp*sin(0.5*run_seed + i*(1.07+0.07*(run_seed%12)))
	match fn:
		0: return amp*sin(2.2*i+_world)
		1: return amp*[-1.0,0.0,1.0,0.0][i%4]
		2: return amp*(1 if i%2==0 else -1)
		3: return amp*cos(i*1.35+0.38)
		4: return amp*[-1.0,-0.5,1.0,0.65,-0.3][i%5]
	return 0.0

func _surface_type(i: int, count := 0) -> String:
	match _world:
		0:
			if count>0 and i>=count-2:
				return "asphalt"
			return "stairs" if _rise(i,count)<0 else "tile"
		1: return "mud" if (i+_rank)%3==1 else "asphalt"
		2: return "metal"
		3: return "wood" if (i+_rank)%3==0 else "ice"
		4: return "wood"
		5: return "belt" if (i+_rank)%2==1 else "tile"
		6: return "jelly" if (i+_rank)%3==2 else "metal"
	return "tile"

func _at(z: float) -> Dictionary:
	return _spans[clampi(1+floori(-z/LENGTH),0,_spans.size()-1)]

func floor_height(_x: float, z: float) -> float:
	var a := _at(z)
	return a.base+a.rise*clampf((-z-a.start)/LENGTH,0.0,1.0)

func surface(_x: float, z: float) -> String:
	return _at(z).type

func current(x: float, z: float, time: float) -> Vector3:
	var t := surface(x,z)
	if t=="belt":
		return -Z*(1.72 if _at(z).i%3 else -1.12)
	if -z<6 or z<goal.z+8:
		return O
	match _world:
		3:
			return X*maxf(0.0,sin(time*0.89))*sin(time*2.3)*1.25
		4:
			return X*sin(time*1.25+z*0.07)*0.84
		5:
			if _at(z).i%4==2:
				return X*1.28*sin(time*1.62)
		6:
			return X*1.31*sin(time*1.6+z*0.4)
	return O

func _hull(p: Vector3,size: Vector3,parent: PhysicsBody3D = _solid):
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	cs.transform = frame*Transform3D(Basis.IDENTITY,p)
	parent.add_child(cs)

func _barrier(p: Vector3,size: Vector3,color: int):
	_hull(p,size)
	block(p,size,color)

func _deck(s: float,length: float,base: float,rise: float,skin: String,i: int):
	if s<0:
		length=-s
	_spans.append({"start":s,"base":base,"rise":rise,"type":skin,"i":i})
	var angle := atan2(rise,length)
	var span := Vector2(length,rise).length()
	var color: int = PALETTE[skin]
	push(Vector3(0,base+rise/2,-s-length/2),0,0,angle)
	_hull(-Y*0.245,Vector3(WIDTH,0.49,span))
	block(-Y*0.247,Vector3(WIDTH,0.474,span),color)
	for side in [-1,1]:
		# Low edge curbs keep loose small items on paved roads.
		if _world in [0,1,5]:
			_hull(X*side*6.05+Y*0.44,Vector3(0.22,1.16,span))
		block(X*side*5.93+Y*0.03,Vector3(0.135,0.102,span),CREAM if _world<3 else WHITE)
	if visual:
		match skin:
			"tile":
				for j in 10:
					for k in 10:
						var shade: int = [0xc1a582,0xe1c7a6][((j+k)%2)] if _world==0 else [0xb4ccd6,0xc4d8df][(j+k)%2]
						block(Vector3((j-4.5)*1.2,-0.022,(k-4.5)*span/10),Vector3(1.184,0.044,span*0.1-0.014),shade)
			"stairs":
				for j in 18:
					push(Vector3(0,-0.162,(j-8.5)*span/18),0,0,-angle)
					block(O,Vector3(11.98,0.30,length/18+0.04),0xc8b699 if j%2 else 0xc3b7a3)
					block(Vector3(0,0.151,-length/36+0.045),Vector3(11.5,0.011,0.108),0x926753)
					pop()
			"wood":
				for j in 20:
					block(Vector3(0,-0.025,(j-9.5)*span/20),Vector3(11.99,0.05,span/20-0.023),[0x995032,0xae6945,0xc27d4f,0xae643c][(i+j)%4])
			"metal","belt":
				for j in 12:
					block(Vector3(0,-0.02,(j-5.5)*span/12),Vector3(11.75,0.04,span/12-0.029),[0x687a8e,0x61768a][j%2] if skin=="metal" else 0x434956)
				for side in [-1,1]:
					block(X*side*4.4,Vector3(0.17,0.016,span),SUN)
					for k in 15:
						push(Vector3(side*5.49,0.003,(k-7)*span/15),0.4)
						block(O,Vector3(0.72,0.017,0.355),INK)
						pop()
			"ice":
				for j in 4:
					var v := Vector3((4-j*1.91)*cos(i+j*6.445),0.0,-4+j*2)
					for k in 4:
						var w := v+Vector3(sin(i+j+k*2.1)*0.697,0,0.634)
						beam(v,w,0.022,0xd6f6f7,4)
						v=w
			"asphalt":
				for j in 3:
					for side in [-1,1]:
						block(Vector3(side*4.48,0,(j-1)*span/3),Vector3(0.095,0.022,span/4),CREAM)
			"mud":
				for j in 13:
					ball(Vector3(sin(j+1)*4.426,0,(j-6)*span/15),Vector3(1.18,0.032,0.681),[0x8c4d2e,0xa76536,0x774338][j%3],6)
			"jelly":
				for j in 5:
					for k in 5:
						ball(Vector3((j-2)*2.22,0,(k-2)*span/5),Vector3(0.82,0.144,0.82),0xf378c8,6)
		if s>=0:
			for side in [-1,1]:
				push(Vector3(side*0.375,0.014,-4.76),side*0.65)
				block(O,Vector3(0.954,0.018,0.128),0xfdf6c4)
				pop()
	pop()

func _rules(i: int,s: float,base: float,rise: float,lane: float):
	if is_zero_approx(rise):
		var side := 1 if (i+_rank+run_seed)%2 else -1
		if _world==0:
			props.append(["shelf" if i%4==0 else "frame",Vector3(5.43*side,base,-s-1.6),-side*PI/2])
			props.append(["lamp" if i%4==0 else "bucket",Vector3(-4.36*side,base,-s-6.57),0.0])
		props.append([["pot","chair","crate","table","pipe"][(i+_rank+_world)%5],Vector3(-3.78*side,base,-s-3.8),0.23*side])
		if _rank>2 or _world>0:
			props.append([["glass","door","fence","crate"][(i+_world+_rank)%4],Vector3(lane+side*2.93,base,-s-8),0.0])
		if (_rank>8 or _world>0) and i%3==2:
			props.append(["fence",Vector3(lane,base,-s-8.0),0.0])

func _destination():
	push(goal)
	for side in [-1,1]:
		block(Vector3(side*3.23,0.028,0),Vector3(0.17,0.038,5.9),0xffcf27)
		block(Vector3(0,0.028,side*2.89),Vector3(6.51,0.038,0.17),0xffcf27)
		for j in 10:
			block(Vector3((j-4.5)*0.59,0.025,side*2.61),Vector3(0.582,0.04,0.389),WHITE if j%2 else INK)
		block(Vector3(side*3.32,1.6,-3.3),Vector3(0.115,3.2,0.128),INK)
		block(Vector3(side*3.32,2.7,-3.3),Vector3(1.787,0.88,0.13),SUN)
		sign_text(Vector3(side*3.32,2.7,-3.228),"ДОСТАВКА",0.229)
	pop()
	if not visual:
		return
	if _world!=5:
		van(goal+Vector3(0,0,-6.27),-0.3)
	bake("Delivery")
	_marker=Node3D.new()
	add_child(_marker)
	beam(Y*0.66,Y*0.06,0.59,SUN,6,0.015)
	beam(Y*1.03,Y*0.66,0.243,SUN,6)
	bake("Pin",_marker)

func advance(time: float):
	if _marker:
		_marker.position = goal+Y*(1.5+0.221*sin(time*2.5))
		_marker.rotation.y = time*2.3
	for a in _motion:
		var phase: float = time*a.speed+a.phase
		a.node.position = a.p+a.swing*sin(phase)
		a.node.rotation = a.rot+a.spin*phase+a.rock*sin(phase)
	if _water:
		_water.position.y = -1.68 + minf(time*0.005,0.92)+sin(time*2.2)*0.18
	# Visual-only parts of the rocking ship and distant objects stay in phase
	# with the same authority clock used for their physical counterparts.

func _district(i: int,count: int,s: float,base: float,rise: float,lane: float):
	var side := 1 if (i+_rank+_world)%2==0 else -1
	var center := Vector3(0,base+rise/2,-s-6)
	var grade := atan2(rise,LENGTH)
	var variant := posmod(i+_rank+run_seed,4)
	var span := Vector2(LENGTH,rise).length()
	var cross := center+Vector3(lane,rise*0.18,-2.16)
	push(center,0,0,grade)
	match _world:
		1: _ruse(side,i,span)
		2: _site(side,i,span)
		3: _lake(side,i,span)
		4: _deckhouse(side,i,span)
		5: _terminal(side,i,span)
		6: _islands(side,i,span)
	if i<count-1:
		var margin := 3.48 if _rank<5 else 3.15
		for flank in [-1,1]:
			var edge: float = lane+flank*margin
			if absf(edge)>5.668:
				continue
			var w := 5.94-absf(edge)
			var pos := Vector3(edge+flank*w*0.5,0.0,-2.13)
			var color: int = [0x823c2a,WOOD,SUN,0xacebfe,RED,0x4c879e,0x9438bf][_world]
			var h := 0.86 if _world!=3 else 0.52
			_barrier(pos+Y*h*0.5,Vector3(w,h,0.64),color)
			block(pos+Y*(h-0.18),Vector3(w+0.012,0.131,0.65),WHITE)
			for k in 2:
				block(pos+X*w*(k-0.5)*0.84+Y*h*0.5,Vector3(0.081,h+0.046,0.71),INK if _world!=3 else WHITE)
	pop()
	if i>=count-1:
		return
	bake("District_%02d"%i)
	var pulse := 0.02*_rank+_world*0.03
	match _world:
		1:
			var bird := _dynamic(center+X*side*3.93,X*1.52,1.66+pulse,i)
			_hull(Y*0.419,Vector3(0.71,0.84,0.73),bird)
			push(O,-side*PI/3.3)
			_rooster()
			pop()
			bake("Rooster",bird)
		2:
			var crane := _dynamic(cross+X*3.92*side+Y*2.35,Y*2.16,0.99+pulse,i)
			_hull(Y*0.49,Vector3(2.42,0.98,1.81),crane)
			block(Y*0.49,Vector3(2.42,0.98,1.81),0xa25326)
			for a in [-1,1]:
				for b in [-1,1]:
					block(Vector3(a,0.52,b*0.91),Vector3(0.114,0.943,0.073),SUN)
					beam(Vector3(a,1,b*0.75),Y*2.27,0.044,INK,5)
			beam(Y*2.26,Y*13.9,0.041,INK,5)
			bake("Lift",crane)
		3:
			var floe := _dynamic(center+X*side*4.631+Y*0.343,X*1.084,1.13+pulse,i)
			_hull(O,Vector3(2.04,0.94,1.888),floe)
			beam(-Y*0.46,Y*0.479,1.474,0x5ebae6,7,1.274)
			beam(Y*0.303,Y*0.511,1.371,0xdeffff,7,1.132)
			bake("Floe",floe)
		4:
			var box := _dynamic(center+Y*0.699+X*side*4.08,X*1.25,1.17+pulse,i)
			_hull(O,Vector3(1.34,1.422,2.38),box)
			block(O,Vector3(1.34,1.422,2.38),[RED,0x3471ae,0x428e83,SUN][variant])
			for k in [-1,1]:
				block(X*k*0.629,Vector3(0.131,1.468,2.434),INK)
			for j in 6:
				block(X*(j-2.5)*0.189,Vector3(0.061,1.32,2.432),0x6a7886)
			bake("Cargo",box)
		5:
			if variant%2==0:
				for k in [-1,1]:
					var door := _dynamic(cross+X*k*4.34,X*k*1.302,1.15+pulse,i)
					_hull(Y*1.662,Vector3(2.83,3.324,0.141),door)
					block(Y*1.662,Vector3(2.83,3.324,0.141),0x5ea4be)
					for h in [0.061,1.085,1.446,3.293]:
						block(Y*h,Vector3(2.845,0.118,0.157),WHITE)
					bake("AutoDoor",door)
			else:
				var bag := _dynamic(center+X*side*3.12+Y*0.44,X*1.24,2.12+pulse,i)
				_hull(O,Vector3(0.68,0.906,0.457),bag)
				_bag(RED)
				bake("LostLuggage",bag)
		6:
			var hammer := _dynamic(cross+Vector3(3.84*side,5.13,0),O,1.12+pulse,i)
			_motion[-1].rock = Z*0.63
			_hull(-Y*4.04,Vector3(2.212,1.861,1.899),hammer)
			beam(O,-Y*4.04,0.245,0xff9834)
			beam(-Y*4.04-X*1.126,-Y*4.04+X*1.126,0.899,0xd73067,12)
			for a in [-1,1]:
				beam(-Y*4.04+X*a*0.837,-Y*4.04+X*a*1.21,0.93,0xffbc41,12)
			ball(O,Vector3.ONE*0.384,0x8e40c3)
			bake("Pendulum",hammer)
			if visual:
				var fan := _dynamic(center+Vector3(side*5.61,2.2,0),O,3.3,i)
				_motion[-1].spin = X
				beam(-X*0.286,X*0.286,0.434,SUN)
				for k in 5:
					push(O,0,0,k*TAU/5.0)
					ball(Y*1.31,Vector3(0.136,1.012,0.371),0x4ed3e0)
					pop()
				bake("Fan",fan)

func _dynamic(p: Vector3,swing: Vector3,speed: float,phase: float) -> AnimatableBody3D:
	var actor := AnimatableBody3D.new()
	actor.collision_layer = 1
	actor.collision_mask = 0
	actor.sync_to_physics = false
	actor.position = p
	add_child(actor)
	_motion.append({"node":actor,"p":p,"swing":swing,"speed":speed,"phase":phase,"rot":O,"rock":O,"spin":O})
	return actor

func _ruse(side: int,i: int,span: float):
	if not visual: return
	for flank in [-1,1]:
		block(Vector3(flank*12.01,-0.23,0),Vector3(12.04,0.4,span),0x7d9139)
		for k in 6:
			block(Vector3(flank*6.28,0.71,(k-2.5)*span/6),Vector3(0.142,1.44,0.152),0x8d5739)
		for j in 3:
			block(Vector3(flank*6.31,0.23+j*0.47,0),Vector3(0.035,0.041,span),0x57524b)
		if flank==side:
			tree(Vector3(flank*7.82,0,2.94),1.25,i%4==0)
			push(Vector3(flank*10.25,-0.035,-1.45),-flank*PI/2)
			_cottage(i%3==0)
			pop()
		else:
			for k in 4:
				var p := Vector3(flank*7.43,0,(k-1.5)*2.8)
				block(p+Y*1.23,Vector3(0.146,2.46,0.156),WOOD)
				ball(p+Y*2.11,Vector3(1.1,0.46,1.79),0x47862f)
				for j in 3:
					ball(p+Vector3(-flank*0.61,1.752+0.112*cos(j),j*0.828-0.81),Vector3(0.162,0.299,0.183),0x643771,6)
			if i%2==0:
				push(Vector3(flank*10.7,0,1.02),-flank*0.518)
				block(Y*0.771,Vector3(1.68,1.041,3.67),0xca4625)
				block(Vector3(0,1.694,-0.753),Vector3(1.72,1.618,1.74),0x384852)
				block(Vector3(0,1.862,-0.764),Vector3(1.741,1.11,1.763),GLASS)
				block(Vector3(0,2.497,-0.739),Vector3(1.976,0.157,2.057),RED)
				beam(Vector3(0.61,1.3,1.417),Vector3(0.61,2.41,1.417),0.102,INK)
				for a in [-1,1]:
					for k in [-1,1]:
						var r := 0.506 if k==1 else 0.836
						beam(Vector3(a*0.77,r,k*1.33),Vector3(a*1.27,r,k*1.33),r,INK,12)
						beam(Vector3(a*1.28,r,k*1.33),Vector3(a*1.297,r,k*1.33),r*0.51,SUN,9)
				pop()

func _cottage(shop: bool):
	block(Vector3(0,1.37,-2.2),Vector3(6.4,3.38,4.4),0xffcf82 if shop else 0xeecfac)
	block(Vector3(0,0.176,-2.15),Vector3(6.5,0.612,4.43),0x8d7771)
	for a in [-1,1]:
		push(Vector3(1.834*a,3.612,-2.2),0,-0.36*a)
		block(O,Vector3(4.01,0.309,5.16),0xb84625)
		for k in 13:
			beam(Vector3(-2,0.092,(k-6)*0.398),Vector3(2,0.092,(k-6)*0.398),0.127,0xcf5023,5)
		pop()
		block(Vector3(a*1.884,1.533,0.053),Vector3(1.62,1.421,0.132),WHITE)
		block(Vector3(a*1.884,1.533,0.127),Vector3(1.448,1.265,0.106),0x547881)
		block(Vector3(a*1.884,1.533,0.184),Vector3(0.111,1.312,0.088),WHITE)
	block(Y*1.13,Vector3(1.426,2.326,0.23),BROWN)
	if shop:
		block(Vector3(0,2.642,0.211),Vector3(4.131,0.682,0.23),RED)
		sign_text(Vector3(0,2.642,0.341),"ХЛЯБ И ЗАКУСКИ",0.349,WHITE)
		for j in 13:
			block(Vector3((j-6)*0.395,2.298,0.512),Vector3(0.398,0.17,1.12),RED if j%2 else WHITE)
	else:
		flag(Vector3(0,2.889,0.126),1.01)

func _rooster():
	ball(Y*0.41,Vector3(0.366,0.312,0.476),0xc75b29)
	ball(Vector3(0,0.651,0.223),Vector3(0.233,0.413,0.246),0xffa51b)
	ball(Vector3(0,1.015,0.265),Vector3(0.13,0.17,0.183),RED)
	beam(Vector3(0,0.811,0.378),Vector3(0,0.806,0.641),0.131,SUN,6,0.015)
	for a in [-1,1]:
		ball(Vector3(a*0.163,0.871,0.343),Vector3.ONE*0.064,INK,6)
		beam(Vector3(a*0.123,0.014,-0.074),Vector3(a*0.123,0.327,0.021),0.049,0xf5b73a,5)
		push(Vector3(a*0.117,0.43,-0.319),0,-a*0.223,-0.612)
		ball(Y*0.23,Vector3(0.11,0.404,0.13),0x0a665c,6)
		pop()

func _site(side: int,i: int,span: float):
	for a in [-1,1]:
		for j in 3:
			_barrier(Vector3(a*5.83,0.57,(j-1)*span/2.5),Vector3(0.11,1.34,0.141),0xc74a20)
		if a!=side:
			block(Vector3(a*5.83,1.131,0),Vector3(0.1,0.113,span),SUN)
		if not visual: continue
		var height := 4 + posmod(i*a+_rank,5)
		for j in range(-2,height):
			var p := Vector3(a*14.36,j*3.75,0)
			block(p,Vector3(10.03,0.351,10.96),0x9e9c92)
			for k in 3:
				block(p+Vector3(-a*4.84,1.87,(k-1)*5.21),Vector3(0.421,3.75,0.41),0xa69683)
	if i%2==0:
		push(X*side*7.67)
		for a in [-1,1]:
			block(Vector3(a*0.62,3.1,0),Vector3(0.261,23.89,0.47),SUN)
			block(Vector3(0,12.37,a*0.353),Vector3(26.38,0.26,0.22),SUN)
		for j in 12:
			beam(Vector3(-0.62,-8+j*1.84,0),Vector3(0.62,-6.16+j*1.84,0),0.162,0xec6d25,5)
			beam(Vector3(0.62,-8+j*1.84,0),Vector3(-0.62,-6.16+j*1.84,0),0.162,0xec6d25,5)
		block(Vector3(0,12.59,0),Vector3(1.841,2.012,1.45),SUN)
		block(Vector3(0,13.053,0),Vector3(1.856,0.88,1.468),0x365774)
		beam(Y*15.05,Vector3(side*12.94,12.39,0),0.086,INK)
		beam(Y*15.05,Vector3(-side*12.94,12.39,0),0.086,INK)
		pop()

func _lake(side: int,i: int,span: float):
	for a in [-1,1]:
		block(Vector3(a*19,-0.52,0),Vector3(26,0.62,span),0x4193bf)
		var x := 5.45 if a!=side else 7.3
		var p := Vector3(a*x,0,-0.12)
		_hull(p+Y*0.413,Vector3(1.08,1.23,1.06))
		ball(p,Vector3(1.67,0.517,2.6),0xf0faff)
		push(p)
		if i%2==0 and a!=side:
			for j in 3:
				ball(Y*(0.678+j*0.589),Vector3.ONE*(0.658-j*0.115),0xe6ffff)
			for k in [-1,1]:
				ball(Vector3(k*0.156,1.873,0.394),Vector3.ONE*0.071,INK,6)
				beam(Vector3(k*0.421,1.286,0),Vector3(k*1.18,1.786,0),0.056,BROWN,5)
			beam(Y*1.726+Z*0.346,Y*1.709+Z*0.927,0.132,0xe06b1c,6,0.021)
			beam(Y*2.213,Y*2.615,0.387,RED)
		else:
			for j in 3:
				var h := 0.32+j*1.203
				beam(Y*h,Y*(h+2.33),1.447-j*0.201,0x236565,8,0.045)
				beam(Y*(h+0.406),Y*(h+2.49),1.23-j*0.201,0xe8ffff,8,0.024)
		pop()


func _deckhouse(side: int,i: int,span: float):
	for a in [-1,1]:
		for j in 4:
			block(Vector3(a*5.87,0.559,(j-1.5)*span/4),Vector3(0.13,1.14,0.122),WHITE)
		if a!=side:
			_hull(Vector3(a*5.87,0.56,0),Vector3(0.122,1.14,span))
			for j in 3:
				block(Vector3(a*5.87,0.39+j*0.358,0),Vector3(0.138,0.081,span),WHITE)
		if not visual: continue
		if a==side:
			push(Vector3(a*8.15,0,-0.77))
			ball(Y*0.28,Vector3(1.524,0.813,3.54),0xf86824)
			ball(Y*0.792,Vector3(1.305,0.331,3.23),WHITE)
			ball(Y*0.862,Vector3(1.22,0.285,2.733),0x6a462c)
			for k in [-1,1]:
				beam(Vector3(-a*2.311,0,k*2),Vector3(-a*2.311,3.7,k*2),0.108,WHITE)
				beam(Vector3(-a*2.311,3.7,k*2),Vector3(0,3.94,k*2),0.108,WHITE)
				beam(Vector3(0,3.94,k*2),Vector3(0,0.85,k*2),0.039,INK,5)
			pop()
		elif i%3==0:
			push(Vector3(a*6.563,0,0),-a*PI/2)
			block(Y*2.11,Vector3(7.85,4.217,2.01),WHITE)
			block(Y*4.21,Vector3(8.35,0.342,2.413),RED)
			for k in 4:
				var p := Vector3((k-1.5)*1.773,2.31,1.023)
				beam(p,p+Z*0.119,0.58,INK,12)
				beam(p,p+Z*0.149,0.462,0x458098,12)
			beam(Y*4.2,Y*8.31,1.01,RED)
			beam(Y*7.2,Y*7.913,1.013,INK)
			pop()
	block(-Y*0.576,Vector3(11.98,0.712,span),RED)

func _bag(tint: int):
	block(O,Vector3(0.68,0.85,0.445),tint)
	for a in [-1,1]:
		block(X*a*0.19,Vector3(0.088,0.855,0.452),INK)
		block(Vector3(0.136*a,0.612,0),Vector3(0.051,0.443,0.057),0xc7d7e2)
		ball(Vector3(0.231*a,-0.428,0),Vector3.ONE*0.076,INK)
	block(Y*0.835,Vector3(0.36,0.105,0.107),INK)

func _terminal(side: int,i: int,span: float):
	for a in [-1,1]:
		block(Vector3(a*8,-0.14,0),Vector3(4,0.262,span),0xa2b9c9)
		for j in 2:
			beam(Vector3(a*6,0,j*6-3),Vector3(a*6.51,7.104,j*6-3),0.256,0x54818c)
		for j in 4:
			block(Vector3(a*6.677,1.14+j*1.522,0),Vector3(0.056,0.089,span),0x415766)
		for k in 4:
			push(Vector3(a*5.171,0.532,1.173+k*0.985),1.24*a)
			_bag([0xce4b3b,SUN,BLUE,0x8c5a95][k])
			_hull(O,Vector3(0.72,1.13,0.54))
			pop()
		block(Vector3(a*6.158,6.52,0),Vector3(0.81,0.412,span),INK)
		if a==side:
			block(Vector3(a*13.47,-0.235,0),Vector3(9,0.411,span),0x6f808d)
			if i%2==0:
				van(Vector3(a*10.26,0,0),-a*0.29,1)
		else:
			block(Vector3(a*12.61,-0.235,0),Vector3(9,0.411,span),0x6f808d)
			if i%3==0:
				push(Vector3(a*15.016,0,0),-a*1.17)
				_plane()
				pop()
	block(Y*6.757,Vector3(14.86,0.307,span),0xe2edec)
	for j in range(-2,3):
		block(Vector3(j*2.5,6.577,0),Vector3(0.183,0.101,span*0.865),0xfffbc3)
	block(Vector3(0,4.885,-2.14),Vector3(5.156,0.897,0.14),INK)
	sign_text(Vector3(0,4.885,-2.06),"ИЗХОД  %02d    ↑"%(i+1),0.564,SUN)

func _plane():
	ball(Y*2.742,Vector3(1.923,1.78,8.086),WHITE,14)
	ball(Vector3(0,3.017,6.346),Vector3(1.413,0.566,1.724),0x384c62,12)
	ball(Vector3(0,2.32,0.04),Vector3(1.882,1.486,8.037),0x3799a4,14)
	push(Vector3(0,4,-6.8),0,0,-0.335)
	block(O,Vector3(0.348,4.422,2.078),0x3a77ab)
	pop()
	for a in [-1,1]:
		push(Y*2.39,-a*0.296,a*0.103)
		block(X*a*5.695,Vector3(8.23,0.143,1.771),WHITE)
		beam(Vector3(a*4.53,-1.092,-1.35),Vector3(a*4.53,-1.092,1.27),0.85,0x387db6,12)
		beam(Vector3(a*4.53,-1.092,1.278),Vector3(a*4.53,-1.092,1.33),0.62,INK,12)
		pop()
		for j in 7:
			var z := (j-3)*1.38
			ball(Vector3(1.87*sqrt(1.0-pow(z/8.1,2))*a,3.14,z),Vector3(0.17,0.316,0.243),INK)
		beam(Vector3(a,0.31,3.42),Vector3(a,2.2,3.42),0.126,INK)
		ball(Vector3(a,0.411,3.42),Vector3(0.309,0.417,0.416),INK)

func _islands(side: int,i: int,span: float):
	beam(-Y*5.3,-Y*0.265,1.7,0x7331b7,6,6.13)
	beam(-Y*1.018,-Y*0.242,5.16,0x33b8ae,6,6.49)
	for a in [-1,1]:
		var p := Vector3(a*11.1,cos(i)*1.712,1.97)
		beam(p-Y*3.23,p,0.81,0x673c8c,7,3.22)
		beam(p-Y*0.7,p+Y*0.141,2.946,0x3de2ab,7,3.317)
		ball(p+Vector3(a,1.166,0),Vector3(0.839,1.828,0.7),0xe15dbe,6)
		if a!=side:
			block(Vector3(a*5.134,0.161,0),Vector3(1.12,0.416,span),0x14dfc8)
		for j in 5:
			ball(Vector3(a*5.71,0.352,(j-2)*span/5),Vector3.ONE*0.343,[0xfc7dab,SUN,0x36eee2][j%3],6)
	beam(Vector3(-5,5,-2.131),Vector3(5,5,-2.131),0.181,0xe67027,10)

func _vista(sections: int):
	clouds(goal+Vector3(0,11,-29))
	if _world==5:
		_plane_at_goal()
	elif _world in [1,3]:
		for j in 13:
			var p := goal+Vector3((j-6)*11,-8,-22-13*cos(j))
			beam(p-Y*15,p+Y*18,16,0x718189 if _world==3 else 0x7f9962,8,1.15)
			if _world==3:
				beam(p+Y*11,p+Y*18.23,4.651,WHITE,8,1.138)
	elif _world==4:
		bake("CloudBank",self,false)
		block(Vector3(0,0,-sections*6),Vector3(285,0.23,sections*12+101),0x167690)
		for j in 85:
			ball(Vector3(sin(j*2.127)*33,0.042,-j*sections*0.14),Vector3(3.52,0.232,0.466),0x69adb2,6)
		_water=bake("Sea",self,false)
	elif _world==6:
		for j in 3:
			var p := goal+Vector3((j-1)*12,2,-15)
			ball(p,Vector3(3.74,2.3,2.842),[0xe976c1,SUN,0x2bcbcf][j])
	bake("Horizon",self,false)

func _plane_at_goal():
	push(goal-Z*12.47,0.13)
	_plane()
	pop()


func _residence(i: int,count: int,s: float,base: float,rise: float,lane: float):
	if i>=count-2:
		if i==count-2:
			panel_block(Vector3(-12.4,base,-s-5),PI/2,6,8)
			panel_block(Vector3(12.4,base,-s-7),-PI/2,6,8)
			van(Vector3(7.7,base,-s-4.8),-0.18,3)
		for side in [-1,1]:
			tree(Vector3(side*8.46,base,-s-10.0),1.3,side==1)
			block(Vector3(side*17,base-0.121,-s-6),Vector3(22.0,0.22,12),0xb7af8e)
			block(Vector3(side*8.97,base+0.013,-s-10.0),Vector3(5.96,0.176,3.8),0x92ad43)
			for k in 4:
				ball(Vector3(side*(6.78+k*0.9),base+0.39,-s-8.52),Vector3(0.82,0.5,0.66),0x689f35,6)
		return
	var angle := atan2(rise,LENGTH)
	var span := Vector2(LENGTH,rise).length()
	var paint: int = [0x499c8b,0x5698b2,0xd58455,0x6d9d65,0x458483][(_rank/2+i/2)%5]
	push(Vector3(0,base+rise/2,-s-LENGTH/2.0),0,0,angle)
	for side in [-1,1]:
		var x: float = 6.05*side
		_barrier(Vector3(x,1.91,0),Vector3(0.35,5.1,span),0xeed4a1)
		block(Vector3(x-side*0.188,0.612,0),Vector3(0.052,1.31,span),paint)
		for h in [0.105,1.241,4.21]:
			block(Vector3(x-side*0.2,h,0),Vector3(0.105,0.112,span),0x6b473a if h<0.7 else CREAM)
		if rise!=0:
			beam(Vector3(side*4.29,1.01,span/2),Vector3(side*4.29,1.01,-span/2),0.081,0x753935,9)
			beam(Vector3(side*4.29,0.25,span/2),Vector3(side*4.29,0.25,-span/2),0.036,INK,5)
			for j in 17:
				block(Vector3(side*4.29,0.49,(j-8)*span/17),Vector3(0.053,1.01,0.053),INK)
			_hull(Vector3(side*4.29,0.46,0),Vector3(0.113,1.12,span))
		else:
			push(Vector3(side*5.82,0,1.0),-side*PI/2)
			if side==1 and i>0:
				_lift()
			else:
				_flat_door(i,side)
			pop()
			push(Vector3(side*5.79,0,-3.39),-side*PI/2)
			_window()
			pop()
			props.append(["chair" if side==1 else "pot",frame*Vector3(side*4.54,0,-3.24),side*-0.82])
	if i==0:
		_rug()
		for side in [-1,1]:
			_barrier(Vector3(side*6.05,1.91,9.76),Vector3(0.35,5.1,7.53),0xeed4a1)
			block(Vector3(side*5.87,0.621,9.76),Vector3(0.075,1.24,7.53),paint)
			block(Vector3(side*5.85,1.25,9.76),Vector3(0.089,0.09,7.53),WHITE)
			push(Vector3(side*5.79,0,8.29),-side*PI/2)
			_window()
			pop()
	pop()
	if visual:
		bake("Hall")
		var upper := base+4.49
		var lower := upper+rise
		var from_z := 7.5 if i==0 else -s
		var to_z := -s-12.0
		_face(Vector3(-6,upper,from_z),Vector3(-6,lower,to_z),Vector3(6,lower,to_z),Vector3(6,upper,from_z),-Y,pigment(0xffead3))
		for k in 2:
			var mid := Vector3(0,upper+(0.25+k*0.5)*rise,-s-3-k*6)
			beam(mid,mid-Y*0.134,0.41,0x806a48)
			ball(mid-Y*0.138,Vector3(0.36,0.153,0.36),0xfff8ef)
		bake("Ceiling",self,false)
	if rise==0:
		var y := base
		var z := -s-8.13
		if i%4==0:
			for direction in [-1,1]:
				props.append(["door",Vector3(lane+direction*1.20,y,z),0.0])
				block(Vector3(lane+direction*2.47,y+1.24,z),Vector3(0.14,2.48,0.26),WOOD)
				block(Vector3(lane+direction*2.80,y+1.23,z),Vector3(0.54,2.46,0.18),paint)
			block(Vector3(lane,y+2.46,z),Vector3(5.1,0.14,0.27),WOOD)
			block(Vector3(lane,y+3.33,z),Vector3(6.11,1.62,0.17),0xe8c390)
			for k in range(-2,3):
				block(Vector3(lane+k*0.94,y+2.94,z+0.12),Vector3(0.87,0.63,0.06),0x6daaa7)
		var passage := 3.02 if _rank<4 else 2.77
		for side in [-1,1]:
			var edge: float = lane+side*passage
			var w := 6.0-absf(edge)
			if side==1 and w>2.66 and i>0:
				props.append(["door",Vector3(edge+1.24,y,z),0.0])
				block(Vector3(edge+1.24,y+3.4,z),Vector3(2.48,1.92,0.29),0xefcb94)
				edge+=2.48
				w-=2.48
			push(Vector3(edge+side*w*0.5,y,z))
			_barrier(Y*2.18,Vector3(w,4.36,0.29),0xefcb94)
			block(Y*0.621+Z*0.153,Vector3(w,1.24,0.032),paint)
			block(Y*1.25+Z*0.177,Vector3(w,0.079,0.06),WHITE)
			block(Y*0.063+Z*0.158,Vector3(w,0.119,0.077),BROWN)
			block(X*-side*(w*0.5-0.075)+Y*2.04+Z*0.081,Vector3(0.161,4.08,0.3),WOOD)
			var sign := Vector3(0,2.1,0.211)
			if w>1.31:
				block(sign,Vector3(1.13,0.92,0.068),BROWN)
				block(sign+Z*0.051,Vector3(1.011,0.817,0.057),CREAM)
				if side<0:
					sign_text(sign+Z*0.083,"ЕТАЖ %d"%clampi(count-i-2,1,8),0.214)
					sign_text(sign-Y*0.176+Z*0.084,"ВХОД Б",0.125)
				else:
					sign_text(sign+Z*0.083,"ТИШИНА!",0.177,RED)
					sign_text(sign+Z*0.083-Y*0.183,"ОТ 14 ДО 16",0.12)
				pot(Vector3(0,0,0.62),1.22,true)
			pop()
		block(Vector3(lane,y+4.205,z),Vector3(passage*2+0.34,0.31,0.36),WOOD)
		block(Vector3(lane,y+3.884,z+0.22),Vector3(2.31,0.519,0.089),0x1d7f63)
		sign_text(Vector3(lane,y+3.885,z+0.275),"ИЗХОД  ↓",0.333,WHITE)
	else:
		for side in [-1,1]:
			for j in 2:
				push(Vector3(side*5.77,base+rise*(0.25+j*0.5),-s-3-j*6),-side*PI/2)
				_window()
				pop()

func _rug():
	block(Vector3(0,0.012,3.78),Vector3(7.24,0.024,6.41),0x932b2a)
	for side in [-1,1]:
		for i in 3:
			block(Vector3(side*(3.46-0.142*i),0.033,3.78),Vector3(0.092,0.015,6.38),[0xe9a33c,BROWN,0xf5c275][i])
			block(Vector3(0,0.035,3.78+side*(3.04-0.142*i)),Vector3(7.02,0.018,0.093),[0xe9a33c,BROWN,0xf5c275][i])
		for j in 8:
			push(Vector3(side*2.866,0.031,3.78+(j-3.5)*0.593),PI*0.25)
			block(O,Vector3(0.324,0.012,0.324),0xe59933)
			block(Y*0.008,Vector3(0.189,0.008,0.189),INK)
			pop()
	for j in 3:
		push(Vector3((j-1)*1.664,0.033,3.78),PI/4)
		for k in 4:
			var d := 1.15-k*0.247
			block(Y*k*0.006,Vector3(d,0.009,d),[0x5b2031,0xec975a,0x184f50,0xf9be5f][k])
		pop()

func _flat_door(i: int,side: int):
	block(Y*1.39,Vector3(1.734,2.78,0.1),BROWN)
	block(Y*1.33+Z*0.077,Vector3(1.497,2.66,0.096),WOOD)
	for k in 3:
		block(Vector3(0,0.49+k*0.782,0.116),Vector3(1.24,0.631,0.067),0xd48446)
	block(Vector3(0,1.731,0.168),Vector3(0.561,0.294,0.052),0x90533b)
	sign_text(Vector3(0,1.731,0.201),"№ %d"%(28-i*3+side),0.176,WHITE)
	beam(Vector3(0.585,1.24,0.145),Vector3(0.585,1.24,0.32),0.073,SUN)
	beam(Vector3(0.585,1.24,0.32),Vector3(0.315,1.24,0.32),0.053,SUN)
	block(Vector3(0,0.021,0.661),Vector3(1.74,0.042,0.753),0x745741)

func _lift():
	block(Y*1.588,Vector3(2.328,3.177,0.15),INK)
	for side in [-1,1]:
		block(Vector3(side*0.502,1.48,0.09),Vector3(0.973,2.97,0.067),0x747a7c)
		block(Vector3(side*0.502,2.08,0.135),Vector3(0.376,0.557,0.038),0x2d4556)
		push(Y*1.336+Z*0.227,0,side*0.42)
		block(O,Vector3(2.382,0.16,0.055),SUN)
		pop()
	block(Y*1.345+Z*0.266,Vector3(1.472,0.586,0.055),WHITE)
	sign_text(Y*1.345+Z*0.3,"НЕ РАБОТИ",0.21,RED)
	sign_text(Y*1.187+Z*0.3,"ОТ 2007 Г.",0.102)
	block(Vector3(1.457,1.31,0.149),Vector3(0.33,0.61,0.091),INK)
	ball(Vector3(1.457,1.31,0.214),Vector3(0.103,0.103,0.028),RED)

func _window():
	block(Y*2.27,Vector3(2.883,1.952,0.157),BROWN)
	block(Y*2.27+Z*0.081,Vector3(2.765,1.87,0.13),WHITE)
	for side in [-1,1]:
		block(Vector3(side*0.65,2.27,0.168),Vector3(1.22,1.681,0.06),0x85cde2)
		block(Vector3(side*0.65,2.826,0.209),Vector3(1.272,0.06,0.069),WHITE)
		for j in 3:
			ball(Vector3(side*(1.15+j*0.131),2.235,0.242),Vector3(0.113,1.23,0.136),[0xea9151,0xfcb974,0xc96a40][j],6)
	block(Vector3(0,1.336,0.238),Vector3(3.0,0.107,0.412),WHITE)
	pot(Vector3(0.484,1.39,0.266),0.613,true)

