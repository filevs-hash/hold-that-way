extends RefCounted
## Small, original set pieces attached to the animated hand bones in the yard.
const Pattern := preload("res://art/actors/pattern.gd")
const Tailor := preload("res://art/actors/tailor.gd")
const GOLD := Pattern.GOLD
const INK := Pattern.INK
const WHITE := Pattern.WHITE
const RED := Pattern.RED

func make(suit) -> ArrayMesh:
	var g := Tailor.new()
	var b:int = 18 if suit.id == 1 else 15
	var p:Vector3 = suit.p[b]
	match suit.id:
		0:
			p += Vector3(0.081,0.043,0.014)
			g.oval(b,p,Vector3(0.139,0.055,0.089),GOLD,12,Basis.IDENTITY,0.61)
			for i in 5:
				g.oval(b,p+Vector3((i-2)*0.053,0.027,0),Vector3(0.031,0.044,0.088),Color("eb8424"),10,Basis(Vector3.UP,0.16))
			g.oval(b,p-Vector3.UP*0.04,Vector3(0.128,0.049,0.095),WHITE,10,Basis.IDENTITY,0.645)
		1:
			p += Vector3(-0.06,0.038,-0.009)
			g.oval(b,p,Vector3(0.023,0.133,0.07),INK,12,Basis(Vector3.RIGHT,0.168),0.32)
			g.oval(b,p+Vector3(0.021,0.085,0.041),Vector3(0.007,0.017,0.017),Pattern.BABY,8)
		2:
			var seat := p+Vector3(0.235,-0.04,-0.156)
			var wood := Color("bd632f")
			var trim := Color("723028")
			g.oval(b,seat,Vector3(0.274,0.034,0.224),wood,12,Basis.IDENTITY,0.481)
			g.oval(b,seat-Vector3.UP*0.026,Vector3(0.249,0.061,0.214),Color("e95034"),12,Basis.IDENTITY,0.574)
			for s in [-1,1]:
				for k in [-1,1]:
					var anchor := seat+Vector3(0.216*s,0,0.161*k)
					var top := anchor+Vector3(0.035*s,0.382,0.022*k)
					if s == 1 and k == 1: top -= Vector3.UP*0.244
					g.spindle(b,anchor,top,0.031,0.024,wood)
					g.spindle(b,top,top+Vector3.UP*0.016,0.027,0.028,trim)
				g.spindle(b,seat+Vector3(s*0.208,0.146,-0.17),seat+Vector3(s*0.211,0.146,0.17),0.014,0.014,trim,8)
				g.spindle(b,seat+Vector3(s*0.23,0,-0.22),seat+Vector3(s*0.23,-0.53,-0.27),0.026,0.021,wood,8)
			g.oval(b,seat+Vector3(0,-0.473,-0.261),Vector3(0.258,0.061,0.025),wood,10,Basis.IDENTITY,0.464)
			var hand:Vector3 = suit.p[18]
			g.spindle(18,hand,hand+Vector3(-0.023,0.16,0),0.023,0.022,RED,8)
			g.spindle(18,hand+Vector3(-0.023,0.16,-0.084),hand+Vector3(-0.023,0.16,0.057),0.044,0.04,INK,8)
		3:
			p += Vector3(0.115,0.044,0.001)
			g.oval(b,p,Vector3(0.135,0.076,0.017),INK,12,Basis(Vector3.RIGHT,0.26),0.27)
			g.oval(b,p+Vector3(0,0.009,0.022),Vector3(0.117,0.057,0.008),Pattern.BABY,10,Basis(Vector3.RIGHT,0.26),0.31)
			g.oval(b,p+Vector3(0.088,0.028,-0.012),Vector3(0.02,0.02,0.009),Pattern.BLUE,8)
	return g.finish()
