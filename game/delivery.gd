extends Node3D
## Only the authority calls advance(). Clients display interpolated snapshots.
const Rules = preload("res://core/catalog.gd")
const Cargo = preload("res://art/cargo/cargo.gd")
const Mover = preload("res://game/mover.gd")
const Props = preload("res://game/breakables.gd")
signal cue(kind:String,hero:int,force:float)
signal ended(report:Dictionary)

var route
var cargo
var movers = []
var props
var config:Dictionary
var visual:bool
var replica:bool
var level:int
var mode:int
var item:int
var time := 0.0
var limit:float
var world:int
var chaos := -1
var next_chaos := 15.0
var gravity := 9.81
var checkpoint := 0
var hint := ""
var hint_end := 0.0
var result := {}
var invoice := {}
var reason := ""
var robot := 1
var order := 0
var order_end := 0.0
var throw_at = [-1.0,-1.0]
var cargo_mass:float
var gravity_override := false
var cargo_angle := 0.0
var extra := []
var serial := 0
var cues := []
var last_event := 0
var danger := 0.0
var hold_time := 0.0
var last_slam := -1.0
var next_drop := 0.0
var stuck := 0.0
var extra_spawn_time := 0.0
var grips:int:
	get: return int(movers[0].held)+int(movers[1].held)
var thick:bool:
	get: return movers[0].hero<2 and movers[1].hero<2
var thin:bool:
	get: return movers[0].hero>=2 and movers[1].hero>=2
var waypoint:Vector3:
	get: return route.waypoints[mini(checkpoint,route.waypoints.size()-1)]

func setup(settings:Dictionary, show_art:bool=true, as_replica:bool=false):
	config=settings.duplicate(true)
	level=config.level
	mode=config.mode
	world=level/15
	visual=show_art
	replica=as_replica
	route=load("res://art/world/route.gd").new()
	add_child(route)
	route.run_seed=config.get("seed",0)
	route.setup(level,visual)
	limit=45.0+absf(route.goal.z)*1.6
	props=Props.new()
	add_child(props)
	props.visual=visual
	for spec in route.props:
		props.put(spec[0],spec[1],spec[2])
	spawn(config.get("item",Rules.cargo(level)),Vector3.ZERO)
	for i in 2:
		var actor=Mover.new()
		# Place before entering the physics space. Starting a kinematic body at
		# the origin and moving it out of the load can register a spurious hit.
		actor.position=Vector3((i*2-1)*span(),0.05,0)
		actor.rotation.y=(i*2-1)*PI/2.0
		movers.append(actor)
		add_child(actor)
		actor.setup(config.players[i].hero,config.players[i].outfit,i*2-1,visual)
	announce("Хвани своя край на товара",6.0)

func spawn(id:int,at:Vector3):
	if cargo: cargo.free()
	item=id
	cargo=Cargo.new()
	cargo.position=at+Vector3.UP*(Cargo.Catalog.ITEMS[item][1].y+0.045)
	add_child(cargo)
	cargo.setup(item,visual,replica)
	cargo_mass=cargo.mass
	cargo.event.connect(_bump)
	cargo.body_entered.connect(_contact)
	if replica: cargo.collision_layer=0

func event(kind:String,actor,force:=1.0):
	var hero:int=actor.hero if actor else movers[0].hero
	serial+=1
	cues.append([serial,kind,hero,force])
	if cues.size()>6: cues.pop_front()
	cue.emit(kind,hero,force)

func announce(text:String,seconds:=2.5):
	hint=text
	hint_end=time+seconds

func _bump(kind:String,force:float):
	if movers.size()<2: return
	var culprit=movers[0] if movers[0].velocity.length()>=movers[1].velocity.length() else movers[1]
	if kind=="hit":
		danger=maxf(danger,force)
		culprit.stats.blame+=ceili(force)
		reason=Rules.HEROES[culprit.hero]+" удари товара."
		if force>(7.8 if thick else 6.5) and culprit.held:
			fall(culprit,-culprit.velocity)
	if kind=="grandpa": announce("Дядото се събуди!")
	if kind=="open" and item==1: announce("Диванът се разтегна!")
	event(kind,culprit,force)

func _contact(body):
	if body.has_meta("prop") and cargo.linear_velocity.length()>2.2:
		var i=0 if body.position.distance_to(movers[0].position)<body.position.distance_to(movers[1].position) else 1
		break_one.call_deferred(body.get_meta("id"),movers[i])

func span() -> float:
	return cargo.half.x+0.59

func axis() -> Vector3:
	return Vector3.RIGHT.rotated(Vector3.UP,cargo_angle)

func station(person) -> Vector3:
	return cargo.position + axis()*person.side*span()

func handle(person) -> Vector3:
	return cargo.to_global(Vector3(person.side*cargo.half.x,clampf(0.52-cargo.half.y,-0.65,0.12),person.grip_z))

func carry_speed() -> float:
	var power:float=(Rules.STATS[movers[0].hero][0]+Rules.STATS[movers[1].hero][0])*(1.3 if thick else 1.0)
	var ratio:float=clampf(1.0-cargo.mass/(power*26.0),0.52,0.96)
	return 0.76*ratio*(0.78 if thick else (1.25 if thin else 1.0))*(0.6 if grips==1 else 1.0)

func grab(person):
	if person.down>0: return
	if person.held:
		release(person,true)
		return
	var diff:Vector3=handle(person)-person.position
	var ray:=PhysicsRayQueryParameters3D.create(person.position+Vector3.UP*0.8,handle(person),9)
	if Vector2(diff.x,diff.z).length()<=person.reach and absf(diff.y-0.8)<1.36 and get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
		person.held=true
		person.raise_by=0
		cargo.sleeping=false
		event("grab",person)
		if grips==2:
			announce("Дръж оттам!   •   Към буса")
			hold_time=time
	else:
		announce("Приближи се до своя край")

func release(person,penalty:bool):
	if not person.held: return
	person.held=false
	person.raise_by=0
	if penalty:
		person.stats.drops+=1
		person.stats.blame+=3
		reason=Rules.HEROES[person.hero]+" пусна товара."
		event("drop",person)
		var other=movers[1-movers.find(person)]
		if other.held and cargo.mass>82 and time-hold_time>0.4:
			other.stumble=0.46
			other.velocity+=(cargo.position-other.position).normalized()*3.2

func fall(person,impulse:Vector3):
	if person.down>0: return
	release(person,true)
	person.down=0.86 if thin else 1.36
	person.velocity=impulse.limit_length(5)
	person.velocity.y=2.0 if person.hero==0 else 0.7
	person.stats.falls+=1
	person.stats.blame+=4
	reason=Rules.HEROES[person.hero]+" се спъна."
	event("fall",person)
	danger=5.0

func break_one(idx:int,person):
	if idx in props.destroyed: return
	var kind=props.bodies[idx].get_meta("prop")
	var row=Props.DATA[kind]
	props.smash(idx)
	invoice[row[0]]=invoice.get(row[0],0)+row[1]
	person.stats.hits+=1
	person.stats.blame+=int(row[1]/20.0)
	reason=Rules.HEROES[person.hero]+" счупи "+row[0].to_lower()+"."
	event(row[4],person)
	announce("%s    −%d €" % [row[0],row[1]])
	if time-last_slam<0.7: danger=4.5
	last_slam=time

func smash(person,radius:float,count:int,culprit=null) -> bool:
	var found=false
	for body in props.bodies:
		if body.collision_layer==0: continue
		var point:Vector3=body.to_local(person.position+Vector3.UP*0.83)
		var half:Vector3=Props.DATA[body.get_meta("prop")][2]*0.5
		if point.distance_to(point.clamp(-half,half))<radius:
			found=true
			break_one(body.get_meta("id"),culprit if culprit else person)
			count-=1
			if count<=0: break
	return found

func _throw(i:int):
	var synced:bool=throw_at[1-i]>=0 and absf(throw_at[i]-throw_at[1-i])<0.32 and grips==2
	if not synced and time-throw_at[i]<0.32: return
	var person=movers[i]
	throw_at[i]=-1.0
	if not person.held: return
	var dir:Vector3=person.velocity
	dir.y=0
	if dir.length()<0.45: dir=Vector3.FORWARD.rotated(Vector3.UP,cargo_angle)
	release(person,false)
	person.stats.throws+=1
	if synced:
		release(movers[1-i],false)
		throw_at[1-i]=-1.0
		movers[1-i].stats.throws+=1
		announce("Двойно хвърляне!")
	var speed:float=clampf(82.0/cargo.mass,0.58,1.35)
	cargo.apply_central_impulse((dir.normalized()*1.25+Vector3.UP)*cargo.mass*speed*(5.2 if synced else 2.45))
	event("throw",person)
	next_drop=time+1.5

func _constraints(dt:float):
	# A damped 3D spring at each grip. Equal forces translate the load,
	# unequal forces rotate it around its actual centre of mass.
	var n:=grips
	if n==0:
		cargo_angle=cargo.rotation.y
		cargo.angular_damp=0.45
		return
	var damping:=13.0 if thin or thick else 16.0
	var force_sum:=Vector3.ZERO
	var torque:=Vector3.ZERO
	for p in movers:
		if not p.held: continue
		var arm:Vector3=handle(p)-cargo.position
		var target:Vector3=p.position-axis()*p.side*0.59+Vector3.UP*(1.0+p.raise_by)+Vector3.BACK.rotated(Vector3.UP,cargo_angle)*p.grip_z
		var v:Vector3=p.velocity-cargo.linear_velocity-cargo.angular_velocity.cross(arm)
		var accel:Vector3=(target-handle(p))*116.0+v*damping+Vector3.UP*gravity
		var force:Vector3=accel.limit_length(38.0)*cargo.mass/n
		force_sum+=force
		torque+=arm.cross(force)
	var response:=minf(1.0,86.0/cargo.mass+0.25)
	cargo.apply_central_force(force_sum*response)
	cargo.angular_damp=5.0
	var correction:Vector3=cargo.basis.y.cross(Vector3.UP)
	# Scale torque by body inertia to avoid overshoot with long, narrow furniture.
	var h:Vector3=cargo.half
	var inertia:Vector3=Vector3(h.y*h.y+h.z*h.z,h.x*h.x+h.z*h.z,h.x*h.x+h.y*h.y)*cargo.mass/3.0
	var local:Vector3=cargo.basis.inverse()*torque
	var angular:Vector3=local/inertia
	angular.x=0.0
	var upright:Vector3=cargo.basis.inverse()*correction
	angular.x=upright.x*70.0
	angular.z=angular.z*0.29+upright.z*(12.0 if n==2 else 1.0)
	var yaw_diff:=angle_difference(cargo.rotation.y,cargo_angle)
	angular.y=angular.y*0.31+yaw_diff*24.0
	cargo.apply_torque(cargo.basis*(angular.limit_length(100.0)*inertia))
	if cargo.angular_velocity.length()>5.5: cargo.angular_velocity=cargo.angular_velocity.limit_length(5.5)
	if n==2 and cargo.linear_velocity.length()<0.12 and (movers[0].velocity.length()+movers[1].velocity.length())>1.3:
		stuck+=dt
	else: stuck=0
	if stuck>1.3:
		announce("Завърти или разбий преградата")
		stuck=0
		event("stuck",movers[0])


func _assistant(slot:int,leader:Dictionary) -> Dictionary:
	var a=movers[slot]
	var b=movers[1-slot]
	var packet=Rules.empty()
	if time>order_end and order!=2: order=0
	if order==2: return packet
	if order==4:
		packet.grab=a.held
		return packet
	var dest:Vector3=station(a)
	if a.held:
		var offset:Vector3=axis()*a.side*2.0*span()
		dest=b.position+offset
	elif not b.held and order!=3:
		dest=b.position+axis()*a.side*2.1 if order==1 else station(a)
	var diff:Vector3=dest-a.position
	diff.y=0
	var motion:Vector3=diff*1.85
	if a.held and b.held:
		var ahead=Vector3(leader.move.x,0,leader.move.y).rotated(Vector3.UP,leader.yaw)
		motion+=ahead*(1.0 if order!=6 else -0.5)
		packet.run=leader.run
		packet.jump=leader.jump
		packet.crouch=leader.crouch
		packet.lift=clampf((b.raise_by-a.raise_by)*3.0,-1.0,1.0)
		packet.turn=leader.turn
		packet.throw=leader.throw
		if order==7: motion+=Vector3.FORWARD.rotated(Vector3.UP,cargo_angle)
	if order==5: packet.turn=1.0
	if time>next_drop and not a.held and (b.held or order==3 or leader.grab and not b.held):
		if diff.length()<0.45: packet.grab=true
	if a.held and (leader.grab and b.held or not b.held and order not in [3,6,7] and time-next_drop>0.5):
		packet.grab=true
	if a.is_on_wall() and motion.length()>0.2:
		packet.interact=true
		packet.jump=not a.held and a.is_on_floor()
		motion+=Vector3(a.side*-0.32,0,-0.25)
	if a.held and b.held and (leader.interact or order==7) and absf(a.position.z-b.position.z)<0.6:
		for body in props.bodies:
			if body.collision_layer and body.get_meta("prop") in ["door","glass","fence"] and body.position.distance_to(cargo.position)<2.05:
				packet.interact=true
	packet.move=Vector2(motion.x,motion.z).limit_length()
	return packet

func _command(cmd:int,caller:int=0):
	if cmd<=0: return
	if cmd<=7 and robot>=0:
		order=cmd
		order_end=time+(1.0 if cmd==5 else 3.5)
		announce(["","Ела тук!","Чакай!","Вдигни!","Пусни!","Завърти!","Дръпни!","Бутай!"][cmd])
	if mode!=4: return
	match cmd:
		8: gravity_override=not gravity_override
		9: _add_crate(cargo.position+Vector3.FORWARD*2)
		10:
			var at:Vector3=cargo.position
			at.y=route.floor_height(at.x,at.z)
			for p in movers: release(p,false)
			spawn((item+1)%30,at)
		11:
			var p=movers[caller]
			p.hero=(p.hero+1)%4
			if visual: p.create_actor()

func _add_crate(pos:Vector3,falling:=false):
	if extra.size()>=24: return
	pos.y=route.floor_height(pos.x,pos.z)
	extra.append(pos)
	props.put("crate",pos,0)
	if falling: props.fall_from_sky(props.bodies.size()-1,pos.y)

func _interact(p):
	if props.open_near(cargo.position if p.held else p.position+Vector3.UP):
		event("open",p)
		announce("Вратата е отворена")
		return
	if smash(p,1.6,2 if thick else 1): return
	if p.held:
		if smash(cargo,1.6,1,p): return
		p.grip_z=0.0 if p.grip_z>0.1 else 0.26
		announce("Хватът е сменен")
	else:
		var other=movers[1-movers.find(p)]
		if p.position.distance_to(other.position)<2.2:
			p.helping=1.2
			other.velocity+=(p.position-other.position).normalized()*4.0
			other.down=0
			announce("Подадена ръка")
		elif p.position.distance_to(cargo.position)<span()+0.6:
			cargo.apply_central_impulse(-p.basis.z*cargo.mass*2.1)

func _effects(dt:float):
	if mode==3 and time>=next_chaos:
		chaos=randi_range(0,Rules.CHAOS.size()-1)
		next_chaos+=15
		event("special",movers[0])
	if chaos>=0 and time>=next_chaos-6.0:
		chaos=-1
	gravity=3.65 if world==6 or chaos==0 or gravity_override else 9.81
	cargo.gravity_scale=gravity/9.81
	if not is_equal_approx(cargo.mass,cargo_mass*(2.0 if chaos==3 else 1.0)):
		cargo.mass=cargo_mass*(2.0 if chaos==3 else 1.0)
	if chaos==9 and fmod(time,1.6)<dt:
		cargo.apply_central_impulse(Vector3.UP*cargo.mass*4.6)
	if chaos==12 and time>extra_spawn_time:
		extra_spawn_time=time+1.4
		var point:Vector3=cargo.position+Vector3(randf_range(-2,2),0,-2.0)
		_add_crate(point,true)
		event("hit",movers[0],0.4)

func advance(dt:float,commands:Array,ai:int):
	if not result.is_empty() or replica: return
	time+=dt
	robot=ai
	danger=maxf(0,danger-dt*3)
	route.advance(time)
	props.doors(dt)
	props.advance_drops(dt)
	_effects(dt)
	if chaos==8:
		if ai>=0: ai=1-ai
		commands.reverse()
	for slot in 2:
		_command(commands[slot].command,slot)
	if ai>=0: commands[ai]=_assistant(ai,commands[1-ai])
	var turn:=0.0
	for i in 2:
		var p=movers[i]
		var cmd=commands[i]
		if cmd.grab: grab(p)
		if cmd.interact: _interact(p)
		if p.held:
			turn+=cmd.turn
			if cmd.throw: throw_at[i]=time
		if throw_at[i]>=0: _throw(i)
	cargo_angle=wrapf(cargo_angle-clampf(turn,-1.0,1.0)*dt*1.4,-PI,PI)
	for i in 2: movers[i].move_tick(dt,commands[i],self)
	_constraints(dt)
	cargo.advance(dt,time,grips)
	if time>hint_end: hint=""
	if checkpoint<route.waypoints.size()-1 and cargo.position.z<waypoint.z-0.8:
		checkpoint+=1
	for body in [movers[0],movers[1],cargo]:
		if body.position.y<route.floor_height(body.position.x,body.position.z)-3:
			rescue()
			break
	if mode==4:
		if cargo.health<=0: _command(10)
		return
	if cargo.health<=0: finish(false)
	elif cargo.position.distance_to(route.goal)<2.85: finish(true)

func rescue():
	var at:=Vector3.ZERO
	if checkpoint>0:
		at=route.waypoints[checkpoint-1]+Vector3.BACK*3.6
		at.y=route.floor_height(at.x,at.z)
	for p in movers:
		release(p,false)
		p.position=at+Vector3(p.side*span(),0.15,0)
		p.velocity=Vector3.ZERO
		p.down=0
	cargo.transform=Transform3D(Basis.IDENTITY,at+Vector3.UP*(cargo.half.y+0.12))
	cargo.linear_velocity=Vector3.ZERO
	cargo.angular_velocity=Vector3.ZERO
	cargo_angle=0
	order=0
	throw_at=[-1.0,-1.0]
	announce("Върнаха ни до последния завой!")

func finish(success:bool):
	if not result.is_empty(): return
	var damage:=roundi(100.0-cargo.health)
	if damage>0: invoice["Повреден товар"]=damage*4
	var stars:=1+int(time<=limit)+int(damage<=10 and props.destroyed.size()<=1) if success else 0
	var bill:=0
	for amount in invoice.values(): bill+=amount
	var a:Dictionary=movers[0].stats
	var b:Dictionary=movers[1].stats
	var blame:=roundi(100.0*a.blame/(a.blame+b.blame)) if a.blame+b.blame>0 else 50
	var award:=0
	if a.hits+b.hits>1: award=1
	if a.drops+b.drops>1: award=3
	if a.falls+b.falls>0: award=2
	if damage>=20: award=6
	if bill>400: award=7
	if a.throws+b.throws>=2: award=8
	if absf(a.seconds-b.seconds)>time*0.4: award=4
	if maxf(a.metres,b.metres)>minf(a.metres,b.metres)*3: award=9
	if stars==3 and a.drops+b.drops>0: award=5
	result={"success":success,"stars":stars,"level":level,"mode":mode,"time":time,"limit":limit,
		"health":cargo.health,"invoice":invoice.duplicate(),"bill":bill,"blame":blame,"reason":reason,
		"people":[a.duplicate(),b.duplicate()],"broken":props.destroyed.size(),"award":Rules.AWARDS[award],
		"coins":stars*36+int(success)*42,"item":item,"world":world}
	cargo.freeze=true
	ended.emit(result)

func _rain()->Array:
	var heights=[]
	for i in extra.size():
		var idx=props.bodies.size()-extra.size()+i
		heights.append([idx,props.bodies[idx].position.y])
	return heights

func snapshot() -> Dictionary:
	return {"t":time,"p":[movers[0].pack(),movers[1].pack()],"ct":cargo.transform,"cc":cargo.snapshot(),
		"item":item,"rain":_rain(),"d":props.destroyed.duplicate(),"o":props.opened.duplicate(),"x":extra.duplicate(),"m":hint,"ch":chaos,
		"cp":checkpoint,"events":cues.duplicate(),"r":result}

func show_state(state:Dictionary,weight:float,play_sound:=true):
	time=state.t
	checkpoint=state.cp
	chaos=state.ch
	hint=state.m
	route.advance(time)
	if state.item!=item: spawn(state.item,state.ct.origin)
	for idx in 2: movers[idx].unpack(state.p[idx],weight)
	cargo.transform=cargo.transform.interpolate_with(state.ct,weight)
	cargo.apply_snapshot(state.cc)
	while extra.size()<state.x.size(): _add_crate(state.x[extra.size()])
	for pair in state.get("rain",[]):
		if pair[0]<props.bodies.size(): props.bodies[pair[0]].position.y=pair[1]
	if props.destroyed!=state.d: props.restore(state.d)
	if props.opened!=state.o: props.set_doors(state.o)
	props.doors(1.0/60.0)
	if play_sound:
		for entry in state.events:
			if entry[0]>last_event:
				cue.emit(entry[1],entry[2],entry[3])
				last_event=entry[0]
	if not state.r.is_empty() and result.is_empty():
		result=state.r
		ended.emit(result)

