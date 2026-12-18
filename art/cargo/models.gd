extends "res://art/cargo/shapes.gd"

func build(host:Node3D, id:int) -> Dictionary:
	target = host
	begin()
	match id:
		0,1: sofa(id)
		2,19: cabinet(id)
		3: fridge()
		4: washer()
		5: television()
		6: piano()
		7: aquarium()
		8,23: bed(id)
		9,10: bathroom(id)
		11,13: table(id)
		12: cake()
		14,28: sculpture(id)
		15: safe()
		16,25: bounce(id)
		17: vase()
		18: tree()
		20: engine()
		21: teddy()
		22: bench_press()
		24: drinks()
		26: motorbike()
		27: wheelbarrow()
		29: pickles()
	finish()
	return parts

func sofa(id:int) -> void:
	var fabric := 0xcd5532 if id == 0 else 0x238b94
	var shade := 0x883442 if id == 0 else 0x155266
	var seat := 0xe87641 if id == 0 else 0x31a7a5
	var pipe := 0xffac61 if id == 0 else 0x91dbb6
	for x in [-1,1]:
		for z in [-1,1]:
			cyl(Vector3(x*1.17,-0.427,z*0.39),0.063,0.17,WOOD,Vector3(z*-0.13,0,x*0.13),MATTE,1.35)
			cyl(Vector3(x*1.18,-0.489,z*0.398),0.065,0.024,GOLD,O,METAL)
	box(Vector3(0,-0.277,0),Vector3(2.62,0.232,0.945),shade,0.095)
	box(Vector3(0,-0.268,0.464),Vector3(2.27,0.12,0.04),fabric,0.018)
	box(Vector3(0,0.068,-0.386),Vector3(2.59,0.834,0.234),fabric,0.115)
	for x in [-1,1]:
		box(Vector3(x*1.182,-0.067,0),Vector3(0.337,0.502,0.992),fabric,0.135)
		box(Vector3(x*1.182,-0.075,0.476),Vector3(0.252,0.387,0.053),shade,0.024)
		ell(Vector3(x*1.182,-0.07,0.489),Vector3(0.234,0.365,0.055),seat)
		for y in [-0.168,-0.075,0.018]:
			cyl(Vector3(x*1.182,y,0.517),0.019,0.012,GOLD,FACE,METAL)
		# Rolled arm with contrasting welting at both ends.
		box(Vector3(x*1.175,0.136,0),Vector3(0.372,0.199,0.97),seat,0.099)
		for z in [-0.362,0.364]:
			ring(Vector3(x*1.175,0.136,z),0.111,0.01,pipe,FACE,MATTE,Vector3(1.62,1,0.9))
	for i in [-1,0,1]:
		var x:float = 0.676*i
		box(Vector3(x,-0.105,0.098),Vector3(0.674,0.177,0.815),seat,0.088)
		box(Vector3(x,-0.104,0.5),Vector3(0.547,0.012,0.022),pipe,0.005)
		box(Vector3(x,0.221,-0.245),Vector3(0.677,0.54,0.256),seat,0.111,Vector3(-0.15,0,-0.022*i))
		for side in [-1,1]:
			ell(Vector3(x+0.135*side,0.241,-0.12),Vector3(0.065,0.066,0.033),shade)
			ell(Vector3(x+0.135*side,0.241,-0.106),Vector3(0.041,0.041,0.025),pipe)
	# Patched patchwork upholstery, distinguishable from either end.
	for x in [-1,1]:
		box(Vector3(x*1.348,-0.049,0.075),Vector3(0.008,0.216,0.23),0xeab549,0.003,Vector3(0.29,0,0))
		for k in 5:
			rod(Vector3(x*1.355,-0.147+k*0.046,0.14+k*0.013),Vector3(x*1.355,-0.156+k*0.046,0.2+k*0.013),0.006,DARK)
	if id == 1:
		begin("extension",Vector3(0,-0.28,0))
		box(O,Vector3(2.04,0.18,0.78),shade,0.066)
		box(Y*0.085,Vector3(2,0.118,0.771),pipe,0.055)
		for x in [-0.86,0.86]:
			cyl(Vector3(x,-0.16,0.31),0.068,0.05,BLACK,SIDE)
		box(Z*0.397,Vector3(0.235,0.04,0.048),GOLD)

func cabinet(id:int) -> void:
	var shelf := id == 19
	var h := 1.06 if shelf else 1.12
	var depth := 0.72 if shelf else 0.8
	for x in [-1,1]:
		box(X*x*0.856,Vector3(.095,2*h-.15,depth-.08),WOOD,.022)
		for z in [-1,1]:
			cyl(Vector3(x*.79,-h+.09,z*.26),.072,.18,DARK,O,MATTE,1.35)
	for s in [-1,1]:
		box(Y*s*(h-.096),Vector3(1.88,.124,depth),0x6a3730,.044)
		box(Y*s*(h-.16),Vector3(1.84,.026,depth-.04),0xeea451,.009)
	box(-Z*(depth/2-.063),Vector3(1.78,2*h-.3,.07),DARK)
	if not shelf:
		for x in [-1,1]:
			box(Vector3(x*.41,0,.314),Vector3(.816,1.9,.12),0xba7345,.03)
			for y in [-1,1]:
				box(Vector3(x*.41,y*.45,.37),Vector3(.676,.81,.04),0x8c4a31)
				box(Vector3(x*.41,y*.45,.39),Vector3(.583,.716,.036),0xb36537)
			cyl(Vector3(x*.094,-.046,.412),.056,.08,GOLD,FACE,METAL)
			ring(Vector3(x*.094,-.125,.457),.068,.011,GOLD,FACE,METAL)
		return
	var colors := [RED,SEA,GOLD,0x44609a,0xffac78,0x66356f]
	for row in 4:
		var y := -.91+.447*row
		box(Y*y,Vector3(1.79,.038,.70),0xbb6a3d,.01)
		for k in 10:
			var x := -.718+k*.146
			var height := .28+.029*((k*7+row)%5)
			var col:int = colors[(k*7+row*2)%6]
			var z := .06+sin(7*k+row)*.02
			box(Vector3(x,y+height/2+.027,z),Vector3(.139,height,.46),col,.01)
			box(Vector3(x,y+.1,z+.228),Vector3(.13,.027,.02),GOLD,0)
		box(Vector3(.633,y+.188,.069),Vector3(.119,.349,.461),colors[row],.016,Vector3(0,0,-.35))

func fridge() -> void:
	box(-Z*.141,Vector3(1.22,1.86,.572),0xa2e1cd,.113,O,GLOSS)
	box(-Z*.072,Vector3(1.1,1.72,.47),0xd6e8ed,.052)
	for x in [-1,1]:
		box(Vector3(x*.564,-.05,.157),Vector3(.105,1.66,.431),0x8ac7b7,.034)
		for z in [-1,1]:
			cyl(Vector3(.44*x,-.908,.28*z),.067,.083,BLACK)
		for j in 6:
			box(Vector3(.585*x,-.527+.055*j,-.166),Vector3(.032,.023,.34),DARK,.01)
	for y in [-.81,-.44,-.06,.354]:
		box(Vector3(0,y,.225),Vector3(1.13,.052,.281),WHITE)
	box(Vector3(0,.605,.281),Vector3(1.218,.62,.307),0xa2e1cd,.086,O,GLOSS)
	box(Vector3(.31,.686,.441),Vector3(.235,.056,.031),RED,.014)
	begin("door",Vector3(-.57,-.276,.311))
	box(X*.575+Z*.049,Vector3(1.22,1.125,.155),0x76c7b7,.071,O,GLOSS)
	box(X*1.04+Y*.213+Z*.161,Vector3(.075,.376,.064),STEEL,.03,O,METAL)
	for i in 4:
		var p := Vector3(.247+.403*(i%2),.367-.258*floori(i/2.0),.14)
		box(p,Vector3(.185,.174,.022),[RED,GOLD,WHITE,BLUE][i],.01,Z*(.286*i-.36))
		cyl(p+Y*.04+Z*.014,.031,.023,BLACK,FACE)
	for j in 3:
		begin("food"+str(j),Vector3((j-1)*.31,-.407,.26))
		cyl(Y*.12,.098,.244,[RED,SEA,GOLD][j],O,GLOSS)
		cyl(Y*.264,.072,.054,WHITE,O,METAL)
		cyl(Y*.125,.099,.085,WHITE)

func washer() -> void:
	box(O,Vector3(1.176,1.142,1.012),0xe2e6e9,.075,O,GLOSS)
	box(Vector3(0,.383,.487),Vector3(1.113,.238,.089),WHITE,.044)
	box(Vector3(-.341,.381,.531),Vector3(.32,.132,.034),STEEL)
	cyl(Vector3(.011,.379,.549),.088,.064,BLACK,FACE)
	box(Vector3(.325,.38,.54),Vector3(.285,.11,.041),BLACK)
	for k in 3:
		cyl(Vector3(.241+.084*k,.38,.566),.017,.014,[SEA,GOLD,RED][k],FACE)
	for x in [-1,1]:
		for z in [-1,1]:
			cyl(Vector3(.455*x,-.55,.424*z),.058,.08,BLACK)
	var p := Vector3(0,-.111,.497)
	cyl(p,.381,.043,BLACK,FACE)
	ring(p+Z*.024,.338,.043,STEEL,FACE,METAL)
	ell(p+Z*.048,Vector3(.632,.632,.123),0x7dc7fa,O,GLASS)
	begin("drum",p+Z*.027)
	for i in 6:
		var a := i*TAU/6
		ell(Vector3(sin(a)*.151,cos(a)*.151,0),Vector3(.198,.28,.044),[0xad4f6b,0x27649c,0x6a9abb][i%3],Z*-a)

func television() -> void:
	box(O,Vector3(1.344,.946,.788),WOOD,.089)
	box(Z*.343,Vector3(1.298,.908,.146),DARK,.067)
	box(Vector3(-.121,0,.38),Vector3(.964,.82,.16),BLACK,.08)
	box(Vector3(-.121,0,.432),Vector3(.857,.718,.097),0x4f687a,.047,O,GLOSS)
	for x in [-1,1]:
		box(Vector3(.46,x*.176,.432),Vector3(.247,.268,.056),0xb97444)
		cyl(Vector3(.46,x*.176,.463),.091,.055,BLACK,FACE)
		box(Vector3(.46,x*.176,.49),Vector3(.026,.12,.02),STEEL,.008,Z*.55*x)
		for z in [-1,1]:
			rod(Vector3(.53*x,-.53,.295*z),Vector3(.46*x,-.417,.28*z),.041,DARK)
	for y in 4:
		box(Vector3(.46,.374-y*.026,.412),Vector3(.218,.014,.025),BLACK,0)
	box(Vector3(-.353,.272,.487),Vector3(.21,.02,.01),0x95afb7,.004,Z*.142)

func piano() -> void:
	# Two interlocking curved lobes give the grand its treble cutaway.
	box(Vector3(0,.278,.283),Vector3(2.42,.552,.71),0x222033,.15,O,GLOSS)
	ell(Vector3(-.422,.303,-.087),Vector3(1.562,.514,1.667),BLACK,O,GLOSS)
	box(Vector3(-.21,.338,.181),Vector3(1.992,.442,.967),BLACK,.2,O,GLOSS)
	ell(Vector3(-.418,.566,-.106),Vector3(1.581,.136,1.643),0x332940,O,GLOSS)
	box(Vector3(0,.575,.327),Vector3(2.442,.101,.835),BLACK,.05,O,GLOSS)
	box(Vector3(0,.147,.773),Vector3(2.339,.248,.281),BLACK)
	for p in [Vector3(-1.031,0,.6),Vector3(1.031,0,.6),Vector3(-.485,0,-.622)]:
		cyl(p-Y*.213,.067,.737,BLACK,O,GLOSS,1.6)
		cyl(p-Y*.558,.086,.102,GOLD,O,METAL)
		cyl(p-Y*.608,.053,.054,BLACK,SIDE)
	for s in [-1,1]:
		box(Vector3(1.122*s,.324,.753),Vector3(.156,.136,.305),BLACK,.028,O,GLOSS)
	box(Vector3(0,.381,.64),Vector3(2.196,.024,.021),RED,.007)
	for i in 30:
		var x := -1.032+i*.071
		box(Vector3(x,.29,.786),Vector3(.067,.041,.27),WHITE,.004)
		if i%7 not in [2,6]:
			box(Vector3(x+.034,.338,.739),Vector3(.038,.063,.17),BLACK,.004)
	box(Vector3(0,.467,.651),Vector3(.292,.034,.021),GOLD,.009,O,METAL)
	rod(Vector3(0,.078,.403),Vector3(0,-.518,.403),.047,GOLD,METAL)
	for i in [-1,0,1]:
		box(Vector3(i*.077,-.535,.462),Vector3(.061,.039,.266),GOLD,.018,O,METAL)

func aquarium() -> void:
	for y in [-1,1]:
		box(Y*.5*y,Vector3(1.96,.1,.869),BLACK,.047)
		for z in [-1,1]:
			box(Vector3(.944*y,0,.41*z),Vector3(.058,1,.051),BLACK)
	box(O,Vector3(1.902,.925,.831),0x9deaf5,.037,O,GLASS)
	box(Y*-.417,Vector3(1.841,.081,.775),0xebbc73)
	for i in 10:
		var x := -0.812+i*.179
		ell(Vector3(x,-.367,.157*cos(i*8.46)),Vector3(.164,.126,.143),[WOOD,WHITE,STEEL][i%3])
		if i%3 == 0:
			for j in [-1,0,1]:
				ell(Vector3(x+j*.052,-.217,-.145),Vector3(.067,.38,.092),0x4baf52,Z*(-j*.31))
	begin("liquid",Vector3(0,-.36,0))
	box(Y*.362,Vector3(1.824,.725,.711),0x14c0d0,.023,O,GLASS)
	begin("fish")
	for s in [-1,1]:
		var p := Vector3(.433*s,.071*s,.161*s)
		ell(p,Vector3(.364,.187,.122),0xff8a21)
		ell(p+X*.192*s,Vector3(.103,.178,.065),0xff4c27)
		ell(p-X*.099*s+Z*.052,Vector3.ONE*.043,BLACK)

func bed(id:int) -> void:
	for s in [-1,1]:
		box(Vector3(1.165*s,-.18,.0),Vector3(.13,.542,1.77),WOOD,.06)
		for z in [-1,1]:
			cyl(Vector3(1.161*s,-.039 if id == 23 else -.01,.793*z),.067,1.033 if id == 23 else .974,0x723422)
			ell(Vector3(1.161*s,.441,.793*z),Vector3.ONE*.133,GOLD,O,METAL)
		box(Vector3(0,-.257,.834*s),Vector3(2.29,.19,.075),WOOD)
	box(Y*-.161,Vector3(2.274,.307,1.673),WHITE,.149)
	for s in [-1,1]:
		box(Vector3(-.771,.04,.41*s),Vector3(.63,.222,.715),0xffefca,.109,Vector3(-.025,.053*s,-.079))
	box(Vector3(.36,.038,0),Vector3(1.598,.125,1.713),0x589acb,.061)
	for i in 7:
		box(Vector3(-.293+.22*i,.106,0),Vector3(.061,.009,1.603),0x96cad8,0)
	if id == 23:
		ell(Vector3(.225,.143,.122),Vector3(1.516,.429,.923),0x589acb)
		ell(Vector3(-.407,.17,.052),Vector3(.294,.312,.671),0x844f86)
		begin("grandpa",Vector3(-.582,.181,.036))
		ell(-X*.196,Vector3(.522,.428,.421),0xffb98b)
		ell(-X*.336+Y*.041,Vector3(.28,.399,.449),WHITE)
		ell(-X*.106+Y*.205,Vector3(.162,.118,.141),0xe49269)
		for s in [-1,1]:
			ell(Vector3(-.178,.193,.088*s),Vector3(.02,.031,.086),DARK)
			ell(Vector3(-.049,.154,.059*s),Vector3(.096,.089,.148),0xb4afb0)
		ell(Vector3(.031,.088,0),Vector3(.08,.121,.113),DARK)

func bathroom(id:int) -> void:
	if id == 9:
		ell(Y*-.025,Vector3(2.171,.74,1.04),WHITE,O,GLOSS)
		ell(Y*.241,Vector3(2,.091,.877),0x6dcedd,O,GLOSS)
		ring(Y*.255,.461,.089,WHITE,O,GLOSS,Vector3(2.019,1,1))
		for s in [-1,1]:
			for z in [-1,1]:
				ell(Vector3(s*.667,-.36,z*.291),Vector3(.166,.25,.159),GOLD,O,METAL)
			cyl(Vector3(-.936,.326,s*.136),.048,.226,STEEL,O,METAL)
			cyl(Vector3(-.936,.447,s*.136),.068,.054,RED if s == 1 else BLUE,O,GLOSS)
	else:
		box(Vector3(-.406,.273,0),Vector3(.342,.51,.846),WHITE,.074,O,GLOSS)
		box(Vector3(-.406,.548,0),Vector3(.382,.07,.87),WHITE,.029)
		cyl(Vector3(-.406,.582,0),.072,.022,STEEL,O,METAL)
		ell(Vector3(.092,-.153,0),Vector3(.937,.531,.88),WHITE,O,GLOSS)
		cyl(Vector3(.053,-.397,0),.346,.374,WHITE,O,GLOSS,.7)
		var p := Vector3(.119,.081,0)
		ell(p,Vector3(.746,.105,.664),0x5ca6c5,O,GLOSS)
		ring(p+Y*.032,.357,.066,0xeab874,O,GLOSS,Vector3(1.119,.61,1))

func table(id:int) -> void:
	var pool := id == 11
	var l := 1.099 if pool else .859
	var w := .572 if pool else .444
	for x in [-1,1]:
		for z in [-1,1]:
			var p := Vector3(l*x,-.111,w*z)
			if pool:
				cyl(p,.093,.751,WOOD,O,GLOSS,1.56)
				cyl(p-Y*.347,.118,.104,GOLD,O,METAL)
				ring(p+Y*.133,.124,.022,DARK)
			else:
				cyl(p+Y*.09,.034,.93,STEEL,O,METAL)
				cyl(p+Y*.446,.065,.114,BLACK)
				cyl(p-Y*.339,.049,.043,DARK)
		if not pool:
			rod(Vector3(l*x,-.314,-w),Vector3(-l*x,.318,w),.02,STEEL,METAL)
	if not pool:
		box(Y*.437,Vector3(2,.094,1.173),0x6ac9ec,.043,O,GLASS)
		for s in [-1,1]:
			rod(Vector3(-.973,.421,.563*s),Vector3(.973,.421,.563*s),.009,0x94dcdc)
		return
	box(Y*.261,Vector3(2.84,.348,1.594),0x73352f,.074,O,GLOSS)
	box(Y*.419,Vector3(2.58,.075,1.355),0x138262,.037)
	for s in [-1,1]:
		box(Vector3(0,.438,.718*s),Vector3(2.679,.144,.139),WOOD,.049)
		box(Vector3(1.321*s,.438,0),Vector3(.139,.144,1.396),WOOD,.049)
		for x in [-1,0,1]:
			cyl(Vector3(1.257*x,.483,.646*s),.091,.074,BLACK)
	ell(Vector3(-.214,.492,.034),Vector3.ONE*.092,WHITE,O,GLOSS)
	var k := 0
	for i in 4:
		for j in i+1:
			ell(Vector3(.467+i*.08,.492,-i*.046+j*.092),Vector3.ONE*.092,[RED,BLUE,SEA,GOLD,BLACK][k%5],O,GLOSS)
			k += 1
	rod(Vector3(-1.26,.55,-.539),Vector3(.681,.475,-.17),.016,0xe8a95c)

func cake() -> void:
	cyl(Y*-.776,.818,.104,GOLD,O,METAL)
	for i in 3:
		var y := -.503+.389*i
		var r := .742-.183*i
		cyl(Y*y,r,.413,0xffacab if i != 1 else WHITE)
		cyl(Y*(y-.016),r+.005,.073,0xf56390)
		cyl(Y*(y+.17),r+.008,.079,WHITE)
		var count := 22-i*6
		for k in count:
			var p := Vector3(sin(k*TAU/count),0,cos(k*TAU/count))
			ell(Y*(y+.134)+p*r,Vector3(.143,.181 if k%2 == 0 else .113,.134),WHITE)
			if k % 2 == 0:
				ell(Y*(y+.223)+p*(r-.066),Vector3(.126,.146,.119),RED,O,GLOSS)
	for x in [-.139,.0,.139]:
		cyl(Vector3(x,.605,x),.032,.26,SEA)
		ell(Vector3(x,.762,x),Vector3(.058,.136,.056),GOLD,O,GLOSS)

func sculpture(id:int) -> void:
	var ice := id == 28
	var col := 0x94e5f7 if ice else 0xc07737
	var shade := 0x45b2e9 if ice else 0x87513d
	var m := GLOSS if ice else METAL
	cyl(Y*-.889,.614,.221,shade,O,m)
	cyl(Y*-.773,.564,.107,col,O,m)
	box(Vector3(0,-.851,.587),Vector3(.419,.112,.033),0xd6e8ed if ice else GOLD,.014,O,METAL)
	if ice:
		# A swan balanced on a frozen wave.
		ell(Vector3(-.091,-.41,0),Vector3(1.271,.788,.86),col,O,m)
		for s in [-1,1]:
			for i in 4:
				ell(Vector3(-.209,-.236+i*.103,.309*s),Vector3(1.028-i*.097,.217,.227),0xbffffb,Z*(-.27-i*.119),m)
		ell(Vector3(.394,.156,0),Vector3(.272,1.083,.283),col,Z*.149,m)
		ell(Vector3(.407,.689,0),Vector3(.487,.421,.356),col,O,m)
		ell(Vector3(.609,.599,0),Vector3(.337,.162,.232),shade,Z*-.224,m)
		for z in [-1,1]:
			ell(Vector3(.481,.716,.164*z),Vector3.ONE*.053,BLACK,O,GLOSS)
		return
	# Local hero in a handlebar moustache and a baker's cap.
	cyl(Y*-.604,.4,.263,col,O,m,.827)
	ell(Vector3(0,-.261,0),Vector3(1.229,.688,.857),col,O,m)
	ell(Y*.013,Vector3(.516,.624,.52),shade,O,m)
	ell(Y*.351,Vector3(.741,.889,.761),col,O,m)
	for s in [-1,1]:
		ell(Vector3(s*.159,.411,.328),Vector3(.135,.091,.092),shade,O,m)
		ell(Vector3(s*.131,.199,.359),Vector3(.36,.136,.203),shade,Z*.217*s,m)
		ell(Vector3(s*.371,.326,0),Vector3(.159,.216,.122),col,O,m)
		ell(Vector3(s*.333,-.191,.298),Vector3(.234,.594,.149),shade,Z*(-.591*s),m)
	ell(Vector3(0,.345,.403),Vector3(.223,.237,.252),col,O,m)
	cyl(Y*.693,.39,.189,shade,O,m,1.059)
	ell(Y*.826,Vector3(.884,.328,.849),col,O,m)

func safe() -> void:
	box(O,Vector3(1.48,1.334,1.033),0x374155,.082,O,METAL)
	box(Z*.461,Vector3(1.306,1.187,.162),BLACK,.063)
	box(Z*.5,Vector3(1.235,1.121,.122),0x69717f,.051,O,METAL)
	for s in [-1,1]:
		cyl(Vector3(-.609,s*.347,.53),.064,.293,STEEL,O,METAL)
		for z in [-1,1]:
			cyl(Vector3(.493*z,s*.444,.561),.036,.026,GOLD,FACE,METAL)
	var p := Vector3(-.112,0,.561)
	cyl(p,.114,.117,GOLD,FACE,METAL)
	ring(p+Z*.072,.237,.032,STEEL,FACE,METAL)
	for i in 3:
		var offset := Vector3(sin(i*TAU/3),cos(i*TAU/3),0)*.247
		rod(p+Z*.071,p+Z*.071+offset,.028,GOLD,METAL)
	cyl(Vector3(.336,.229,.609),.124,.097,BLACK,FACE)
	cyl(Vector3(.336,.229,.648),.091,.062,STEEL,FACE,METAL)
	box(Vector3(.335,.285,.683),Vector3(.015,.047,.013),BLACK)

func bounce(id:int) -> void:
	if id == 25:
		for i in 3:
			ring(Y*(-.267+i*.253),.766,.142,[BLUE,SEA,GOLD][i],O,GLOSS,Vector3(1.33,1,1))
		ell(Y*-.369,Vector3(2.141,.089,1.482),BLUE)
		ell(Y*.093,Vector3(1.856,.134,1.363),0x40b3ea,O,GLOSS)
		ell(Vector3(-.323,.225,.271),Vector3.ONE*.325,RED,O,GLOSS)
		ring(Vector3(.364,.196,-.195),.229,.077,GOLD,O,GLOSS)
		return
	ring(Y*.263,.812,.089,RED,O,GLOSS,Vector3(1.307,1,1))
	ell(Y*.244,Vector3(2.061,.12,1.534),BLACK)
	ring(Y*.287,.552,.026,WHITE,O,MATTE,Vector3(1.292,.718,1))
	for i in 8:
		var p := Vector3(cos(i*TAU/8)*1.041,-.027,sin(i*TAU/8)*.81)
		cyl(p,.031,.632,STEEL,O,METAL)
		cyl(p-Y*.286,.051,.09,BLACK)

func vase() -> void:
	cyl(Y*-.87,.357,.14,0x303f83,O,GLOSS)
	cyl(Y*-.72,.341,.178,GOLD,O,METAL,.827)
	ell(Y*-.147,Vector3(1.289,1.386,1.289),0x305593,O,GLOSS)
	for y in [-.321,.13]:
		ring(Y*y,.633 if y < 0 else .593,.024,GOLD,O,METAL)
	for i in 16:
		var p := Vector3(cos(i*TAU/16)*.627,-.086,sin(i*TAU/16)*.627)
		ell(p,Vector3(.11,.302,.11),WHITE if i%2 else 0xffca50,O,GLOSS)
	cyl(Y*.535,.365,.391,WHITE,O,GLOSS,.614)
	cyl(Y*.798,.218,.193,0x305593,O,GLOSS,1.673)
	cyl(Y*.893,.328,.021,DARK)
	ring(Y*.889,.34,.047,GOLD,O,METAL)
	for s in [-1,1]:
		ring(Vector3(.374*s,.515,0),.146,.035,GOLD,FACE,METAL,Vector3(1,1,1.612))

func tree() -> void:
	cyl(Y*-1.036,.303,.366,0xa34227,O,GLOSS,1.201)
	ring(Y*-.898,.36,.045,WHITE)
	cyl(Y*-.687,.122,.53,WOOD)
	for i in 4:
		var y := -.351+.369*i
		var r := .75-.144*i
		cyl(Y*y,r,.791,0x107751 if i%2 else 0x158053,O,MATTE,.075)
		ring(Y*(y-.315),r*.931,.031,0x24ad65)
		for j in 9:
			var a := j*TAU/9 + .577*i
			var p := Vector3(cos(a)*r*.9,y-.274+sin(a*4)*.078,sin(a)*r*.9)
			ell(p,Vector3.ONE*.119,[RED,GOLD,WHITE,BLUE][(j+i)%4],O,GLOSS)
	for i in 5:
		var a := i*TAU/5
		ell(Vector3(sin(a)*.091,1.036+cos(a)*.091,0),Vector3(.084,.181,.074),GOLD,Z*(-a),METAL)

func engine() -> void:
	box(Y*-.153,Vector3(1.399,.731,.861),0x515867,.082,O,METAL)
	box(Y*-.513,Vector3(1.188,.161,.87),DARK,.041)
	for s in [-1,1]:
		box(Vector3(0,.267,.233*s),Vector3(1.506,.374,.486),0x9ca8b2,.075,X*.419*s,METAL)
		box(Vector3(0,.434,.297*s),Vector3(1.433,.118,.402),RED,.051,X*.419*s,GLOSS)
		for i in 4:
			var x := -.501+i*.326
			cyl(Vector3(x,.501,.248*s),.069,.107,STEEL,X*.419*s,METAL)
			rod(Vector3(x,.219,.412*s),Vector3(x,-.182,.512*s),.061,STEEL,METAL)
		rod(Vector3(-.636,-.192,.485*s),Vector3(.676,-.192,.485*s),.062,BLACK)
	for i in 3:
		var p := Vector3(.73,-.112+.227*(i%2),-.261+.261*i)
		cyl(p,.154,.139,BLACK,SIDE)
		cyl(p+X*.069,.104,.051,STEEL,SIDE,METAL)
		cyl(p+X*.093,.046,.039,GOLD,SIDE,METAL)

func teddy() -> void:
	var fur := 0xc57339
	var beige := 0xffd08c
	ell(Y*-.271,Vector3(1.243,1.24,1.038),fur)
	ell(Vector3(0,-.272,.36),Vector3(.86,.826,.476),beige)
	ell(Vector3(0,.473,.029),Vector3(1.363,1.057,.969),fur)
	ell(Vector3(0,.382,.439),Vector3(.613,.442,.361),beige)
	ell(Vector3(0,.463,.609),Vector3(.226,.135,.106),DARK,O,GLOSS)
	for s in [-1,1]:
		ell(Vector3(.516*s,.752,.009),Vector3(.443,.462,.346),fur)
		ell(Vector3(.516*s,.765,.151),Vector3(.287,.298,.128),beige)
		ell(Vector3(.249*s,.598,.452),Vector3(.127,.151,.093),BLACK,O,GLOSS)
		ell(Vector3(.26*s,.637,.488),Vector3.ONE*.036,WHITE)
		ell(Vector3(.479*s,-.69,.294),Vector3(.667,.616,.739),fur,Z*(-.214*s))
		ell(Vector3(.479*s,-.682,.607),Vector3(.397,.364,.14),beige)
		ell(Vector3(.653*s,-.257,.18),Vector3(.441,.757,.474),fur,Z*(.427*s))
		ell(Vector3(.147*s,.059,.469),Vector3(.368,.242,.193),RED,Z*.362*s)
	ell(Vector3(0,.07,.558),Vector3.ONE*.198,RED)

func bench_press() -> void:
	for x in [-1,1]:
		var p:Vector3 = X*.896*x
		box(p-Y*.675,Vector3(.183,.109,1.169),BLACK)
		box(p-Y*.45,Vector3(.123,.44,.126),STEEL,.013,O,METAL)
		box(Vector3(.907,-.044,.435*x),Vector3(.136,1.219,.132),STEEL,.019,O,METAL)
		rod(Vector3(.907,-.612,.42*x),Vector3(.341,-.677,.376*x),.047,STEEL,METAL)
	box(Vector3(-.198,-.233,0),Vector3(2.084,.15,.687),0x95283b,.063)
	box(Vector3(-.198,-.181,0),Vector3(1.981,.087,.623),RED,.042)
	rod(Vector3(-1.34,.436,0),Vector3(1.34,.436,0),.042,STEEL,METAL)
	for s in [-1,1]:
		for k in 2:
			var p := Vector3((1.058+k*.117)*s,.436,0)
			cyl(p,.282,.112,BLACK,SIDE)
			ring(p+X*.052*s,.186,.018,GOLD,SIDE)

func drinks() -> void:
	box(O,Vector3(1.492,2.184,.896),0xb41f37,.092,O,GLOSS)
	box(Vector3(-.17,.179,.415),Vector3(1.009,1.608,.131),BLACK,.058)
	for i in 4:
		for j in 5:
			var p := Vector3(-.527+i*.236,-.409+.279*j,.449)
			cyl(p,.084,.225,[RED,GOLD,BLUE,SEA][(i+j)%4],O,GLOSS)
			cyl(p+Y*.109,.076,.018,STEEL,O,METAL)
			cyl(p,.086,.041,WHITE)
	box(Vector3(-.17,.175,.532),Vector3(.941,1.453,.029),0x8be4fc,.013,O,GLASS)
	box(Vector3(.495,.401,.443),Vector3(.311,.885,.076),BLACK,.032)
	box(Vector3(.495,.684,.479),Vector3(.229,.153,.022),0x52dcb2)
	for x in [-1,0,1]:
		for j in 3:
			cyl(Vector3(.495+.076*x,.508-j*.121,.493),.03,.024,GOLD if j==2 else WHITE,FACE)
	box(Vector3(-.17,-.819,.442),Vector3(.901,.219,.089),BLACK,.035)
	box(Vector3(-.17,-.776,.476),Vector3(.814,.063,.029),STEEL,.014,O,METAL)

func motorbike() -> void:
	for s in [-1,1]:
		var p := Vector3(.881*s,-.318,0)
		ring(p,.311,.087,BLACK,FACE)
		ring(p,.214,.022,STEEL,FACE,METAL)
		cyl(p,.122,.203,STEEL,FACE,METAL)
		for i in 8:
			rod(p,p+Vector3(cos(i*TAU/8),sin(i*TAU/8),0)*.221,.011,STEEL,METAL)
		rod(Vector3(.881,-.307,.109*s),Vector3(.601,.497,.109*s),.036,STEEL,METAL)
		rod(Vector3(-.882,-.312,.113*s),Vector3(.053,-.222,.113*s),.052,STEEL,METAL)
		rod(Vector3(-.976,-.144,.214*s),Vector3(-.106,-.291,.214*s),.064,STEEL,METAL)
		rod(Vector3(.587,.46,0),Vector3(.433,.639,.432*s),.029,BLACK)
	box(Vector3(-.414,.176,0),Vector3(1.063,.17,.456),BLACK,.084,Z*-.073)
	ell(Vector3(.202,.186,0),Vector3(.833,.426,.622),RED,Z*.149,GLOSS)
	box(Vector3(-.05,-.164,0),Vector3(.696,.461,.46),0x475465,.079,O,METAL)
	for i in 5:
		box(Vector3(-.063,-.266+.06*i,0),Vector3(.591,.026,.577),STEEL,.012,O,METAL)
	cyl(Vector3(.745,.352,0),.172,.218,BLACK,SIDE)
	cyl(Vector3(.849,.352,0),.147,.074,0xffcd70,SIDE,GLOSS)
	ell(Vector3(-.906,.105,0),Vector3(.191,.171,.414),RED,O,GLOSS)
	for s in [-1,1]:
		rod(Vector3(.538,.561,.239*s),Vector3(.531,.672,.342*s),.011,STEEL,METAL)
		ell(Vector3(.531,.677,.342*s),Vector3(.052,.073,.152),BLACK,O,GLOSS)

func wheelbarrow() -> void:
	var p := Vector3(.756,-.353,0)
	ring(p,.274,.073,BLACK,FACE)
	cyl(p,.214,.114,RED,FACE)
	cyl(p,.066,.247,STEEL,FACE,METAL)
	for s in [-1,1]:
		rod(p+Z*.109*s,Vector3(-1.052,.171,.419*s),.039,STEEL,METAL)
		rod(Vector3(-.668,-.669,.31*s),Vector3(-.413,-.111,.31*s),.036,STEEL,METAL)
		rod(Vector3(-.799,.105,.389*s),Vector3(-1.069,.186,.423*s),.052,RED)
		box(Vector3(0,.091,.464*s),Vector3(1.55,.447,.072),0x408fad,.03,X*.289*s)
		box(Vector3(-.733*s,.085,0),Vector3(.064,.446,.998),0x3e799c,.025,Z*.331*s)
	box(Y*-.116,Vector3(1.419,.08,.901),STEEL)
	for j in 8:
		var v := Vector3(-.501+.499*(j%3),.136+.306*floori(j/6.0),-.217+.431*(floori(j/3.0)%2))
		if j > 5:
			v += Vector3(.193,0,.217)
		ell(v,Vector3(.488,.477,.44),0x418c45,O,GLOSS)
		for k in 3:
			ring(v,.221,.015,0x275335,Vector3(0,k*PI/3,PI/2),MATTE,Vector3(1.064,1,1.047))

func pickles() -> void:
	cyl(O,.594,1.482,0xd3f9ce,O,GLASS)
	cyl(Y*-.791,.549,.138,0xa1c360,O,GLOSS)
	cyl(Y*.745,.506,.14,0x8ccc6e,O,GLASS)
	ring(Y*-.704,.547,.051,0x9dca8b,O,GLOSS)
	ring(Y*.671,.548,.052,0xe2efc4,O,GLASS)
	cyl(Y*.796,.517,.118,GOLD,O,METAL)
	for i in 24:
		var a := i*TAU/24
		cyl(Vector3(sin(a)*.512,.794,cos(a)*.512),.012,.079,0xc97328)
	begin("liquid",Vector3(0,-.699,0))
	cyl(Y*.628,.546,1.255,0xb6d84e,O,GLASS)
	for i in 10:
		var a := i*TAU/10
		var p := Vector3(cos(a)*.383,.598+.08*sin(i*1.35),sin(a)*.383)
		ell(p,Vector3(.221,1.097,.21),[0x5f8928,0x395b2c,0x99a638][i%3],Vector3(.14*sin(i),0,.136*cos(i)),GLOSS)
		ell(Vector3(cos(a)*.418,.149+sin(i*5.1)*.067,sin(a)*.418),Vector3(.106,.152,.091),0xfb7931)
