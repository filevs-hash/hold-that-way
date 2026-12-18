extends "res://art/world/diorama.gd"
## Main menu set, shared with the last stop in the residential district.

func setup(paint: int = 0):
	sunlight(0x398ee4,0xffefd7,0xb7d2ef,0xffefd8,0.008)
	block(-Y*0.128,Vector3(70,0.23,60),0xb7997e)
	for j in range(-4,5):
		for i in range(-5,6):
			var tone: int = [0xc29d79,0xc3a17e,0xb59578,0xcfac8c,0xbd9e83][posmod(5*i+2*j+i*j,5)]
			block(Vector3((i+(j%2)*0.5)*1.78,-0.045,j*1.41),Vector3(1.763,0.09,1.391),tone)
	block(Vector3(0,0.1,-8.6),Vector3(69,0.214,4.78),0x82aa40)
	for i in range(-17,18):
		block(Vector3(i*1.1,0.094,-6.12),Vector3(1.069,0.187,0.268),CREAM)
	panel_block(Vector3(-5,0.17,-10.65),0.11,7,8)
	panel_block(Vector3(14,0.05,-17.82),-0.37,5,8,false)
	clouds(Vector3(0,10,-48))
	bake("Block")
	van(Vector3(4.23,0,-3.31),-0.88,paint)
	tree(Vector3(-3.52,0.16,-6.68),1.25)
	tree(Vector3(7.85,0.16,-7.3),1.32,true)
	tree(Vector3(-8.1,0.16,-7.51),1.68,true)
	for j in 17:
		ball(Vector3(-8+j,0.44,-6.874),Vector3(0.75,0.47+sin(j*3.68)*0.11,0.59),[0x6da63c,0x549340,0x83a635][j%3],7)
	for i in 17:
		var p := Vector3(3.35*cos(i*2.3),0.007,2*sin(i*8.09))
		push(p,i)
		ball(O,Vector3(0.113,0.012,0.042),[0xc08b43,0xf1ad48,0xb89730][i%3],5)
		pop()
	pot(Vector3(-2.19,0,-0.23),1.32,true)
	pot(Vector3(3.666,0,0.33),0.96)
	bake("Courtyard")

