extends RefCounted
## A small loft tool used only when a new character/outfit combination is first
## requested. All surfaces share one indexed, vertex-painted, skinned mesh.

var points := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var indices := PackedInt32Array()
var bones := PackedInt32Array()
var weights := PackedFloat32Array()

# Rows are (height, half width, half depth, depth offset) from bottom to top.
# "squareness" is the exponent of the superellipse of each horizontal ring.
func loft(bone:int, center:Vector3, rows:Array, tint:Color, count := 12, axes := Basis.IDENTITY, squareness := 1.0, mix_bone := -1, mix_rows := []) -> void:
	var start := points.size()
	for j in rows.size():
		var r:Vector4 = rows[j]
		var slope:Vector4 = rows[mini(j+1, rows.size()-1)] - rows[maxi(0, j-1)]
		var blend:float = 0 if mix_bone == -1 else mix_rows[j]
		for i in count:
			var a := TAU*i/count
			var x := cos(a)
			var z := sin(a)
			var u := signf(x)*pow(absf(x),squareness)
			var w := signf(z)*pow(absf(z),squareness)
			var tangent := Vector3(-r.y*signf(z)*pow(absf(z),2-squareness),0,r.z*signf(x)*pow(absf(x),2-squareness))
			var vertical := Vector3(slope.y*u, slope.x, slope.z*w+slope.w)
			var n := vertical.cross(tangent).normalized()
			if j == 0: n = Vector3.DOWN
			elif j == rows.size()-1: n = Vector3.UP
			var p := center + axes*Vector3(r.y*u,r.x,r.z*w+r.w)
			points.append(p)
			normals.append(axes*n)
			colors.append(tint.darkened(0.13*(1.0-(axes*n).y)))
			bones.append(bone)
			bones.append(maxi(0,mix_bone))
			bones.append(0)
			bones.append(0)
			weights.append(1.0-blend)
			weights.append(blend)
			weights.append(0)
			weights.append(0)
			if j:
				var idx := start + (j-1)*count + i
				var next := start + (j-1)*count + (i+1)%count
				indices.append(idx)
				indices.append(next)
				indices.append(idx+count)
				indices.append(next)
				indices.append(next+count)
				indices.append(idx+count)

func oval(b:int, p:Vector3, size:Vector3, color:Color, n:=10, axes:=Basis.IDENTITY, shape:=1.0) -> void:
	var rows := []
	var lat := maxi(5, n/2)
	for j in lat + 1:
		var a := PI * (j/float(lat)-0.5)
		var r := pow(maxf(0.0, cos(a)), shape)
		rows.append(Vector4(signf(sin(a))*pow(absf(sin(a)),shape)*size.y,size.x*r,size.z*r,0))
	loft(b,p,rows,color,n,axes,shape)

func spindle(b:int, a:Vector3, end:Vector3, r:float, s:float, color:Color, n:=10) -> void:
	var d := a.distance_to(end)
	if d < 0.0001: return
	var axes := Basis(Quaternion(Vector3.UP, a.direction_to(end)))
	loft(b,a,[
		Vector4(-0.74*r,0,0,0),
		Vector4(-0.48*r,r*0.81,r*0.81,0),
		Vector4(0,r,r,0),
		Vector4(d,s,s,0),
		Vector4(d+0.48*s,s*0.81,s*0.81,0),
		Vector4(d+0.74*s,0,0,0)
	],color,n,axes)

func line(b:int, path:PackedVector3Array, radius:float, color:Color, n:=6) -> void:
	for i in path.size()-1:
		spindle(b,path[i],path[i+1],radius,radius,color,n)

func finish() -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = points
	a[Mesh.ARRAY_NORMAL] = normals
	a[Mesh.ARRAY_COLOR] = colors
	a[Mesh.ARRAY_INDEX] = indices
	a[Mesh.ARRAY_BONES] = bones
	a[Mesh.ARRAY_WEIGHTS] = weights
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.77
	mesh.surface_set_material(0,mat)
	return mesh
