extends SceneTree
# Automated driver: one real player input stream plus the production AI.
const Rules=preload("res://core/catalog.gd")
const Delivery=preload("res://game/delivery.gd")
var level:=0
var last:=0
var sim
var tick:=0
var bad:=[]
var detail:=false
var pair:=[0,2]

func _initialize():
	var args=OS.get_cmdline_user_args()
	if args.size()>0: level=int(args[0])
	last=int(args[1]) if args.size()>1 else level
	detail=level==last
	if args.size()>3: pair=[int(args[2]),int(args[3])]
	call_deferred("start")

func start():
	tick=0
	sim=Delivery.new()
	root.add_child(sim)
	sim.setup({"players":[Rules.player(pair[0]),Rules.player(pair[1])],"level":level,"mode":0},false)

func _physics_process(dt):
	if not sim: return false
	tick+=1
	var input=Rules.empty()
	var a=sim.movers[0]
	var c=sim.cargo
	var goal=sim.waypoint
	var err=sim.station(a)-a.position
	if tick>5:
		if not a.held:
			input.grab=tick%8==0
			input.move=Vector2(err.x,err.z).limit_length()
		elif sim.grips==2:
			input.move=Vector2(clampf((goal.x-c.position.x)*0.82,-0.75,0),-1.0).normalized()
			if goal.x>c.position.x: input.move=Vector2(minf((goal.x-c.position.x)*0.82,0.75),-1.0).normalized()
			input.interact=tick%30==0
			input.run=true
	sim.advance(dt,[input,Rules.empty()],1)
	if tick%120==0 and detail:
		print("%d h%d pos %s  p0 %s  p1 %s  angle %s life %d"%[tick,sim.grips,c.position,a.position,sim.movers[1].position,c.rotation,c.health])
	if sim.result or tick>=16200:
		var ok=sim.result.get("success",false)
		print("COURSE %03d %s   ticks %d pos %s item %d health %d drops %d"%[level+1,"PASS" if ok else "FAIL",tick,c.position,sim.item,c.health,a.stats.drops])
		if not ok: bad.append(level+1)
		if ok and OS.get_cmdline_user_args().size()==5:
			var file=FileAccess.open(OS.get_cmdline_user_args()[4],FileAccess.WRITE)
			file.store_var(sim.result)
			file.close()
		sim.queue_free()
		sim=null
		level+=1
		if level<=last: call_deferred("start")
		else:
			print("Failures: ",bad)
			quit(int(not bad.is_empty()))
	return false
