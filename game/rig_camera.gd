extends Camera3D
## A local orbit rig. Only yaw is an input to the authoritative simulation.
## The damped target and the obstruction-safe boom have independent clocks.
var yaw := 0.0
var shake := 0.0
var _pitch := 0.395
var _focus := Vector3.ZERO
var _length := 0.0
var _phase := 0.0
var _shot := -2
var _sweep := PhysicsShapeQueryParameters3D.new()
var _ray := PhysicsRayQueryParameters3D.new()
var _faded := {}
var _fade_tick := 0.0

func _ready() -> void:
	current = true
	near = 0.065
	far = 185.0
	fov = 52.0
	var sphere := SphereShape3D.new()
	sphere.radius = 0.18
	_sweep.shape = sphere
	_sweep.collision_mask = 1 | 8
	_sweep.margin = 0.025
	_ray.collision_mask = 1 | 8

func drag(delta: Vector2) -> void:
	yaw = wrapf(yaw - delta.x * 0.0048, -PI, PI)
	_pitch = clampf(_pitch + delta.y * 0.0039, 0.085, 1.08)

func follow(delta: float, slot: int, replay: float = -1.0) -> void:
	var game := get_parent()
	if not is_instance_valid(game.cargo) or game.movers.size() != 2:
		return
	var me = game.movers[clampi(slot,0,1)]
	var peer = game.movers[1-clampi(slot,0,1)]
	var a: Vector3 = me.global_position
	var b: Vector3 = peer.global_position
	var load_center: Vector3 = game.cargo.global_position
	var dt := clampf(delta,0.0,0.1)
	var forward := Vector3.FORWARD.rotated(Vector3.UP,yaw)
	var dist := maxf(a.distance_to(b), a.distance_to(load_center)*1.58)
	var both := 1.0 if game.grips == 2 else 1.0 - smoothstep(4.4,6.6,dist)
	var crew := (a+b)*0.5 + Vector3.UP*1.0
	var target := (a + Vector3.UP*1.11).lerp(crew, both)
	target += forward * 0.36
	var azimuth := yaw
	var pitch := _pitch
	var boom := lerpf(3.9, clampf(2.88+dist*0.52,4.35,6.35), both)
	var lens := 52.0
	if game.grips > 0:
		boom += 0.5
		target.y += clampf((load_center.y - target.y)*0.3,0.0,0.48)
	# A replay cuts from a tracking shot to the live head bone, then
	# back to the crash site. The player's input orientation stays intact.
	var shot := -1
	if replay >= 0.0:
		if replay < 0.48:
			shot = 0
			target = crew.lerp(load_center,0.25)
			azimuth += 2.45 + replay*1.72
			pitch = 0.25
			boom = 6.05 - replay*1.2
		elif replay < 0.75:
			shot = 1
			target = a+Vector3.UP*1.48
			if me.actor and me.actor.rig:
				var skeleton: Skeleton3D = me.actor.rig
				var head := skeleton.find_bone("Head")
				if head >= 0:
					target = skeleton.to_global(skeleton.get_bone_global_pose(head).origin)
			azimuth = me.global_rotation.y + PI - me.side*0.65
			pitch = 0.13
			boom = 1.82 - (replay-0.48)*1.4
			lens = 40.0
		else:
			shot = 2
			target = load_center.lerp(crew,0.5)
			azimuth += -1.16 + (replay-0.75)*1.95
			pitch = 0.61
			boom = 5.85
	var cut := shot != _shot or _focus.distance_squared_to(target) > 42.0
	_shot = shot
	_focus = target if cut else _focus.lerp(target,1.0-exp(-dt*12.0))
	var direction := Vector3(0,sin(pitch),cos(pitch)).rotated(Vector3.UP,azimuth)
	if game.world == 0:
		# The hall has one-sided ceiling meshes, lintels and pendant lights.
		var endpoint := _focus + direction*boom
		if endpoint.z > game.route.goal.z + 27:
			var top: float = game.route.floor_height(endpoint.x,endpoint.z)+3.46
			pitch = minf(pitch,asin(clampf((top-_focus.y)/boom,-0.5,1.0)))
			direction = Vector3(0,sin(pitch),cos(pitch)).rotated(Vector3.UP,azimuth)
	var space := get_world_3d().direct_space_state
	_sweep.transform = Transform3D(Basis.IDENTITY,_focus)
	_sweep.motion = direction*boom
	var hit := space.cast_motion(_sweep)
	var clear := maxf(0.14, boom * hit[0]) if not hit.is_empty() else boom
	# Retract immediately. Ease out only after an obstacle is cleared.
	_length = clear if cut else minf(clear,lerpf(_length, clear,1.0-exp(-dt*7.0)))
	var widen := 0.0 if shot == 1 else clampf((boom-_length)*6.8, 0.0, 25.0)
	fov = lens + widen if cut else lerpf(fov,lens+widen,1.0-exp(-dt*12.0))
	global_position = _focus + direction * _length
	_phase = fmod(_phase+dt*47.0, TAU*10)
	var kick := minf(1.0,shake) * 0.068
	var aim := _focus + Vector3(sin(_phase*1.7),cos(_phase),0.0) * kick
	shake = maxf(0,shake-dt*3.6)
	look_at(aim)
	_fade_tick -= dt
	if game.world == 0 and (_fade_tick <= 0.0 or cut):
		_fade_tick = 1.0/15.0
		_update_occluders(game,space,[a+Vector3.UP,b+Vector3.UP,load_center] if both>0.3 else [a+Vector3.UP])

func _update_occluders(game: Node, space: PhysicsDirectSpaceState3D, subjects: Array) -> void:
	var occluded := {}
	_ray.from = global_position
	for point in subjects:
		_ray.to = point
		var hit := space.intersect_ray(_ray)
		if hit.is_empty():
			continue
		if hit.collider.has_meta("prop"):
			for piece in hit.collider.get_children():
				if piece is MeshInstance3D:
					occluded[piece] = true
		elif game.route.has_method("occluder") and hit.collider.name == "Architecture":
			var mesh = game.route.occluder(hit.shape)
			if mesh:
				occluded[mesh] = true
	for mesh in occluded:
		if not _faded.has(mesh):
			var source = mesh.get_active_material(0)
			if not source is StandardMaterial3D:
				continue
			_faded[mesh] = [mesh.material_override,mesh.cast_shadow]
			# GL Compatibility ignores GeometryInstance3D.transparency.
			# Override this instance only, never the shared batched material.
			var faded: StandardMaterial3D = source.duplicate()
			faded.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mesh.material_override = faded
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for mesh in _faded.keys():
		if not is_instance_valid(mesh):
			_faded.erase(mesh)
			continue
		var mat: StandardMaterial3D = mesh.material_override
		mat.albedo_color.a = move_toward(mat.albedo_color.a,0.12 if mesh in occluded else 1.0,0.34)
		if mat.albedo_color.a >= 1.0:
			_restore(mesh)
			_faded.erase(mesh)

func _restore(mesh: MeshInstance3D) -> void:
	mesh.material_override = _faded[mesh][0]
	mesh.cast_shadow = _faded[mesh][1]

func _exit_tree() -> void:
	for mesh in _faded:
		if is_instance_valid(mesh):
			_restore(mesh)
	_faded.clear()
