extends RefCounted

const Tailor := preload("res://art/actors/tailor.gd")
const BONES := [
	"Pelvis", "Spine", "Belly", "Neck", "Head", "Eyes", "Quiff",
	"Thigh.L", "Shin.L", "Foot.L", "Thigh.R", "Shin.R", "Foot.R",
	"Arm.L", "Forearm.L", "Hand.L", "Arm.R", "Forearm.R", "Hand.R", "Bag",
	"Eyewear", "Sandal", "Mouth", "Brows"
]
const PARENTS := [-1,0,1,1,3,4,4,0,7,8,0,10,11,1,13,14,1,16,17,1,4,9,4,4]
const GOLD := Color("ffbf30")
const INK := Color("211831")
const WHITE := Color("fff7e2")
const RED := Color("ee4439")
const BLUE := Color("275dab")
const MINT := Color("3ec495")
const BABY := Color("92defa")
var g := Tailor.new()
var id:int
var outfit:int
var p:Array[Vector3] = []
var hip:float
var height:float
var torso:float
var shoulder:float
var depth:float
var spread:float
var arm:float
var leg:float
var skin:Color
var shadow:Color
var top:Color
var trouser:Color
var trim:Color
var hair:Color
var head:Vector3

func _init(who:int, costume:int):
	id = who
	outfit = costume
	hip = [0.63,0.785,0.98,0.695][id]
	height = [1.12,1.395,1.55,1.145][id]
	torso = [0.471,0.49,0.218,0.264][id]
	shoulder = [0.406,0.46,0.227,0.278][id]
	depth = [0.456,0.454,0.176,0.20][id]
	spread = [0.205,0.208,0.117,0.138][id]
	arm = [0.298,0.347,0.459,0.33][id]
	leg = (hip - 0.095)*0.508
	skin = [Color("ffb482"),Color("e9915e"),Color("ffbf8d"),Color("ffc097")][id]
	shadow = skin.darkened(0.13).lerp(Color("f56447"),0.34)
	top = [Color("fff9ea"),Color("29314a"),Color("38b86e"),Color("ff9b27")][id]
	trouser = [Color("244476"),Color("23283e"),Color("3c465e"),Color("427cbe")][id]
	trim = [Color("f1e0c3"),RED,Color("1e825d"),Color("e55431")][id]
	if outfit == 3:
		trouser = Color("17509f")
		top = Color("2776ca")
		trim = GOLD
	elif outfit == 4:
		trouser = Color("4a347c")
		top = Color("944bbe")
		trim = MINT
	hair = [Color("291c26"),Color("392535"),Color("713528"),Color("3d2535")][id]
	head = Vector3(0,height+[0.291,0.286,0.322,0.269][id],-0.058)
	p = [Vector3.UP*hip,Vector3.UP*(hip+0.07),Vector3(0,hip+0.156,-depth*0.52),Vector3(0,height,-0.028),head,head+Vector3(0,0.01,-0.217),head+Vector3(0,0.204,0)]
	for s in [-1,1]:
		var a := Vector3(spread*s,hip,0)
		p.append_array([a,a-Vector3.UP*leg,a-Vector3.UP*leg*2])
	for s in [-1,1]:
		var a := Vector3(shoulder*s,height,-0.008)
		p.append_array([a,a-Vector3.UP*arm,a-Vector3.UP*arm*2])
	p.append(Vector3(0,height-0.16,-depth))
	p.append(head+Vector3(0,0.026,-0.223))
	p.append(Vector3(-spread,0.035,-0.065))
	p.append(head+Vector3(0,-0.158,-0.221))
	p.append(head+Vector3(0,0.124,-0.19))

func make() -> ArrayMesh:
	_body()
	_face()
	for side in 2:
		_limbs(side)
	return g.finish()

func _body():
	var wide := id < 2
	var h := height-hip
	var r := torso
	var d := depth
	g.oval(0,p[0]+Vector3(0,-0.02,0),Vector3(r*0.844,0.177,d*0.726),trouser,16)
	g.spindle(3,p[3]-Vector3.UP*0.04,head,0.13 if wide else 0.088,0.122,skin,12)
	# Belly and loose hem deform across two skeleton bones.
	var chest := 0.854 if wide else 1.04
	var hem := -0.035 if wide else -0.08
	g.loft(1,p[0],[
		Vector4(hem-0.04,0,0,0),
		Vector4(hem-0.01,r*0.73,d*0.8,-d*0.11),
		Vector4(hem+0.02,r*0.922,d*0.95,-d*0.14),
		Vector4(h*0.24,r,d,-d*0.14),
		Vector4(h*0.46,r*0.985,d*0.98,-d*0.12),
		Vector4(h*0.72,r*chest,d*0.831,-d*0.071),
		Vector4(h*0.91,shoulder*1.029,d*0.711,-d*0.048),
		Vector4(h*0.979,shoulder*0.992,d*0.601,-d*0.024),
		Vector4(h+0.056,shoulder*0.77,d*0.41,0),
		Vector4(h+0.09,0,0,0)
	],top,22,Basis.IDENTITY,1.0,2,[0,0.31,0.68,0.94,0.83,0.49,0.164,0.07,0.0,0.0])
	g.oval(1,p[3]+Vector3(0,0.044,0.012),Vector3(0.164,0.045,0.163),trim,12)
	if id == 0:
		g.oval(1,p[3]+Vector3(0,0.011,-0.168),Vector3(0.197,0.061,0.142),skin,14)
		for s in [-1,1]:
			g.spindle(1,p[3]+Vector3(s*0.205,0.016,-0.029),p[3]+Vector3(s*0.31,-0.066,-0.139),0.068,0.084,top,12)
	if id == 1:
		g.line(1,[Vector3(0,height+0.031,-0.161),Vector3(0,height-0.072,-0.364),Vector3(0,height-0.213,-0.486),Vector3(0,hip+0.079,-0.52)],0.009,Color("858aa2"))
		g.line(1,[Vector3(-0.334,height+0.069,-0.07),Vector3(-0.23,height-0.043,-0.334),Vector3(0,height-0.173,-0.478),Vector3(0.264,height-0.344,-0.454),Vector3(0.415,height-0.388,-0.334),Vector3(0.489,height-0.419,-0.191),Vector3(0.473,height-0.42,0.03)],0.039,INK)
		var bag := Vector3(0.142,height-0.226,-0.482)
		g.oval(19,bag,Vector3(0.18,0.101,0.074),Color("15192c"),14,Basis(Vector3.BACK,-0.35),0.38)
		g.spindle(19,bag+Vector3(-0.134,0.067,-0.067),bag+Vector3(0.124,-0.02,-0.067),0.008,0.008,WHITE,6)
		g.oval(19,bag+Vector3(0.095,-0.056,-0.071),Vector3(0.036,0.017,0.008),RED,8)
	if id == 2:
		for s in [-1,1]:
			g.spindle(1,p[3]+Vector3(s*0.073,-0.199,-0.171),p[3]+Vector3(-s*0.047,-0.085,-0.127),0.018,0.012,WHITE,6)
			g.oval(1,p[3]+Vector3(-s*0.045,-0.086,-0.13),Vector3(0.027,0.019,0.012),WHITE,8)
		g.oval(1,p[3]+Vector3(0,-0.143,-0.128),Vector3(0.103,0.105,0.022),trim,12,Basis(Vector3.RIGHT,0.221))
	if id == 3:
		g.oval(19,p[3]+Vector3(0,-0.158,0.204),Vector3(0.198,0.24,0.113),RED,14,Basis.IDENTITY,0.59)
		g.oval(19,p[3]+Vector3(0,-0.23,0.313),Vector3(0.144,0.102,0.039),GOLD,12,Basis.IDENTITY,0.52)
		for s in [-1,1]:
			var a := p[3]+Vector3(s*0.165,0.06,0.13)
			g.line(1,[a,a+Vector3(0,0.013,-0.23),a+Vector3(-s*0.04,-0.14,-0.279),a+Vector3(-s*0.005,-0.248,-0.318),a+Vector3(s*0.071,-0.317,-0.246),a+Vector3(s*0.102,-0.338,-0.123)],0.028,Color("9b3341"))
	if outfit == 3:
		g.oval(2,p[2]+Vector3(0,0.013,-d*0.565),Vector3(r*0.462,0.078,d*0.084),trouser,12,Basis.IDENTITY,0.52)
		for s in [-1,1]:
			g.spindle(1,p[3]+Vector3(shoulder*s*0.56,0.05,-d*0.29),p[2]+Vector3(r*s*0.316,0.07,-d*0.5),0.033,0.036,trouser)
			g.oval(2,p[2]+Vector3(r*s*0.309,0.06,-d*0.589),Vector3.ONE*0.025,GOLD,8)
	if id == 0 or outfit == 6:
		for s in [-1,1]:
			g.line(1,[p[3]+Vector3(s*0.157,0.065,0),p[3]+Vector3(s*0.183,0.015,-d*0.623),p[3]+Vector3(s*0.099,-0.069,-d*0.787),p[3]+Vector3(0,-0.122,-d*0.91)],0.018,GOLD,8)
		g.oval(1,p[3]+Vector3(0,-0.141,-d*0.941),Vector3(0.05,0.056,0.019),GOLD,12)

func _face():
	var wide := id < 2
	var r:float = [0.282,0.275,0.186,0.221][id]
	var h:float = [0.289,0.287,0.324,0.269][id]
	var d:float = [0.242,0.236,0.202,0.209][id]
	var chin:float = [0.8,0.95,0.631,0.755][id]
	g.loft(4,head,[
		Vector4(-h,0,0,-0.062),
		Vector4(-0.88*h,r*chin*0.71,d*0.67,-0.052),
		Vector4(-0.62*h,r*chin,d*0.856,-0.033),
		Vector4(-0.31*h,r,d*0.987,-0.01),
		Vector4(0.006,r*0.919,d,0),
		Vector4(0.333*h,r*0.94,d*0.938,0.009),
		Vector4(0.67*h,r*0.845,d*0.824,0.013),
		Vector4(0.894*h,r*0.556,d*0.546,0.011),
		Vector4(h,0,0,0)
	],skin,20,Basis.IDENTITY,0.838)
	var eye := Vector3(0.093 if wide else 0.079, 0.026,-d+0.006)
	var glasses := id == 1 or outfit == 5
	var gaze := Vector3(-0.008,0,-0.04)
	var mouth := head+Vector3(0,-0.541*h,-d-0.007)
	var brow:float = [0.21,0.316,-0.38,0.137][id]
	for s in [-1,1]:
		var ear := head+Vector3(r*s*0.966,-0.027,0)
		var ear_size := Vector3(0.059,0.085,0.048)*(1.37 if id == 2 else 1.0)
		g.oval(4,ear,ear_size,skin,10)
		g.oval(4,ear+Vector3(s*0.012,0.002,-0.036),ear_size*0.621,shadow,8)
		if id == 1 and s == 1:
			g.oval(4,ear+Vector3(0.011,-0.052,-0.04),Vector3.ONE*0.015,GOLD,8)
		var cheek := head+Vector3(r*0.578*s,-0.078,-d*0.715)
		g.oval(4,cheek,Vector3(r*0.392,0.083,0.069),skin.lerp(shadow,0.254),12)
		var e := head+Vector3(eye.x*s,eye.y,eye.z)
		var tilt := Basis(Vector3.BACK,s*brow)
		if outfit != 5 or id == 1:
			var eye_size := Vector3(0.069,0.088,0.049) if id == 2 else Vector3(0.071,0.079,0.049)
			g.oval(5,e,eye_size,Color("fffbf6"),14)
			var pupil := e+Vector3(gaze.x*s,gaze.y,gaze.z)
			g.oval(5,pupil,Vector3(0.037,0.05,0.021),Color("25637d") if id == 0 else Color("734429"),10)
			g.oval(5,pupil+Vector3(0,0,-0.009),Vector3(0.029,0.042,0.019),INK,10)
			g.oval(5,pupil+Vector3(0.011,0.021,-0.024),Vector3.ONE*0.011,Color.WHITE,8)
		if glasses or id == 3:
			var lens := e+Vector3(0.011*s,0,-0.074)
			var dark := Color("102142")
			if glasses:
				g.oval(20,lens,Vector3(0.109,0.086,0.022),INK,12,Basis.IDENTITY,0.55)
				g.oval(20,lens-Vector3.BACK*0.012,Vector3(0.096,0.074,0.012),dark,12,Basis.IDENTITY,0.62)
				for k in [0.0,0.029]:
					g.spindle(20,lens+Vector3(0.047-k,0.046,-0.024),lens+Vector3(-0.017-k,-0.018,-0.024),0.007,0.006,Color("5283a0"),6)
			else:
				for i in 16:
					var v := Vector3(cos(TAU*i/16.0),sin(TAU*i/16.0),0)*0.092
					var w := v.rotated(Vector3.BACK,TAU/16.0)
					g.spindle(20,lens+v,lens+w,0.012,0.012,dark,5)
			g.spindle(20,lens+Vector3(0.086*s,0.018,0),ear+Vector3(0,0.027,0),0.014,0.012,INK,7)
			if glasses:
				g.spindle(20,lens,lens+Vector3(-s*0.09,0,0),0.009,0.009,INK,6)
		var brow_center := e+Vector3(s*0.014,0.114 if id == 3 else 0.097,0.017)
		g.oval(23,brow_center,Vector3(0.083,0.025,0.038),hair,10,tilt,0.77)
		if id > 1:
			for i in 3:
				g.oval(4,cheek+Vector3(s*(i-1)*0.021,0.004+(0.013 if i == 1 else 0.0),-0.067),Vector3.ONE*0.006,shadow,6)
	# Nose bridge, tip and wings.
	var nose := head+Vector3(0,-0.055,-d-0.071)
	var nose_size:Vector3 = [Vector3(0.11,0.084,0.103),Vector3(0.098,0.073,0.09),Vector3(0.071,0.083,0.112),Vector3(0.068,0.057,0.071)][id]
	g.oval(4,nose+Vector3(0,0.048,0.055),Vector3(0.04,0.079,0.06),skin,10,Basis(Vector3.RIGHT,0.464))
	g.oval(4,nose,nose_size,skin.lerp(shadow,0.38),14)
	for s in [-1,1]:
		g.oval(4,nose+Vector3(nose_size.x*s*0.68,-0.018,0.024),nose_size*0.513,shadow,10)
		g.oval(4,nose+Vector3(nose_size.x*s*0.596,-nose_size.y*0.762,-0.018),Vector3(0.013,0.008,0.011),Color("af5b3b"),8)
	if id == 0:
		for s in [-1,1]:
			g.oval(4,nose+Vector3(s*0.092,-0.071,0.025),Vector3(0.115,0.054,0.056),hair,14,Basis(Vector3.BACK,-s*0.364))
			g.spindle(4,nose+Vector3(s*0.143,-0.099,0.038),nose+Vector3(s*0.215,-0.057,0.058),0.038,0.006,hair)
			g.oval(4,head+Vector3(s*r*0.853,0.038,0.055),Vector3(0.04,0.105,0.115),hair,10)
		for j in 3:
			g.line(4,[head+Vector3(-0.19,0.191+j*0.006,-0.087),head+Vector3(-0.097,0.274,-0.039+j*0.038),head+Vector3(0.08-j*0.02,0.281,0.021+j*0.039)],0.006,hair,5)
		g.oval(22,mouth-Vector3.UP*0.035,Vector3(0.082,0.025,0.026),INK,10,Basis(Vector3.BACK,0.156))
	elif id == 1:
		g.loft(4,head,[
			Vector4(-0.312,0,0,-0.095),Vector4(-0.279,0.184,0.144,-0.104),Vector4(-0.213,0.252,0.202,-0.072),Vector4(-0.146,0.276,0.228,-0.045),Vector4(-0.099,0.188,0.197,-0.05),Vector4(-0.082,0,0,0)
		],hair,18,Basis.IDENTITY,0.735)
		for s in [-1,1]:
			g.spindle(4,head+Vector3(s*0.213,-0.151,-0.063),head+Vector3(s*0.244,-0.002,-0.048),0.062,0.027,hair)
		g.oval(22,mouth+Vector3(0,-0.01,-0.03),Vector3(0.089,0.026,0.016),INK,12,Basis(Vector3.BACK,-0.13))
		g.oval(22,mouth+Vector3(0,-0.006,-0.042),Vector3(0.071,0.013,0.009),WHITE,10,Basis(Vector3.BACK,-0.13))
	elif id == 2:
		g.oval(22,mouth,Vector3(0.054,0.047,0.026),INK,12)
		g.oval(22,mouth+Vector3(0,-0.025,-0.02),Vector3(0.031,0.013,0.011),RED,8)
	else:
		g.oval(22,mouth,Vector3(0.083,0.044,0.033),INK,12,Basis(Vector3.BACK,0.17))
		for s in [-1,1]:
			g.oval(22,mouth+Vector3(0.022*s,0.016,-0.031),Vector3(0.021,0.019,0.009),WHITE,8,Basis(Vector3.BACK,0.27*s),0.56)
	if id >= 2:
		g.oval(6,head+Vector3(0,0.168,0.042),Vector3(r*1.03,0.147,d),hair,14)
		for s in [-1,1]:
			g.oval(6,head+Vector3(s*r*0.848,0.087,0.047),Vector3(0.048,0.12,0.116),hair)
		if outfit != 1 and outfit != 2:
			for j in 9:
				var a := TAU*j/9
				var start := head+Vector3(cos(a)*r*0.699,h*0.764,sin(a)*d*0.644)
				var high := (0.157 if id == 2 else 0.084)+0.029*cos(4*a)
				var tip := start+Vector3((0.05 if id == 2 else 0.122)*cos(a)+0.043,high,sin(a)*0.087)
				g.spindle(6,start,tip,0.082,0.009,hair.lightened(0.046*(j%3)),9)
	if outfit == 1 or outfit == 2:
		var color := GOLD if outfit == 1 else RED
		var origin := head+Vector3(0,0.179,0)
		var size := maxf(r+0.034,0.258)
		g.loft(4,origin,[Vector4(0,0,0,0),Vector4(0,size,0.272,0),Vector4(0.082,size*0.941,0.254,0),Vector4(0.167,size*0.626,0.179,0),Vector4(0.196,0,0,0)],color,18)
		if outfit == 1:
			g.oval(4,origin,Vector3(size+0.021,0.023,0.339),GOLD,16)
			g.loft(4,origin,[
				Vector4(0.0,0,0,0),Vector4(0.0,0.044,0.277,0),
				Vector4(0.075,0.048,0.269,0),Vector4(0.163,0.049,0.205,0),
				Vector4(0.212,0.032,0.069,0),Vector4(0.218,0,0,0)
			],GOLD,10,Basis.IDENTITY,0.64)
		else:
			g.oval(4,origin+Vector3(0,0,-0.221),Vector3(0.244,0.022,0.174),RED,14)
			g.oval(4,origin+Vector3.UP*0.192,Vector3(0.027,0.014,0.027),WHITE,8)

func _limbs(side:int):
	var s := side*2-1
	var wide := id < 2
	var b := 7+side*3
	var width:float = [0.163,0.154,0.084,0.115][id]
	var shin := width*0.733
	var long := id == 1 or id == 3 or outfit == 3
	var knee := p[b+1]
	var ankle := p[b+2]
	g.spindle(b,p[b],knee,width,width*0.816,trouser,12)
	if long:
		g.spindle(b+1,knee,ankle,width*0.819,width*0.695,trouser,12)
		g.spindle(b+1,ankle+Vector3.UP*0.055,ankle+Vector3.UP*0.046,width*0.77,width*0.77,trouser.lightened(0.085))
		if id == 1:
			var stripe := Vector3.RIGHT*s*width
			g.spindle(b,p[b]+stripe*0.942,knee+stripe*0.778,0.022,0.019,WHITE,6)
			g.spindle(b+1,knee+stripe*0.778,ankle+stripe*0.659,0.019,0.016,WHITE,6)
		else:
			var seam := Vector3.RIGHT*s*width
			g.spindle(b,p[b]+seam*0.999,knee+seam*0.819,0.006,0.006,GOLD,5)
			g.oval(b+1,knee+Vector3(0,-0.062,-0.087),Vector3(width*0.484,0.051,0.014),trouser.lightened(0.26),8,Basis(Vector3.BACK,0.3),0.56)
	else:
		g.spindle(b+1,knee,ankle,shin,shin*0.67,skin)
		g.loft(b,knee,[
			Vector4(-0.027,0,0,0),Vector4(-0.027,width*0.89,width*0.89,0),
			Vector4(0.012,width*0.92,width*0.92,0),Vector4(0.012,0,0,0)
		],trouser.lightened(0.116),12)
		if id == 2:
			g.spindle(b+1,ankle,ankle+Vector3.UP*0.154,0.061,0.058,WHITE)
			g.spindle(b+1,ankle+Vector3.UP*0.161,ankle+Vector3.UP*0.171,0.059,0.059,RED)
	var sole := Vector3(ankle.x,0.031,-0.064)
	var scale:float = [1.01,1.091,1.176,0.971][id]
	var shoe_bone := 21 if id == 0 and side == 0 else b+2
	g.oval(shoe_bone,sole,Vector3(0.119,0.031,0.212)*scale,BLUE if id == 0 else WHITE,12,Basis.IDENTITY,0.553)
	if id == 0:
		g.oval(b+2,sole+Vector3(0,0.052,0.017),Vector3(0.111,0.061,0.163),skin,12)
		for j in 4:
			g.oval(b+2,sole+Vector3((0.07-j*0.045)*s,0.043,-0.145-j*0.008),Vector3(0.024+0.002*j,0.035,0.05),skin,8)
		for k in [-1,1]:
			g.spindle(shoe_bone,sole+Vector3(0.108*k,0.026,-0.042),sole+Vector3(-0.027*s,0.091,-0.16),0.024,0.016,MINT,8)
	else:
		var shoe := WHITE if id == 1 else RED if id == 2 else Color("4a4659")
		g.oval(b+2,sole+Vector3(0,0.059,0),Vector3(0.112,0.069,0.196)*scale,shoe,12,Basis.IDENTITY,0.68)
		g.oval(b+2,sole+Vector3(0,0.104,0.033),Vector3(0.092,0.068,0.111)*scale,shoe,10)
		g.oval(b+2,sole+Vector3(0,0.053,-0.146)*scale,Vector3(0.101,0.051,0.063)*scale,WHITE,10)
		for j in 3:
			var a := sole+Vector3(0,0.147-j*0.013,-j*0.027-0.037)*scale
			g.spindle(b+2,a-Vector3.RIGHT*0.051,a+Vector3.RIGHT*0.051,0.009,0.009,INK if id == 1 else WHITE,6)
	b += 6
	width = [0.117,0.134,0.057,0.067][id]
	var shoulder_at := p[b]
	var elbow := p[b+1]
	var wrist := p[b+2]
	var sleeve := top if id >= 1 else skin
	g.oval(1,shoulder_at-Vector3(s*width*0.432,0.027,0),Vector3(width*1.057,width*0.977,width*1.09),sleeve,12)
	g.spindle(b,shoulder_at,elbow,width,width*0.848,top if id == 1 else skin,12)
	g.oval(b,elbow,Vector3.ONE*width*0.896,top if id == 1 else skin,10)
	g.spindle(b+1,elbow,wrist,width*0.851,width*0.539,top if id == 1 else skin,12)
	if id == 1:
		for j in 2:
			var offset := Vector3(0.951*s,0,j*0.251-0.127)*width
			g.spindle(b,shoulder_at+offset,elbow+offset*0.856,0.009,0.009,WHITE,6)
			g.spindle(b+1,elbow+offset*0.856,wrist+offset*0.541,0.009,0.009,WHITE,6)
		g.loft(b+1,wrist,[
			Vector4(-0.015,0,0,0),Vector4(-0.015,width*0.602,width*0.602,0),
			Vector4(0.014,width*0.618,width*0.618,0),Vector4(0.014,0,0,0)
		],trim,12)
	elif id > 1:
		var cuff := shoulder_at.lerp(elbow,0.425 if id == 2 else 0.684)
		g.spindle(b,shoulder_at,cuff,width*1.433,width*1.273,top,12)
		g.loft(b,cuff,[
			Vector4(-0.022,0,0,0),Vector4(-0.022,width*1.359,width*1.359,0),
			Vector4(0.009,width*1.385,width*1.385,0),Vector4(0.009,0,0,0)
		],trim,12)
	if id == 0 and side == 0:
		g.spindle(b+1,wrist+Vector3.UP*0.044,wrist+Vector3.UP*0.03,width*0.621,width*0.621,GOLD,10)
		g.oval(b+1,wrist+Vector3(-0.069,0.039,0),Vector3(0.016,0.035,0.035),INK)
	var hand_scale := 1.091 if wide else 0.92
	g.oval(b+2,wrist-Vector3.UP*0.02,Vector3(0.067,0.092,0.081)*hand_scale,skin,10)
	g.oval(b+2,wrist+Vector3(-s*0.027,-0.022,-0.067),Vector3(0.041,0.051,0.042)*hand_scale,skin,8)
	for j in 3:
		g.oval(b+2,wrist+Vector3(-s*0.012,-0.079,0.045-j*0.045)*hand_scale,Vector3(0.049,0.041,0.028)*hand_scale,skin,8)
