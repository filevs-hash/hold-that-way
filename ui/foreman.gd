extends SubViewportContainer
## A small, separately lit portrait for the invoice.
const Actor=preload("res://art/actors/actor.gd")
var boss
var t:=0.0
var loss:=false

func setup(in_debt:bool):
	loss=in_debt
	custom_minimum_size=Vector2(175,162)
	stretch=true
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	var view:=SubViewport.new()
	view.own_world_3d=true
	view.size=Vector2i(175,162)
	view.transparent_bg=true
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	add_child(view)
	boss=Actor.new()
	view.add_child(boss)
	boss.setup(0,1)
	boss.rotation.y=PI
	var camera=Camera3D.new()
	view.add_child(camera)
	camera.position=Vector3(0,1.56,2.1)
	camera.fov=36.0
	camera.look_at(Vector3(0,boss.suit.head.y-0.18,0))
	for side in [-1,1]:
		var light=DirectionalLight3D.new()
		view.add_child(light)
		light.rotation_degrees=Vector3(-29,side*33,0)
		light.light_energy=0.93 if side>0 else 0.55

func _process(dt):
	t+=dt
	boss.rotation.y=PI+sin(t*5.2)*(0.18 if loss else 0.09)
	boss.pose(dt,0,Vector3.INF,Vector3.INF,"despair" if loss else "dance")
