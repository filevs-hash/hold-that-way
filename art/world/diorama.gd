extends Node3D
## Static scenery painter. Geometry is accumulated in local space and baked in
## batches. No per-brick nodes, per-window materials, or textures to stream.

const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const O := Vector3.ZERO
const CREAM := 0xffe6b4
const SUN := 0xffc845
const BLUE := 0x3067ad
const INK := 0x25364d
const RED := 0xd95339
const WOOD := 0xb66437
const WHITE := 0xfff8df
const GLASS := 0x63b5d3
const GREEN := 0x63ae56
const BROWN := 0x633f3c

var visual := true
var frame := Transform3D.IDENTITY
var _stack: Array[Transform3D] = []
var _vertices := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()
var _faces := PackedInt32Array()
var _material: StandardMaterial3D
var _palette := {}
var _spheres := {}

func push(p: Vector3, yaw := 0.0, roll := 0.0, pitch := 0.0):
	_stack.append(frame)
	frame *= Transform3D(Basis.from_euler(Vector3(pitch,yaw,roll)),p)

func pop():
	frame = _stack.pop_back()

func bake(label: String, parent: Node3D = self, shadows := true) -> MeshInstance3D:
	if _vertices.is_empty():
		return null
	if not _material:
		_material = StandardMaterial3D.new()
		_material.vertex_color_use_as_albedo = true
		_material.vertex_color_is_srgb = true
		_material.roughness = 0.95
		_material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = _vertices
	arr[Mesh.ARRAY_NORMAL] = _normals
	arr[Mesh.ARRAY_COLOR] = _colors
	arr[Mesh.ARRAY_INDEX] = _faces
	var result := MeshInstance3D.new()
	result.name = label
	if label.begins_with("District") or label=="Ceiling":
		result.visibility_range_end=57.0
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
	mesh.surface_set_material(0,_material)
	result.mesh = mesh
	if not shadows:
		result.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(result)
	_vertices = PackedVector3Array()
	_colors = PackedColorArray()
	_normals = PackedVector3Array()
	_faces = PackedInt32Array()
	return result

func pigment(c: int) -> Color:
	if not _palette.has(c):
		_palette[c] = Color.hex((c << 8) | 255)
	return _palette[c]

func _face(a: Vector3,b: Vector3,c: Vector3,d: Vector3,n: Vector3,col: Color):
	var i := _vertices.size()
	_vertices.append(a)
	_vertices.append(b)
	_vertices.append(c)
	_vertices.append(d)
	for j in 4:
		_normals.append(n)
		_colors.append(col)
	_faces.append(i)
	_faces.append(i+2)
	_faces.append(i+1)
	_faces.append(i)
	_faces.append(i+3)
	_faces.append(i+2)

func block(p: Vector3, size: Vector3, color: int):
	if not visual:
		return
	var a := frame * p
	var x := frame.basis.x * (size.x*0.5)
	var y := frame.basis.y * (size.y*0.5)
	var z := frame.basis.z * (size.z*0.5)
	var tint := pigment(color)
	_face(a-x-y+z,a+x-y+z,a+x+y+z,a-x+y+z,frame.basis.z,tint)
	_face(a+x-y-z,a-x-y-z,a-x+y-z,a+x+y-z,-frame.basis.z,tint)
	_face(a+x-y+z,a+x-y-z,a+x+y-z,a+x+y+z,frame.basis.x,tint)
	_face(a-x-y-z,a-x-y+z,a-x+y+z,a-x+y-z,-frame.basis.x,tint)
	_face(a-x+y+z,a+x+y+z,a+x+y-z,a-x+y-z,frame.basis.y,tint)
	_face(a-x-y-z,a+x-y-z,a+x-y+z,a-x-y+z,-frame.basis.y,tint.darkened(0.1))

func beam(start: Vector3, end: Vector3, radius: float, color: int, sides := 8, tip := -1.0):
	if not visual:
		return
	var a := frame * start
	var b := frame * end
	var n := (b-a).normalized()
	var x := n.cross(X if absf(n.x) < 0.9 else Y).normalized()
	var y := n.cross(x)
	var r := radius if tip < 0 else tip
	var t := pigment(color)
	var old := x
	for j in range(1,sides+1):
		var angle := TAU*j/sides
		var u := x*cos(angle)+y*sin(angle)
		_face(a+old*radius,a+u*radius,b+u*r,b+old*r,((old+u)*0.5+n*(radius-r)/a.distance_to(b)).normalized(),t)
		for top in [true,false]:
			var i := _vertices.size()
			_vertices.append(b if top else a)
			_vertices.append(b+old*r if top else a+u*radius)
			_vertices.append(b+u*r if top else a+old*radius)
			for k in 3:
				_normals.append(n if top else -n)
				_colors.append(t)
			_faces.append(i)
			_faces.append(i+2)
			_faces.append(i+1)
		old = u

func ball(p: Vector3, radii: Vector3, color: int, detail := 8):
	if not visual:
		return
	if not _spheres.has(detail):
		var sp := SphereMesh.new()
		sp.radial_segments = detail
		sp.rings = maxi(3,detail/2)
		_spheres[detail] = sp.get_mesh_arrays()
	var arr: Array = _spheres[detail]
	var base := _vertices.size()
	var t := pigment(color)
	for v: Vector3 in arr[Mesh.ARRAY_NORMAL]:
		_vertices.append(frame * (p+radii*v))
		_normals.append(frame.basis * (v/radii).normalized())
		_colors.append(t.darkened(0.07*(1-v.y)))
	for i in arr[Mesh.ARRAY_INDEX]:
		_faces.append(base+i)

func sign_text(p: Vector3, words: String, height: float, ink := INK):
	if not visual:
		return
	var label := Label3D.new()
	label.transform = frame * Transform3D(Basis.IDENTITY,p)
	label.text = words
	label.font_size = 64
	label.pixel_size = height/64
	label.outline_size = 0
	label.modulate = pigment(ink)
	label.shaded = false
	label.double_sided = false
	label.visibility_range_end = 29.0
	add_child(label)

func sunlight(sky: int, horizon: int, ambient: int, tint: int, density := 0.004):
	if not visual:
		return
	var world := WorldEnvironment.new()
	var env := Environment.new()
	var back := ProceduralSkyMaterial.new()
	back.sky_top_color = pigment(sky)
	back.sky_horizon_color = pigment(horizon)
	back.ground_horizon_color = pigment(horizon)
	back.ground_bottom_color = pigment(sky)
	back.sky_curve = 0.24
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = back
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = pigment(ambient)
	env.ambient_light_energy = 0.42
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.fog_enabled = true
	env.fog_density = density
	env.fog_light_color = pigment(horizon)
	env.fog_sky_affect = 0.05
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-47,32,0)
	sun.light_color = pigment(tint)
	sun.light_energy = 0.58
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 31
	sun.shadow_bias = 0.12
	sun.shadow_normal_bias = 2.3
	sun.shadow_opacity = 0.92
	add_child(sun)

func tree(p: Vector3, s := 1.0, autumn := false):
	if not visual:
		return
	push(p)
	beam(O,Y*2.85*s,s*0.19,BROWN,7,s*0.11)
	for i in 5:
		var u := (Y*(2.6+0.12*i)+Vector3(cos(i*2.4),0,sin(i*2.4))*1.12)*s
		beam(Y*1.35*s,u,s*0.09,WOOD,6,s*0.05)
		ball(u,Vector3(1.13,1.30,1.22)*s,([0xd77232,0xffac29,0xf2bd3c] if autumn else [0x367545,0x569942,0x86b93e])[i%3],7)
	ball(Y*3.92*s,Vector3(1.5,1.25,1.45)*s,0xffc33e if autumn else 0x92be48)
	pop()

func pot(p: Vector3, size := 1.0, blossoms := false):
	if not visual:
		return
	push(p)
	beam(O,Y*0.39*size,0.17*size,0xb64c34,10,0.25*size)
	beam(Y*0.32*size,Y*0.4*size,0.27*size,0xf19159,10)
	beam(Y*0.40*size,Y*0.41*size,0.21*size,BROWN)
	for i in 6:
		push(Y*0.39*size,i*2.4,-0.41-i*0.126)
		var h := (0.32+0.06*(i%3))*size
		ball(Y*h*0.81,Vector3(0.12*size,h,0.061*size),[0x306f3a,0x5ca744,0x87bb39][i%3],6)
		if blossoms:
			ball(Y*h*1.58,Vector3.ONE*0.119*size,[RED,SUN,0xee5373][i%3],6)
		pop()
	pop()

func flag(p: Vector3, w := 1.65):
	for i in 3:
		block(p-Y*(0.2*i*w),Vector3(w,0.201*w,0.022),[WHITE,0x008965,0xd63121][i])


func panel_block(p: Vector3, yaw: float, columns: int, floors: int, occupied := true):
	if not visual:
		return
	push(p,yaw)
	var width := columns*3.4
	var height := floors*3.05
	block(Vector3(0,height/2,-3.98),Vector3(width,height,7.8),0x89776c)
	block(Vector3(0,height+0.07,-3.98),Vector3(width+0.55,0.27,8.35),0x7d777a)
	for i in columns:
		for j in floors:
			push(Vector3((i-(columns-1)*0.5)*3.4,j*3.05,0))
			var key := i*25+j*37
			var balcony := i%4 in [1,2] and j>0
			var wall: int = [0xf3d29b,0xe3c7ac,0xe9ceb1,0xc0caca,0xffdda6,0xe3b995][key%6]
			if i%4 in [1,2]:
				wall = 0xc98e69 if i%4==1 else 0xc5c6ae
			block(Vector3(0,1.52,-0.047),Vector3(3.355,3.015,0.155),wall)
			if i==columns/2 and j==0:
				block(Y*1.25,Vector3(2.2,2.50,0.16),INK)
				block(Y*1.22+Z*0.1,Vector3(2.0,2.39,0.08),0x398884)
				for s in [-1,1]:
					block(Vector3(s*0.5,1.57,0.17),Vector3(0.82,1.27,0.09),INK)
					block(Vector3(s*0.21,1.14,0.25),Vector3(0.05,0.45,0.05),CREAM)
				block(Y*2.7+Z*0.76,Vector3(3.3,0.17,2.1),0xb9ac9f)
				block(Y*2.54+Z*1.82,Vector3(2.5,0.4,0.08),BLUE)
				sign_text(Y*2.54+Z*1.865,"БЛ. 18 • ВХ. Б",0.26,WHITE)
				pop()
				continue
			var h := 2.34 if balcony else 1.52
			var center := 2.36-h*0.5
			block(Y*center+Z*0.054,Vector3(2.43,h+0.22,0.11),0x626065)
			block(Y*center+Z*0.11,Vector3(2.34,h+0.15,0.07),WHITE)
			for s in [-1,1]:
				var glass: int = [0x457289,0x6796a6,0x3f657a,0x2d4d69,0x5e808f,0x355f7d,0x375369][(key+s+7)%7]
				block(Vector3(s*0.563,center,0.159),Vector3(1.055,h,0.04),glass)
				if key%3 != 2:
					block(Vector3(s*0.923,center,0.186),Vector3(0.31,h,0.036),[0xe9b999,0xea9d67,CREAM,0x8db0aa][(key+s+4)%4])
			block(Vector3(0,2.36-h-0.09,0.13),Vector3(2.56,0.102,0.37),0xebe4ca)
			if balcony:
				block(Vector3(0,0.046,0.56),Vector3(3.4,0.164,1.33),0x8d8982)
				block(Vector3(0,0.525,1.166),Vector3(3.31,0.79,0.1),[0x4c8799,0xe07846,0x887d77,0x94af9d][(key+i*3)%4])
				block(Vector3(0,1.044,1.166),Vector3(3.43,0.083,0.1),INK)
				for s in [-1,1]:
					block(Vector3(s*1.635,0.56,1.166),Vector3(0.09,1.06,0.119),CREAM)
					block(Vector3(s*1.635,0.55,0.59),Vector3(0.12,1.04,1.04),wall)
				if key%6==2:
					flag(Vector3(0,0.92,1.237))
				elif key%4==1:
					beam(Vector3(-1.6,2.13,1.15),Vector3(1.6,2.13,1.15),0.015,BROWN,4)
					for k in 4:
						block(Vector3(-1.1+k*0.72,1.65+0.08*(k%2),1.15),Vector3(0.59,0.95-0.16*(k%2),0.037),[WHITE,RED,0x6995b8,0xffc971][k])
				elif occupied and j<=3 and key%3==0:
					neighbor(Vector3(0,0.1,0.94))
			elif key%5==1:
				block(Vector3(0.71,0.43,0.22),Vector3(0.97,0.54,0.33),0xe6e1d1)
				beam(Vector3(0.63,0.43,0.39),Vector3(0.63,0.43,0.42),0.207,0x5a7078,9)
				beam(Vector3(0.63,0.43,0.43),Vector3(0.63,0.43,0.46),0.065,WHITE,6)
			elif j==0 and key%2==0:
				for k in 7:
					block(Vector3((k-3)*0.349,center,0.25),Vector3(0.032,h,0.034),INK)
			pop()
		if i%3==0:
			beam(Vector3((i-columns*0.5)*3.4+0.15,0,0.219),Vector3((i-columns*0.5)*3.4+0.15,height,0.219),0.078,0x86867a,6)
	pop()

func neighbor(p: Vector3):
	push(p)
	ball(Y*1.08,Vector3(0.355,0.46,0.27),0x8c5386)
	ball(Y*1.595,Vector3(0.294,0.304,0.27),0xd3c5b6)
	ball(Y*1.84,Vector3(0.161,0.185,0.16),WHITE)
	ball(Vector3(0,1.55,0.084),Vector3(0.241,0.25,0.231),0xf0af84)
	ball(Vector3(0,1.5,0.299),Vector3(0.053,0.061,0.081),0xf49c7a)
	for s in [-1,1]:
		ball(Vector3(0.089*s,1.557,0.301),Vector3(0.076,0.072,0.025),INK)
		ball(Vector3(0.09*s,1.558,0.318),Vector3(0.05,0.051,0.022),0xabc4b4)
		ball(Vector3(0.235*s,1.026,0.28),Vector3(0.083,0.075,0.117),0xf0af84)
	pop()

func van(p: Vector3, yaw: float, paint := 0):
	if not visual:
		return
	var enamel: int = [0xffaf26,0x2bb9a5,0xef593a,0x65a4ef,0xaa67d1,0xabd439,0xff8bab][posmod(paint,7)]
	push(p,yaw)
	block(Y*0.092,Vector3(2.09,0.035,4.1),0x383644)
	block(Y*0.46,Vector3(2.08,0.39,4.25),INK)
	block(Y*1.055+Z*0.07,Vector3(2.32,1.17,4.91),enamel)
	block(Y*1.62-Z*0.676,Vector3(2.31,2.136,3.40),0xf9edc9)
	block(Y*2.248+Z*0.75,Vector3(2.236,0.806,1.06),enamel)
	block(Y*2.628-Z*0.55,Vector3(2.308,0.161,3.857),enamel)
	push(Vector3(0,2.059,1.715),0,0,-0.483)
	block(O,Vector3(2.219,1.214,0.886),enamel)
	block(Z*0.45,Vector3(2.117,1.025,0.139),INK)
	block(Z*0.519,Vector3(2.021,0.93,0.024),0x417794)
	block(Vector3(0,0.372,0.535),Vector3(2.019,0.16,0.016),0x79afb8)
	for s in [-1,1]:
		beam(Vector3(s*0.51-0.34,-0.4,0.55),Vector3(s*0.51+0.347,-0.246,0.55),0.021,INK,5)
	pop()
	block(Vector3(0,1.498,2.31),Vector3(2.287,0.342,0.44),enamel)
	block(Vector3(0,2.69,-0.326),Vector3(2.296,0.137,4.1),CREAM)
	block(Vector3(0,2.74,0.41),Vector3(2.329,0.099,2.98),enamel)
	block(Vector3(0,0.60,2.571),Vector3(2.436,0.227,0.309),INK)
	block(Vector3(0,0.967,2.543),Vector3(1.303,0.458,0.132),INK)
	for k in 3:
		block(Vector3(0,0.868+k*0.125,2.612),Vector3(1.23,0.051,0.032),0x8a9a9d)
	block(Vector3(0,0.58,2.74),Vector3(0.88,0.181,0.071),WHITE)
	sign_text(Vector3(0,0.581,2.781),"Р 0018 МА",0.133)
	for s in [-1,1]:
		block(Vector3(s*1.164,1.32,-0.78),Vector3(0.05,0.551,3.2),enamel)
		block(Vector3(s*1.163,0.65,0),Vector3(0.054,0.24,4.912),enamel)
		block(Vector3(s*1.161,2.05,1.38),Vector3(0.081,0.96,1.01),INK)
		block(Vector3(s*1.20,2.063,1.378),Vector3(0.046,0.848,0.922),0x40718b)
		block(Vector3(s*1.172,1.38,1.13),Vector3(0.055,0.095,0.306),INK)
		block(Vector3(s*1.169,1.364,-0.3),Vector3(0.055,0.093,0.31),INK)
		beam(Vector3(s*1.069,1.75,1.84),Vector3(s*1.375,1.84,1.84),0.053,INK)
		ball(Vector3(s*1.423,1.914,1.83),Vector3(0.133,0.244,0.134),INK)
		push(Vector3(s*1.166,2.03,-0.741),s*PI/2)
		sign_text(Z*0.012,"ХАМАЛИ",0.48)
		sign_text(Vector3(0,-0.243,0.015),"БЪРЗО И ПОЧТИ ЗДРАВО",0.151)
		pop()
		beam(Vector3(s*0.912,1.114,2.47),Vector3(s*0.912,1.114,2.623),0.227,INK,12)
		beam(Vector3(s*0.912,1.114,2.62),Vector3(s*0.912,1.114,2.666),0.18,WHITE,12)
		block(Vector3(s*0.943,0.793,2.562),Vector3(0.293,0.109,0.095),0xdf6025)
		for a in [1.71,-1.62]:
			beam(Vector3(s*0.836,0.465,a),Vector3(s*1.25,0.465,a),0.466,0x202634,14)
			beam(Vector3(s*1.251,0.465,a),Vector3(s*1.269,0.465,a),0.26,0xd3dabb,12)
			beam(Vector3(s*1.263,0.465,a),Vector3(s*1.299,0.465,a),0.14,INK,8)
		for k in 8:
			var stain := 0.045 + 0.042*cos(k*8.46)
			ball(Vector3(s*1.2,0.7+0.128*sin(k*2),0.84-0.236*k),Vector3(0.015,stain,stain*2.1),0xae6436,5)
	pop()

func clouds(p: Vector3, width := 52.0):
	for i in 6:
		var q := p+Vector3((i-2.5)*width*0.27,4*sin(i*1.54),0)
		ball(q,Vector3(6,1.5,2.2),WHITE,7)
		ball(q+Y,Vector3(2.8,2.5,2.2),WHITE,7)

