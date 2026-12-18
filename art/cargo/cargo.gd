extends RigidBody3D
## The server owns the hull, contact damage and moving parts. Each client
## receives just the additional state needed to reconstruct the selected load.

signal event(kind:String,intensity:float)

const Catalog = preload("res://art/cargo/catalog.gd")
const Models = preload("res://art/cargo/models.gd")
const MELT_SECONDS = 240.0
const GLASS_ITEMS = [5,7,10,13,17,29]

var title:String
var health := 100.0
var half:Vector3
var item:int
var parts:Dictionary
var replica:bool
var water := 1.0
var ice := 1.0
var opened := false
var awake := false
var spinning := false

var _hull:CollisionShape3D
var _extra:CollisionShape3D
var _slide := 0.0
var _food:Array[RigidBody3D] = []
var _phase := 0.0
var _previous_velocity := Vector3.ZERO
var _cooldown := 0.0
var _splash_wait := 0.0
var _wave := Vector2.ZERO
var _wave_velocity := Vector2.ZERO
var _broken := false

static func item_name(id:int) -> String:
	return Catalog.ITEMS[id][0]

func setup(id:int, visual:bool=true, is_replica:bool=false) -> void:
	item = id
	replica = is_replica
	var data:Array = Catalog.ITEMS[id]
	title = data[0]
	half = data[1]
	mass = data[2]
	freeze = replica
	collision_layer = 4
	collision_mask = 1 | 8
	continuous_cd = not replica
	_hull = _make_hull(half * 2.0)
	# Expanding a mechanical part must not teleport the grip frame.
	center_of_mass_mode = CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3.ZERO
	if id == 1:
		_extra = _make_hull(Vector3(2.04,0.24,0.78))
		_extra.disabled = true
		_extra.position.y = -0.26
	elif id == 3:
		_extra = _make_hull(Vector3(1.19,1.12,0.15))
		_extra.disabled = true
	physics_material_override = PhysicsMaterial.new()
	physics_material_override.friction = 0.12 if id == 29 else 0.65
	physics_material_override.bounce = 0.34 if id == 16 else 0.07
	if not replica:
		contact_monitor = true
		max_contacts_reported = 6
	if visual:
		parts = Models.new().build(self,id)

func _make_hull(size:Vector3) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	add_child(cs)
	return cs

func _integrate_forces(state:PhysicsDirectBodyState3D) -> void:
	if _cooldown > 0.0 or health <= 0.0 or replica:
		return
	# Tangential speed is harmless. Sliding a piano across a floor must not
	# keep dealing damage. Estimate the incoming normal speed at each contact.
	var impact := 0.0
	for i in state.get_contact_count():
		var arm := state.get_contact_local_position(i) - state.transform.origin
		var incoming := _previous_velocity + state.angular_velocity.cross(arm)
		incoming -= state.get_contact_collider_velocity_at_position(i)
		impact = maxf(impact, -incoming.dot(state.get_contact_local_normal(i)))
	if impact > 2.25:
		_collide(impact)

func _collide(speed:float) -> void:
	_cooldown = 0.42
	var force := speed - 2.1
	health = maxf(0,health - force * Catalog.ITEMS[item][3])
	event.emit("hit",force)
	if item in [1,3] and speed > 3.75 and not opened:
		opened = true
		event.emit("open",force)
	elif item == 6:
		event.emit("piano",speed)
	elif item == 23 and speed > 3.4 and not awake:
		awake = true
		event.emit("grandpa",force)

func advance(delta:float, time:float, held:int) -> void:
	if replica:
		return
	var acceleration := (linear_velocity - _previous_velocity) / maxf(delta,0.001)
	_previous_velocity = linear_velocity
	_cooldown -= delta
	if health > 0:
		match item:
			1,3:
				if opened and _slide < 1:
					_slide = move_toward(_slide,1.0,delta * 2.75)
					if item == 3 and _slide > 0.55 and _food.is_empty():
						_spill_food()
			4:
				var active := fmod(time+6.0,13.0) < 3.2
				if active and not spinning:
					event.emit("spin",1.0)
				spinning = active
				if spinning:
					_phase = fmod(_phase+delta*23.0,TAU)
					apply_central_force(basis*Vector3(10*sin(_phase),6*cos(_phase),2.3*sin(2*_phase))*mass)
					apply_torque(basis.z * (mass * cos(_phase) * 2.5))
			7,29:
				_liquid(delta,acceleration)
			16:
				_trampoline()
			23:
				_phase = fmod(_phase + delta * (6.0 if awake else 1.9),TAU)
				if awake and held > 0:
					apply_torque(basis.z * (mass * sin(_phase) * 4.1))
					apply_central_force(basis.x * (mass * sin(_phase * 2) * 3.1))
			28:
				ice = maxf(0.0,ice - delta / MELT_SECONDS)
				if ice <= 0:
					health = 0
	if health <= 0 and not _broken:
		_broken = true
		event.emit("glass" if item in GLASS_ITEMS else ("water" if item == 28 else "break"),1.0)
	_update_parts()

func _liquid(dt:float, acceleration:Vector3) -> void:
	# Two damped modes. The free surface responds to apparent gravity, including
	# the linear acceleration imparted by the grip springs and abrupt braking.
	var g := basis.inverse() * (Vector3.DOWN * 9.81 - acceleration.limit_length(19))
	var slope := Vector2(g.z,-g.x) / 9.81
	_wave_velocity += ((slope.limit_length(0.8) - _wave)*49.0 - _wave_velocity*5.0)*dt
	_wave = (_wave + _wave_velocity*dt).limit_length(0.84)
	_phase = fmod(_phase + dt * 2.0, TAU)
	if item == 29:
		var torque := Vector3(-_wave.x,0,-_wave.y) * mass * 3.9
		if torque.length_squared() > 0.01:
			apply_torque(basis * torque)
		return
	_splash_wait -= dt
	var spill := maxf(_wave.length()-0.31,1.0-basis.y.y-0.31)
	if spill > 0:
		water = maxf(0,water-dt*spill*0.49)
		if _splash_wait <= 0:
			_splash_wait = 1.5
			event.emit("water",spill)
	if water < 0.2:
		health = 0

func _trampoline() -> void:
	if basis.y.y < 0.45:
		return
	for p in get_tree().get_nodes_in_group("movers"):
		# A dedicated server may be hosting several rooms in the same tree.
		if p.get_parent() != get_parent() or not p is CharacterBody3D:
			continue
		var foot := to_local(p.global_position)
		var dist := Vector2(foot.x/half.x,foot.z/half.z)
		if dist.length_squared() < 0.91 and absf(foot.y-half.y) < 0.21 and p.velocity.y <= 0.0:
			p.velocity.y = 9.8
			p.velocity += Vector3(basis.y.x,0,basis.y.z) * 3
			apply_central_impulse(Vector3.DOWN * 18.0)
			event.emit("spring",1.0)

func _spill_food() -> void:
	# Three independent tins are spawned once and freed with the load.
	for i in 3:
		var tin := RigidBody3D.new()
		tin.mass = 0.34
		tin.collision_layer = 0
		tin.collision_mask = 1 | 8
		tin.top_level = true
		var cs := CollisionShape3D.new()
		var shape := CylinderShape3D.new()
		shape.height = 0.288
		shape.radius = 0.098
		cs.shape = shape
		tin.add_child(cs)
		add_child(tin)
		_food.append(tin)
		tin.global_transform = global_transform.translated_local(Vector3((i-1)*.31,-.224,.416))
		tin.linear_velocity = linear_velocity + basis*Vector3((i-1)*1.3,1.6+i*.33,2.4+i*.44)
		tin.angular_velocity = Vector3(3.2+i,2,1.11*i)

func _update_parts() -> void:
	match item:
		1:
			if not is_equal_approx(_extra.position.z,_slide * 0.88):
				_extra.position.z = _slide * 0.88
				_extra.disabled = _slide < 0.14
				if not parts.is_empty():
					parts.extension.position.z = _extra.position.z
		3:
			var angle := -1.84 * _slide
			if not is_equal_approx(_extra.rotation.y,angle):
				_extra.disabled = _slide < 0.2
				_extra.rotation.y = angle
				_extra.position = Vector3(-.57,-.276,.311)+_extra.basis*Vector3(.575,0,.049)
				if not parts.is_empty():
					parts.door.rotation.y = angle
			if not parts.is_empty():
				for i in _food.size():
					_set_tin(i,_food[i].global_transform)
		4:
			title = item_name(item) + (" • центрофуга" if spinning else "")
			if not parts.is_empty():
				parts.drum.rotation.z = _phase
		7,29:
			if item == 7:
				title = item_name(item) + " • %d%% вода" % roundi(water * 100)
			if not parts.is_empty():
				var max_angle := 0.125 if item == 7 else 0.065
				var slope := _wave.limit_length(max_angle)
				parts.liquid.rotation = Vector3(-slope.x,0,-slope.y)
				parts.liquid.scale.y = maxf(water,0.01)
				if item == 7:
					parts.fish.position.x = sin(_phase*.5)*.136
					parts.fish.position.y = -.31*(1.0-water)+cos(_phase)*.034
		23:
			if not parts.is_empty():
				parts.grandpa.rotation.z = (-.94 if awake else .0)+sin(_phase)*(.17 if awake else .051)
		28:
			title = item_name(item) + " • %d сек." % ceili(ice*MELT_SECONDS)
			var ratio := .35+.65*ice
			var h:Vector3 = Catalog.ITEMS[item][1]
			var new_size := Vector3(h.x, h.y*ratio, h.z)*2
			if absf(_hull.shape.size.y-new_size.y) > 0.012:
				_hull.shape.size = new_size
				_hull.position.y = (ratio-1.0)*h.y
			if not parts.is_empty():
				parts.main.position.y = (ratio-1.0)*h.y
				parts.main.scale = Vector3(.66+.34*ice,ratio,.66+.34*ice)

func _set_tin(i:int, at:Transform3D) -> void:
	var model = parts["food"+str(i)]
	model.top_level = true
	model.global_transform = at.translated_local(Vector3.DOWN * .143)

func snapshot() -> Array:
	match item:
		1: return [health,_slide]
		3:
			var out := [health,_slide]
			for tin in _food:
				out.append(tin.global_transform)
			return out
		4: return [health,spinning,_phase]
		7,29: return [health,water,_wave,_phase]
		23: return [health,awake,_phase]
		28: return [health,ice]
	return [health]

func apply_snapshot(data:Array) -> void:
	health = data[0]
	match item:
		1,3:
			_slide = data[1]
			opened = _slide > 0
			if item == 3 and not parts.is_empty():
				for i in range(2,data.size()):
					_set_tin(i-2,data[i])
		4:
			spinning = data[1]
			_phase = data[2]
		7,29:
			water = data[1]
			_wave = data[2]
			_phase = data[3]
		23:
			awake = data[1]
			_phase = data[2]
		28:
			ice = data[1]
	_update_parts()
