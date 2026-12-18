extends CharacterBody3D
const Rules = preload("res://core/catalog.gd")

var hero:int
var outfit:int
var side:float
var held := false
var raise_by := 0.0
var grip_z := 0.0
var skill := 0.0
var cooldown := 0.0
var stamina := 100.0
var down := 0.0
var stumble := 0.0
var step := 0.0
var helping:=0.0
var hanging := 0.0
var actor
var hull:CollisionShape3D
var motion := "idle"
var stats = {"metres":0.0,"drops":0,"falls":0,"blame":0,"throws":0,"hits":0,"skills":0,"seconds":0.0}
var reach:float:
	get: return 2.5 if hero == 2 and skill > 0 else 0.97

func setup(id:int, clothes:int, sign_x:float, visuals:bool):
	hero = id
	outfit = clothes
	side = sign_x
	collision_layer = 2
	collision_mask = 1 | 2 | 8
	floor_snap_length = 0.36
	floor_max_angle = deg_to_rad(48)
	floor_constant_speed = true
	add_to_group("movers")
	hull = CollisionShape3D.new()
	hull.shape = CapsuleShape3D.new()
	add_child(hull)
	_resize(false)
	if visuals:
		create_actor()

func create_actor():
	if actor:
		actor.free()
	actor = load("res://art/actors/actor.gd").new()
	add_child(actor)
	actor.setup(hero,outfit)

func _resize(low:bool):
	var r:float = [0.42,0.41,0.30,0.28][hero]
	if hero == 3 and skill > 0:
		r = 0.19
	var h:float = [1.57,1.91,2.01,1.54][hero]
	if low:
		h = maxf(r*2.0+0.02,h * (0.37 if skill > 0 and hero == 3 else 0.58))
	if not is_equal_approx(h,hull.shape.height) or not is_equal_approx(r,hull.shape.radius):
		hull.shape.radius = r
		hull.shape.height = h
		hull.position.y = h*0.5

func move_tick(dt:float, input:Dictionary, world):
	var old_pos := position
	set_collision_mask_value(3,not held and world.grips==0 and world.item!=16)
	skill = maxf(0,skill-dt)
	cooldown = maxf(0,cooldown-dt)
	down = maxf(0,down-dt)
	stumble = maxf(0,stumble-dt)
	var low:bool = input.crouch or (hero == 3 and skill > 0)
	var dir := Vector3(input.move.x,0,input.move.y).rotated(Vector3.UP,input.yaw)
	if world.chaos == 1: dir *= -1
	var terrain:String = world.route.surface(position.x,position.z)
	var flow:Vector3 = world.route.current(position.x,position.z,world.time)
	if world.chaos == 7: flow.x += 2.25
	if world.chaos == 6: flow.x += 2.8*sin(30.0*world.time)
	var run:bool = input.run and stamina > 1 and not low and dir.length() > 0.1
	stamina = clampf(stamina + dt * (-(21.0-Rules.STATS[hero][2]) if run else 9.0),0,100)
	var pace:float = (2.12 + Rules.STATS[hero][1]*0.095) * (1.66 if run else 1.0)
	if terrain == "mud" or low: pace *= 0.54
	if held:
		pace *= world.carry_speed()
		stats.seconds += dt
		raise_by = clampf(raise_by+input.lift*dt,-0.48,0.68)
	if world.chaos == 4: pace *= 1.9
	var target := dir.limit_length()*pace + flow
	if held:
		var error:Vector3 = world.station(self)-position
		error.y = 0
		# Compression and traction are transmitted back into the mover.
		target += error.limit_length(1.5) * (4.6 if world.grips == 2 else 2.5)
		if error.length() > reach+0.65:
			world.release(self,true)
		elif absf(input.turn) > 0.01:
			target += world.axis().cross(Vector3.UP)*(input.turn*side)*world.span()*1.45
	if input.special and cooldown <= 0 and down <= 0:
		skill = [0.44,0.51,6.0,3.8][hero]
		cooldown = [7.0,8.0,11.0,7.5][hero]
		stats.skills += 1
		world.event("special",self)
		if hero < 2:
			world.smash(self,3.15,3)
	if hero < 2 and skill > 0:
		target += (dir.normalized() if dir.length() > 0.1 else -basis.z)*5.5
	if down > 0:
		target = Vector3.ZERO
		low = true
	if not low and motion == "crouch":
		var head := PhysicsRayQueryParameters3D.create(position+Vector3.UP*0.6,position+Vector3.UP*1.9,9)
		low = not get_world_3d().direct_space_state.intersect_ray(head).is_empty()
	_resize(low)
	var accel:float = (3.2 if terrain == "ice" or world.chaos == 5 else 16.0+Rules.STATS[hero][4])
	if stumble > 0 or down > 0: accel *= 0.21
	velocity.x = move_toward(velocity.x,target.x,accel*dt)
	velocity.z = move_toward(velocity.z,target.z,accel*dt)
	velocity.y -= world.gravity*dt
	if is_on_floor() and input.jump and down <= 0:
		velocity.y = (7.5 if terrain=="jelly" else 4.65) * (1.25 if world.thin else 1.0)
		world.event("jump",self)
	if helping>0:
		helping-=dt
		var partner=world.movers[1-world.movers.find(self)]
		var separation:Vector3=position-partner.position
		if held or separation.length()>2.7: helping=0.0
		elif separation.length()>0.86:
			partner.velocity+=separation.normalized()*dt*28
			partner.velocity.y=clampf(partner.velocity.y+0.22,-1.2,3.8)
	if input.interact and not is_on_floor() and is_on_wall() and not held:
		hanging = 1.1
	if hanging > 0:
		hanging -= dt
		velocity.y = 0.0
		if input.jump:
			velocity.y = 5.0
			hanging = 0.0
	var impact := -velocity.y
	move_and_slide()
	if impact > 8.6 and is_on_floor():
		world.fall(self,-basis.z*impact*0.35)
	for idx in get_slide_collision_count():
		var other = get_slide_collision(idx).get_collider()
		if other==world.cargo and not held and target.length()>0.2:
			var normal=get_slide_collision(idx).get_normal()
			var push=maxf(0.0,-target.dot(normal))
			world.cargo.apply_central_impulse(-normal*push*Rules.WEIGHT[hero]*dt*1.7)
		if other is CharacterBody3D and target.length() > 4.6 and down <= 0 and other.down <= 0:
			world.fall(other,target*0.65)
		elif other and other.has_meta("prop") and (skill>0 and hero<2 or run):
			world.smash(self,1.38,2 if skill>0 else 1)
	var travel := position.distance_to(old_pos)
	stats.metres += travel
	step += travel
	if step > (1.15 if run else 0.94) and is_on_floor():
		step = 0
		world.event("run" if run else "step",self)
	var facing := dir
	if held:
		facing = world.cargo.position-position
	facing.y = 0
	if facing.length() > 0.01:
		rotation.y = lerp_angle(rotation.y,atan2(-facing.x,-facing.z),minf(1,dt*12.0))
	motion = "walk" if travel>0.004 else "idle"
	if low: motion="crouch"
	if not is_on_floor(): motion="jump"
	if skill > 0 and hero != 3: motion="special"
	if down > 0: motion="fall"

func animate(dt:float,world):
	if not actor: return
	var aim := Vector3.INF
	var other := Vector3.INF
	if held:
		var hand:Vector3 = world.handle(self)
		aim = hand - basis.x*0.18
		other = hand + basis.x*0.18
	elif helping>0:
		var mate=world.movers[1-world.movers.find(self)]
		aim=mate.position+Vector3.UP*0.97
		other=aim+basis.x*0.2
	actor.scale = Vector3.ONE*(1.38 if world.chaos==10 else (0.68 if world.chaos==11 else 1.0))
	actor.big_head(1.65 if world.chaos==2 else 1.0)
	actor.pose(dt,Vector2(velocity.x,velocity.z).length(),aim,other,motion)

func pack() -> Array:
	return [position,rotation.y,velocity,motion,held,raise_by,cooldown,stamina,grip_z,hero,skill,helping]

func unpack(a:Array,alpha:float):
	position = position.lerp(a[0],alpha)
	rotation.y = lerp_angle(rotation.y,a[1],alpha)
	velocity = a[2]
	motion = a[3]
	held = a[4]
	raise_by = a[5]
	cooldown = a[6]
	stamina = a[7]
	grip_z = a[8]
	if hero != a[9]:
		hero = a[9]
		if actor: create_actor()
	skill = a[10]
	helping=a[11]
