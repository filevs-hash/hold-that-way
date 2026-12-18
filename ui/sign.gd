extends Control
# Painted, bevelled pieces of timber with carved lettering and slotted screws.
func _draw():
	var font=get_theme_default_font()
	for i in 2:
		var rng=RandomNumberGenerator.new()
		rng.seed=417+i
		var length=324 if i==0 else 389
		draw_set_transform(Vector2(205,54+i*83),-0.085 if i==0 else 0.037)
		var r=Rect2(-length/2.0,-44,length,92)
		var ink=Color("2b2132")
		var wood=StyleBoxFlat.new()
		wood.set_corner_radius_all(11)
		wood.bg_color=Color("613426")
		wood.border_color=ink
		wood.set_border_width_all(4)
		wood.shadow_color=Color("19132786")
		wood.shadow_size=8
		wood.shadow_offset=Vector2(1,6)
		var base=r
		base.position.y+=8
		draw_style_box(wood,base)
		wood=wood.duplicate()
		wood.bg_color=Color("ac592d")
		wood.shadow_size=0
		draw_style_box(wood,r)
		draw_line(r.position+Vector2(10,6),Vector2(r.end.x-10,r.position.y+6),Color("ffb150"),4)
		for j in 35:
			var start=Vector2(rng.randf_range(r.position.x+7,r.end.x-50),rng.randf_range(-32,40))
			draw_line(start,start+Vector2(rng.randf_range(10,45),-1),Color("77362166"),rng.randf_range(1,4))
		for s in [-1,1]:
			var center=Vector2((length*0.5-18)*s,0)
			draw_circle(center+Vector2.DOWN*2,8,ink)
			draw_circle(center,6,Color("d4d7cc"))
			draw_line(center-Vector2(3,3),center+Vector2(3,3),Color("515761"),2)
		var text="ДРЪЖ" if i==0 else "ОТТАМ!"
		var at=Vector2(-length*0.5,26.0)
		for y in [6,0]:
			draw_string_outline(font,at+Vector2.DOWN*y,text,HORIZONTAL_ALIGNMENT_CENTER,length,80,11,ink)
		draw_string(font,at+Vector2.DOWN*4,text,HORIZONTAL_ALIGNMENT_CENTER,length,80,Color("f27a20"))
		draw_string_outline(font,at,text,HORIZONTAL_ALIGNMENT_CENTER,length,80,3,Color("fff2cb") if i==0 else Color("ffd142"))
		draw_string(font,at,text,HORIZONTAL_ALIGNMENT_CENTER,length,80,Color("fff6df") if i==0 else Color("ffd142"))

