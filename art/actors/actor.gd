extends Node3D
## Motor-independent presentation. The server controls the actual character
## capsule. Client bone transforms never determine hits, damage or a delivery.
const Pattern := preload("res://art/actors/pattern.gd")
const Rag := preload("res://art/actors/ragdoll.gd")
const Props := preload("res://art/actors/props.gd")

static var _meshes := {}
static var _props := {}
var rig:Skeleton3D
var suit:Pattern
var body:MeshInstance3D
var prop:MeshInstance3D
var rag:Node3D
var bones:Array[Transform3D] = []
var previous:Array[Transform3D] = []
var _recovery := 0.0
var _step := 0.0
var _clock := 0.0
var _pace := 0.0
var _last_pace := 0.0
var _crouch := 0.0
var _seat := 0.0
var _jump := 0.0
var _wiggle := 0.0
var _swing := 0.0
var _hold := [0.0,0.0]
var _targets := [Vector3.ZERO,Vector3.ZERO]
var _feet := [0.0,0.0]
var _slope := [Vector3.UP,Vector3.UP]
var _step_target := [0.0,0.0]
var _tick := 0
var _id := 0
var _act := ""
var _head_scale := 1.0
var _look := 0.0
var _brace := 0.0
var _search := 0.0
var _crawl := 0.0
var _positions := [Vector3.ZERO,Vector3.ZERO]

func setup(id:int, outfit:int = 0):
	if is_instance_valid(rag):
		rag.queue_free()
		rag = null
	if is_instance_valid(rig):
		rig.queue_free()
		prop = null
	_id = clampi(id,0,3)
	_clock = _id*0.957
	suit = Pattern.new(_id,outfit)
	rig = Skeleton3D.new()
	rig.name = "Skeleton3D"
	add_child(rig)
	bones.resize(Pattern.BONES.size())
	for i in Pattern.BONES.size():
		rig.add_bone(Pattern.BONES[i])
		var parent:int = Pattern.PARENTS[i]
		var at := suit.p[i]
		if parent >= 0:
			rig.set_bone_parent(i,parent)
			at -= suit.p[parent]
		rig.set_bone_rest(i,Transform3D(Basis.IDENTITY,at))
		bones[i] = Transform3D(Basis.IDENTITY,suit.p[i])
	rig.reset_bone_poses()
	var key := Vector2i(_id,outfit)
	if not _meshes.has(key):
		_meshes[key] = suit.make()
		# Discard the temporary assembly buffers. The final mesh is shared.
		suit.g = null
	body = _skin(_meshes[key])
	body.name = Pattern.BONES[0]+"Mesh"
	pose(0.0,0.0,Vector3.INF,Vector3.INF,"idle")

func _skin(mesh:ArrayMesh) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.skin = rig.create_skin_from_rest_transforms()
	instance.skeleton = NodePath("..")
	instance.custom_aabb = AABB(Vector3(-2,-0.5,-2),Vector3(4,3.8,4))
	rig.add_child(instance)
	return instance

func big_head(factor:float):
	_head_scale = clampf(factor,0.65,1.8)

func _physics_process(_dt:float):
	if not rig or _act in ["sit","fall","jump","dance"] or not is_visible_in_tree(): return
	_tick += 1
	if _tick % 3 != 1: return
	var world := get_world_3d().direct_space_state
	for side in 2:
		var at := to_global(_positions[side])
		var query := PhysicsRayQueryParameters3D.create(at+Vector3.UP*0.34,at-Vector3.UP*0.29,1)
		var floor_hit := world.intersect_ray(query)
		if floor_hit:
			_step_target[side] = clampf(to_local(floor_hit.position).y,-0.182,0.245)
			_slope[side] = (global_basis.inverse()*floor_hit.normal).normalized()
		else:
			_step_target[side] = 0.0
			_slope[side] = Vector3.UP

# Solve a two-bone chain. The pole gives the preferred direction of the joint
# even when the target is exactly underneath the origin or beyond reach.
func _ik(index:int, start:Vector3, target:Vector3, pole:Vector3, length:float, roll:Basis):
	var axis := target-start
	if axis.length_squared() < 0.00001: axis = Vector3.DOWN*0.01
	var d := clampf(axis.length(),0.054,length*1.998)
	axis = axis.normalized()
	var offset := pole.slide(axis)
	if offset.length_squared() < 0.0001: offset = Vector3.RIGHT.slide(axis)
	if offset.length_squared() < 0.0001: offset = Vector3.BACK.slide(axis)
	var mid := start+axis*d*0.5+offset.normalized()*sqrt(maxf(0,length*length-d*d*0.25))
	var end := start+axis*d
	bones[index] = Transform3D(Basis(Quaternion(Vector3.DOWN,start.direction_to(mid))),start)
	bones[index+1] = Transform3D(Basis(Quaternion(Vector3.DOWN,mid.direction_to(end))),mid)
	bones[index+2] = Transform3D(roll,end)

func pose(delta:float, speed:float, left:Vector3, right:Vector3, action:String):
	if not rig: return
	var dt := clampf(delta,0.0,0.067)
	_clock += dt
	if action == "fall":
		if _act != "fall":
			rag = Rag.new()
			add_child(rag)
			rag.start(suit,bones,speed)
			if prop: prop.visible = false
		_act = action
		rag.follow(bones)
		_apply_pose()
		return
	if is_instance_valid(rag):
		previous = bones.duplicate()
		_search = 1.33 if _id == 1 else 0.0
		_recovery = 1.0
		rag.queue_free()
		rag = null
	_act = action
	if action == "sit" and not prop:
		if not _props.has(_id):
			_props[_id] = Props.new().make(suit)
		prop = _skin(_props[_id])
		prop.name = "YardProp"
	if prop: prop.visible = action == "sit"
	var ease := 1.0-exp(-dt*12.0)
	var walking := action in ["walk","special","crouch","run"]
	var dance := action == "dance"
	var run := clampf((speed-2.0)*0.45,0.0,1.0)
	_pace = lerpf(_pace,clampf(speed*0.86,0,1) if walking else 0.0,ease)
	_step = fmod(_step+dt*(6.46+minf(speed,5.0)*1.58)*[1.07,0.978,0.9,1.168][_id],TAU)
	_crouch = move_toward(_crouch,float(action == "crouch"),dt*5.7)
	_jump = move_toward(_jump,float(action == "jump"),dt*7.4)
	_crawl = move_toward(_crawl,float(action == "crouch" and speed>0.15),dt*4.19)
	_seat = 1.0 if action == "sit" else move_toward(_seat,0,dt*4.8)
	var breath := sin(_clock*(2.25 if _id != 1 else 2.67))
	var beat := sin(_step)*_pace
	var sway := cos(_step*2.0)*_pace
	var weight := sin(_step-0.8)*_pace
	var carrying := left.is_finite() or right.is_finite()
	_brace = move_toward(_brace,float(carrying),dt*8.0)
	_search = maxf(0.0,_search-dt)
	var reach_y := to_local(left if left.is_finite() else right).y if carrying else 1.0
	var strain := sin(39.0*_clock)*0.013 if _id == 3 and carrying else 0.0
	var flourish := sin(_clock*7.65) if dance else 0.0
	var sit := _seat > 0.8
	var munch := (sin(_clock*1.92)+1.0)*0.5
	var gesture := sin(_clock*5.63)
	var punch := 0.0
	if action == "special":
		punch = 0.22+sin(_clock*12.0)*0.095
	var lurch := _pace-_last_pace
	_last_pace = _pace
	_swing += dt*(-_wiggle*118.0-_swing*7.4+sway*2.5+breath*0.53)+lurch*0.6
	_wiggle = clampf(_wiggle+dt*_swing,-0.052,0.052)
	for side in 2:
		_feet[side] = lerpf(_feet[side],_step_target[side],ease)
	var floor_offset := minf(_feet[0],_feet[1])*0.53 if walking else 0.0
	var pelvis_y := suit.hip-0.016+floor_offset
	pelvis_y -= _pace*0.035+0.026*sway+_crouch*suit.leg*0.896
	pelvis_y += absf(flourish)*0.104+strain
	pelvis_y -= _brace*clampf(1.0-reach_y,0,suit.leg*0.856)
	pelvis_y = lerpf(pelvis_y,0.571,_seat)
	var pelvis := Vector3(weight*(0.039 if _id < 2 else 0.025)+flourish*0.074,pelvis_y,_crouch*0.196)
	pelvis.y = lerpf(pelvis.y,0.458 if _id < 2 else 0.329,_crawl)
	var root := Basis.from_euler(Vector3(0,beat*0.117,-0.028*weight))
	bones[0] = Transform3D(root,pelvis)
	var lean := -0.07*_pace-0.462*_crouch-run*0.16*_pace-_jump*0.132
	lean = lerpf(lean,-1.388+0.041*beat,_crawl)
	lean -= _brace*(0.183 if _id < 2 else 0.099)
	lean -= clampf(_search,0,1.0)*0.107
	if action == "special":
		lean += [0.231,-0.276,-0.219,-0.481][_id]
	if sit:
		lean = [0.09,0.027,-0.221,-0.126][_id]
	var yaw := -0.125*beat+flourish*0.33
	var twist := -0.057*weight+0.021*sin(_clock*1.6)+flourish*0.126
	if _id == 1 and action == "special": yaw -= 0.411
	var chest := Basis.from_euler(Vector3(lean,yaw,twist))
	var spine := pelvis+Vector3.UP*(0.07+breath*0.007)
	bones[1] = Transform3D(chest,spine)
	bones[2] = bones[1]*Transform3D(Basis(Vector3.RIGHT,_wiggle*1.55),suit.p[2]-suit.p[1]+Vector3(0,_wiggle,-punch if _id == 0 else 0.0))
	bones[19] = bones[1]*Transform3D(Basis(Vector3.BACK,weight*0.108),suit.p[19]-suit.p[1]+Vector3(0,_wiggle*0.671,0))
	bones[3] = Transform3D(chest,bones[1]*(suit.p[3]-suit.p[1]))
	_look = lerpf(_look,0.19*sin(_clock*1.43) if not carrying else 0.0,ease)
	var nod := -0.157 if carrying else -0.351*_crawl
	nod += 0.082*breath + 0.059*sway + 0.166*flourish
	var turn := _look+beat*0.057
	if sit:
		nod += [-0.196*munch,-0.081+gesture*0.056,-0.424,-0.442][_id]
		turn += [0.136,-0.216,0.152,0.062][_id]
		twist += [0.059,0.183,-0.097,0.064][_id]
	if _search > 0.0:
		turn += sin(_search*7.977)*0.412
		nod -= 0.329*sin(minf(PI*0.5,_search*4.44))
	var face := Basis.from_euler(Vector3(nod,turn,twist*0.7))*Basis.from_scale(Vector3.ONE*_head_scale)
	bones[4] = Transform3D(face,bones[3]*(suit.p[4]-suit.p[3]))
	var blink := 1.0-0.956*maxf(0,1-absf(fmod(_clock,3.946)-3.757)*13.0)
	bones[5] = bones[4]*Transform3D(Basis.from_scale(Vector3(1,blink,1)),suit.p[5]-suit.p[4])
	bones[6] = bones[4]*Transform3D(Basis(Vector3.RIGHT,_wiggle*1.76+beat*0.092),suit.p[6]-suit.p[4])
	bones[20] = bones[4]*Transform3D(Basis.IDENTITY,suit.p[20]-suit.p[4])
	var chew := 0.772+0.275*sin(gesture*2.992) if sit else 1.0
	if _id == 1 and speed > 3.2: chew = 1.265+0.651*sin(_clock*9.137)
	bones[22] = bones[4]*Transform3D(Basis.from_scale(Vector3(1,chew,1)),suit.p[22]-suit.p[4])
	var expression := 0.012*sin(_clock*2.712)+0.025*_jump
	bones[23] = bones[4]*Transform3D(Basis.IDENTITY,suit.p[23]-suit.p[4]+Vector3.UP*expression)
	for side in 2:
		var s := side*2-1
		var b := 7+side*3
		var at:Vector3 = bones[0]*(suit.p[b]-suit.p[0])
		var step_z := s*beat*suit.leg*(0.596+run*0.256)
		var up := maxf(0.0,cos(_step)*s)*_pace
		var ankle := Vector3(s*suit.spread,0.092+_feet[side],step_z)
		_positions[side] = Vector3(ankle.x,0,ankle.z)
		ankle.y += up*(0.1+run*0.099)+_jump*(0.137+0.056*s)+maxf(0,s*flourish)*0.236
		ankle.z += _jump*0.211+_crouch*0.122
		ankle = ankle.lerp(Vector3(s*suit.spread,0.143+up*0.085,0.206+suit.leg-s*beat*0.097),_crawl)
		if sit:
			ankle = Vector3(s*suit.spread*1.091,maxf(0.091,0.572-suit.leg),-suit.leg-0.029)
			if _id == 2: ankle.z += s*gesture*0.041
		var boot := Basis.from_euler(Vector3(-0.219*up-0.197*_jump-1.11*_crawl,-0.137*s,0))
		if not sit and _jump < 0.1 and _slope[side].y > 0.68:
			boot = Basis(Quaternion(Vector3.UP,_slope[side]))*boot
		_ik(b,at,ankle,Vector3(s*0.125,0,-1),suit.leg,boot)
		b += 6
		var shoulder:Vector3 = bones[1]*(suit.p[b]-suit.p[1])
		var gesture_z := -s*beat*suit.arm*0.893
		var wrist := shoulder+Vector3(s*0.151,-suit.arm*1.832,-0.068+gesture_z)
		wrist.y += run*_pace*0.114+0.079*absf(beat)
		wrist.z -= run*_pace*0.121
		wrist += _jump*Vector3(s*0.212,0.394,-0.181)
		wrist = wrist.lerp(Vector3(shoulder.x+s*0.062,0.099+0.077*maxf(0,-s*cos(_step)),shoulder.z-0.226+s*beat*0.164),_crawl)
		if action == "despair":
			wrist = bones[4].origin+Vector3(s*0.28,0.065+0.026*gesture,-0.05)
		if dance: wrist = shoulder+Vector3(0.243*s,flourish*s*0.494,-0.302)
		if action == "special":
			wrist = shoulder+Vector3(0.128*s,-0.114,0.453 if _id == 0 else -0.72)
		if sit:
			wrist = _sitting_hand(s,munch,gesture)
		var handle := left if side == 0 else right
		_hold[side] = move_toward(_hold[side],float(handle.is_finite()),dt*10.0)
		if handle.is_finite(): _targets[side] = to_local(handle)
		wrist = wrist.lerp(_targets[side],_hold[side])
		var pole := Vector3(s*0.647,-0.553,0.467)
		if _id == 1 and sit and side == 1: pole = Vector3(0.539,-1,0.052)
		_ik(b,shoulder,wrist,pole,suit.arm,Basis(Vector3.RIGHT,0.717*_hold[side]))
	bones[21] = bones[9]*Transform3D(Basis(Vector3.RIGHT,0.16*maxf(0.0,-beat)),suit.p[21]-suit.p[9])
	if _recovery > 0.0:
		_recovery = move_toward(_recovery,0.0,dt*2.548)
		for j in bones.size():
			bones[j] = bones[j].interpolate_with(previous[j],smoothstep(0.0,1.0,_recovery))
	_apply_pose()

func _sitting_hand(s:int, munch:float, gesture:float) -> Vector3:
	var h := bones[4].origin
	match _id:
		0:
			if s == -1: return Vector3(-0.32,0.814,-0.531).lerp(h+Vector3(-0.131,-0.222,-0.389),munch)
			return Vector3(0.414,0.759,-0.342)
		1:
			if s == 1: return h+Vector3(0.393,-0.082,-0.016)
			return Vector3(-0.48-0.102*gesture,1.004+gesture*0.137,-0.481)
		2:
			return Vector3(0.237*s,0.716+maxf(0.0,s*gesture)*0.082,-0.662)
	return Vector3(s*0.115,0.913+gesture*0.009,-0.436)

func _apply_pose():
	for i in bones.size():
		var parent:int = Pattern.PARENTS[i]
		var tf := bones[i]
		if parent >= 0:
			tf = bones[parent].affine_inverse()*tf
		rig.set_bone_pose(i,tf)
