extends CanvasLayer
const Rules=preload("res://core/catalog.gd")
const Cargo=preload("res://art/cargo/cargo.gd")
const Logo=preload("res://ui/sign.gd")
const INK=Color("10213a")
const BLUE=Color("203956")
const SLATE=Color("335476")
const GOLD=Color("ffce39")
const ORANGE=Color("ff872e")
const CREAM=Color("fff5dc")
const DIM=Color("b8d5ea")
const MINT=Color("70e6be")
var app
var profile
var net
var sheet:Control
var page:=""
var toast:Label
var status:Label
var fade_at:=0.0
var hero:=0
var companion:=2
var mode:=0
var level:=0
var item:=0
var addr:=""
var code:=""
var ready_state:=false
var report={}
var wardrobe:=0
var _panel:PanelContainer
var prefs_page:=0

func setup(parent):
	app=parent
	profile=app.profile
	net=app.net
	layer=4
	toast=Label.new()
	add_child(toast)
	toast.z_index=50
	toast.mouse_filter=Control.MOUSE_FILTER_IGNORE
	toast.add_theme_stylebox_override("normal",_box(INK,16,14))
	toast.add_theme_color_override("font_color",GOLD)
	toast.add_theme_font_size_override("font_size",22)
	toast.hide()

func note(msg:String):
	if msg=="": return
	toast.text=msg
	toast.reset_size()
	toast.position=Vector2((get_viewport().get_visible_rect().size.x-toast.size.x)*0.5,35)
	toast.show()
	fade_at=Time.get_ticks_msec()*0.001+3.0

func _process(_dt):
	if toast.visible and Time.get_ticks_msec()*0.001>fade_at: toast.hide()
	if page=="room" and is_instance_valid(status):
		status.text=("%d мс" % net.ping) if not net.authority else "Домакин"

func _box(color:Color,radius:=18,pad:=0,depth:=0):
	var s=StyleBoxFlat.new()
	s.bg_color=color
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(pad)
	if depth>0:
		s.border_width_bottom=depth
		s.border_color=color.darkened(0.34)
		s.shadow_size=4
		s.shadow_offset=Vector2(0,3)
		s.shadow_color=Color("06162b48")
	return s

func _place(c:Control,x,y,w,h):
	c.position=Vector2(x,y)
	c.size=Vector2(w,h)
	return c

func _btn(parent:Node,text:String,callback:Callable,color:=BLUE,sz:=21,h:=54) -> Button:
	var b=Button.new()
	b.text=text
	b.custom_minimum_size=Vector2(0,h)
	b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size",sz)
	var lettering=INK if color in [GOLD,CREAM,MINT,ORANGE] else CREAM
	for state in ["normal","hover","pressed","disabled","focus"]:
		var look=_box(color,16,5,5)
		if state=="hover": look.bg_color=color.lightened(0.08)
		if state=="pressed":
			look.bg_color=color.darkened(0.09)
			look.border_width_bottom=2
		if state=="focus":
			look=_box(Color.TRANSPARENT,16)
			look.border_color=Color("fff3b4")
			look.set_border_width_all(3)
		b.add_theme_stylebox_override(state,look)
	for part in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		b.add_theme_color_override(part,lettering)
	b.pressed.connect(func():
		app.audio.sound("click")
		callback.call())
	parent.add_child(b)
	return b

func _label(parent:Node,text:String,sz:=21,color:=CREAM,align:=HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l=Label.new()
	l.text=text
	l.horizontal_alignment=align
	l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size",sz)
	l.add_theme_color_override("font_color",color)
	l.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	parent.add_child(l)
	return l

func _row(parent:Control,space:=12):
	var row=HBoxContainer.new()
	row.add_theme_constant_override("separation",space)
	parent.add_child(row)
	return row

func _column(parent:Control,space:=12):
	var col=VBoxContainer.new()
	col.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation",space)
	parent.add_child(col)
	return col

func _field(parent:Control,placeholder:String,value:String,limit:int,cb:Callable):
	var edit=LineEdit.new()
	edit.placeholder_text=placeholder
	edit.text=value
	edit.max_length=limit
	edit.custom_minimum_size=Vector2(0,56)
	edit.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	edit.add_theme_font_size_override("font_size",21)
	edit.add_theme_stylebox_override("normal",_box(BLUE,12,10))
	edit.add_theme_color_override("font_color",CREAM)
	edit.text_changed.connect(cb)
	parent.add_child(edit)
	return edit

func clear():
	if is_instance_valid(sheet):
		remove_child(sheet)
		sheet.queue_free()
	page=""
	sheet=null
	if app.yard: app.yard.show_hero=-1

func show_page(id:String):
	clear()
	page=id
	sheet=Control.new()
	add_child(sheet)
	sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sheet.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var view=get_viewport().get_visible_rect().size
	if id=="home":
		_home(view)
	elif id=="replay":
		var b=_btn(sheet,"ЗАБАВЕН КАДЪР    •    Пропусни",app.session.skip_replay,GOLD)
		_place(b,view.x/2-210,view.y-86,420,58)
	else:
		var tint=ColorRect.new()
		tint.color=Color("0713298e")
		sheet.add_child(tint)
		tint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var small=id in ["heroes","wardrobe"]
		if small: tint.color.a=0.16
		var panel=PanelContainer.new()
		_panel=panel
		sheet.add_child(panel)
		var skin=_box(Color("10213afa"),29,27,6)
		skin.shadow_size=16
		panel.add_theme_stylebox_override("panel",skin)
		var stack=_column(panel,14)
		var width=625 if small else (1040 if id=="results" else 860)
		if id in ["pause","settings"]: width=735
		panel.custom_minimum_size.x=width
		match id:
			"solo","free": _select(stack)
			"friends": _friends(stack)
			"room": _room(stack)
			"settings": _settings(stack)
			"heroes","wardrobe": _heroes(stack)
			"guide": _guide(stack)
			"records","badges": _records(stack)
			"pause": _pause(stack)
			"results": _results(stack)
		if page!=id: return
		panel.reset_size()
		panel.position=Vector2(60 if small else (view.x-panel.size.x)*0.5,(view.y-panel.size.y)*0.5)
		if panel.size.y>view.y-18:
			panel.scale=Vector2.ONE*(view.y-18)/panel.size.y
			panel.position=(view-panel.size*panel.scale)*0.5
	if page==id:
		sheet.modulate.a=0.1
		sheet.create_tween().tween_property(sheet,"modulate:a",1.0,0.14)

func _title(col,title:String,back:=true):
	var row=_row(col)
	_label(row,title,31,GOLD,HORIZONTAL_ALIGNMENT_LEFT)
	if back:
		var b=_btn(row,"Назад",go_back,SLATE,19,45)
		b.size_flags_horizontal=0
		b.custom_minimum_size.x=120

func _home(view:Vector2):
	var margin=maxf(26,view.x*0.042)
	var y=(view.y-720)/2
	var sign_board=Logo.new()
	sheet.add_child(sign_board)
	_place(sign_board,margin-18,y+28,420,205)
	var group=_column(sheet,12)
	_place(group,margin,y+247,375,436)
	_btn(group,"ИГРАЙ САМ",show_page.bind("solo"),GOLD,30,73)
	_btn(group,"ИГРАЙ С ПРИЯТЕЛ",show_page.bind("friends"),ORANGE,26,69)
	_btn(group,"СВОБОДНА ИГРА",show_page.bind("free"),CREAM,23,60)
	for pair in [[["Герои","heroes"],["Гардероб","wardrobe"]],[["Постижения","badges"],["Статистика","records"]],[["Настройки","settings"],["Как се играе","guide"]]]:
		var row=_row(group)
		for p in pair: _btn(row,p[0],show_page.bind(p[1]),INK,20,54)
	var wallet=_label(sheet,"   %d монети     •     %d опит   "%[profile.data.coins,profile.data.xp],20,GOLD)
	wallet.add_theme_stylebox_override("normal",_box(INK,24,10,3))
	wallet.reset_size()
	wallet.position=Vector2(view.x-wallet.size.x-38,28)
	var motto=_label(sheet,"  ДВАМА ХАМАЛИ. ЕДИН ДИВАН. НУЛЕВА КООРДИНАЦИЯ.  ",20,CREAM)
	motto.add_theme_stylebox_override("normal",_box(INK,20,12,4))
	motto.reset_size()
	motto.position=Vector2(view.x*0.647-motto.size.x/2,view.y-95)
	motto.rotation=-0.018

func _cycler(parent:Control,caption:String,fn:Callable):
	var row=_row(parent)
	for delta in [-1,1]:
		var btn=_btn(row,"‹" if delta==-1 else "›",fn.bind(delta),SLATE,29,53)
		btn.size_flags_horizontal=0
		btn.custom_minimum_size.x=74
		if delta==-1: _label(row,caption,22)

func _change(key:String,delta:int):
	match key:
		"hero": hero=posmod(hero+delta,4)
		"partner": companion=posmod(companion+delta,4)
		"level": level=posmod(level+delta,105)
		"world": level=(posmod(level/15+delta,7))*15+level%15
		"mode": mode=posmod(mode+delta,5 if page=="room" else 4)
		"item": item=posmod(item+delta,30)
		"wardrobe": wardrobe=posmod(wardrobe+delta,Rules.OUTFITS.size())
	if page=="room":
		net.choose(hero,profile.data.outfit[hero],level,mode)
	else: show_page(page)

func _select(col):
	var free=page=="free"
	if mode==4: mode=0
	_title(col,"Свободна игра" if free else "Нова смяна")
	_cycler(col,"Ти     •     "+Rules.HEROES[hero],func(d): _change("hero",d))
	_cycler(col,"Партньор     •     "+Rules.HEROES[companion],func(d): _change("partner",d))
	_label(col,Rules.team(hero,companion),18,MINT)
	if free:
		_cycler(col,Cargo.item_name(item),func(d): _change("item",d))
	else:
		_cycler(col,Rules.MODES[mode],func(d): _change("mode",d))
	_cycler(col,"Свят %d     •     "%(level/15+1)+Rules.WORLDS[level/15],func(d): _change("world",d))
	_cycler(col,"Адрес %02d / 15    •    "%(level%15+1)+("Без часовник" if free else Cargo.item_name(Rules.cargo(level))),func(d): _change("level",d))
	var best=profile.data.times.get(level,[])
	_label(col,"Свободно сменяй гравитацията, героя и товара." if free else ("Рекорд  "+Rules.pretty(best[0])+"    •    "+str(profile.data.best[level])+" от 3 звезди" if not best.is_empty() else "Нова поръчка     •     Доставете товара до жълтата зона."),18,DIM)
	_btn(col,"ЗАПОЧНИ",app.start_solo.bind(4 if free else mode),GOLD,25,66)

func _friends(col):
	_title(col,"Играй с приятел")
	_field(col,"Име на хамала",profile.options.nickname,18,func(value): profile.options.nickname=value)
	_cycler(col,Rules.HEROES[hero],func(d): _change("hero",d))
	_btn(col,"Създай стая през Wi-Fi",_connect_room.bind(0),GOLD,23,62)
	_label(col,"За интернет въведи адреса на отделния сървър.",18,DIM)
	_field(col,"Адрес или IP и порт  •  незадължително за Wi-Fi",addr,120,func(value): addr=value)
	_field(col,"Код за покана от 5 символа",code,5,func(value): code=value)
	var row=_row(col)
	_btn(row,"Нова стая на сървъра",_connect_room.bind(1),CREAM,20,60)
	_btn(row,"Присъедини се",_connect_room.bind(2),ORANGE,21,60)

func _connect_room(kind:int):
	var nick=profile.options.nickname.strip_edges()
	if not nick: nick=Rules.HEROES[hero]
	profile.save()
	var clothes=profile.data.outfit[hero]
	if kind==0:
		net.host(nick,hero,clothes)
	elif kind==2 and code.strip_edges().length()!=5: note("Въведи кода от поканата.")
	elif kind==1 and addr.strip_edges().is_empty(): note("Въведи адреса на сървъра.")
	else:
		note("Установяване на връзка…")
		net.join(addr,code if kind==2 else "",nick,hero,clothes)

func _room(col):
	var info=net.room
	if net.slot<0: return
	level=info.level
	mode=info.mode
	hero=info.players[net.slot].hero
	ready_state=info.players[net.slot].ready
	_title(col,"Стая    "+info.code)
	var top=_row(col)
	_btn(top,"Копирай покана",_invite,CREAM,19)
	status=_label(top,"Домакин",18,DIM)
	for person in info.players:
		_label(col,("%s    •    %s    •    %s" % [person.name,Rules.HEROES[person.hero],"Готов" if person.ready else "Избира герой"]) if person.connected else "Свободно място",21,MINT if person.ready else CREAM)
	_cycler(col,"Ти   •   "+Rules.HEROES[hero],func(d): _change("hero",d))
	if net.slot==0:
		_cycler(col,Rules.MODES[mode],func(d): _change("mode",d))
		_cycler(col,Rules.WORLDS[level/15],func(d): _change("world",d))
		_cycler(col,"Адрес %02d    •    "%(level%15+1)+Cargo.item_name(Rules.cargo(level)),func(d): _change("level",d))
	else:
		_label(col,Rules.WORLDS[level/15]+"   •   "+str(level%15+1)+"   •   "+Rules.MODES[mode],20,GOLD)
	_btn(col,"ОТКАЖИ ГОТОВНОСТ" if ready_state else "ГОТОВ СЪМ",net.ready_up.bind(not ready_state),ORANGE if ready_state else GOLD,23,60)

func _invite():
	DisplayServer.clipboard_set(net.invitation())
	note(net.invitation())

func go_back():
	if page=="room" or page=="friends": net.leave()
	if page=="settings":
		app.apply_settings()
		profile.save()
	if page=="pause": app.resume()
	elif page=="results": app.home()
	elif page=="replay": app.session.skip_replay()
	elif page!="home": show_page("home")

func _settings(col):
	_title(col,"Настройки")
	var opt=profile.options
	var tabs=_row(col)
	for i in 3:
		_btn(tabs,["Управление","Звук","Графика"][i],_tab.bind(i),GOLD if prefs_page==i else BLUE,21)
	match prefs_page:
		0:
			_slider(col,"Размер","size",0.75,1.25)
			_slider(col,"Видимост","opacity",0.35,1)
			_slider(col,"Камера","sensitivity",0.3,2.5)
			_slider(col,"Отместване","shift",0,96)
			_toggle(col,"Лява ръка","lefty")
			_toggle(col,"Вибрации","vibration")
			_label(col,"Задръж паузата за подредба на бутоните.",17,DIM)
		1:
			_slider(col,"Музика","music",0,1)
			_slider(col,"Реплики","voices",0,1)
			_slider(col,"Атмосфера","ambient",0,1)
			_slider(col,"Ефекти","effects",0,1)
		2:
			_cycler(col,["Автоматична","Ниска","Средна","Висока"][opt.graphics],_quality)
			_toggle(col,"Повторения","replays")
			_label(col,"Автоматичният режим променя 3D резолюцията според кадрите.",16,DIM)
	_btn(col,"ЗАПАЗИ",go_back,GOLD)

func _tab(i:int):
	prefs_page=i
	show_page("settings")

func _quality(step:int):
	profile.options.graphics=posmod(profile.options.graphics+step,4)
	app.apply_settings()
	show_page("settings")

func _toggle(col,text:String,key:String):
	var row=_row(col)
	_label(row,text,20,CREAM,HORIZONTAL_ALIGNMENT_LEFT)
	_btn(row,"Включено" if profile.options[key] else "Изключено",_flip.bind(key),MINT if profile.options[key] else SLATE,18,46)

func _flip(key:String):
	profile.options[key]=not profile.options[key]
	show_page("settings")

func _slider(col,text:String,key:String,minimum:float,maximum:float):
	var row=_row(col)
	_label(row,text,19,CREAM,HORIZONTAL_ALIGNMENT_LEFT)
	var s=HSlider.new()
	s.min_value=minimum
	s.max_value=maximum
	s.step=0.01 if maximum<10 else 1.0
	s.value=profile.options[key]
	s.custom_minimum_size=Vector2(350,49)
	s.add_theme_stylebox_override("slider",_box(SLATE,7,6))
	s.add_theme_stylebox_override("grabber_area",_box(GOLD,7,6))
	row.add_child(s)
	var l=_label(row,"%.2f"%s.value,18,GOLD)
	s.value_changed.connect(func(v):
		profile.options[key]=v
		l.text="%.2f"%v
		app.apply_settings())

func _heroes(col):
	if app.yard: app.yard.show_hero=hero
	_title(col,"Гардероб" if page=="wardrobe" else "Персонажи")
	_cycler(col,Rules.HEROES[hero],func(d): _change("hero",d))
	if page=="heroes":
		for i in 5:
			var row=_row(col)
			var value=Rules.STATS[hero][i]
			_label(row,["Сила","Скорост","Издръжливост","Баланс","Подвижност"][i],20,CREAM,HORIZONTAL_ALIGNMENT_LEFT)
			_label(row,"▰".repeat(value)+"▱".repeat(10-value),20,MINT)
			_label(row,str(value)+" / 10",19,GOLD)
		_label(col,Rules.SKILLS[hero].to_upper(),23,GOLD)
		_label(col,Rules.DESCS[hero],18,CREAM)
		_btn(col,"ВЗИМАМ ГО",show_page.bind("solo"),GOLD)
	else:
		_label(col,"%d монети   •   %d опит"%[profile.data.coins,profile.data.xp],21,GOLD)
		_cycler(col,Rules.OUTFITS[wardrobe],func(d): _change("wardrobe",d))
		var owned=wardrobe in profile.data.owned
		_btn(col,"ИЗБЕРИ" if owned else "КУПИ   •   %d монети"%profile.price(wardrobe),_equip,GOLD)

func _equip():
	if not profile.equip(wardrobe,hero): note("Не достигат монети. Направи още една доставка!")
	else:
		app.rebuild_yard()
		show_page("wardrobe")
		note("Готово!")

func _guide(col):
	_title(col,"Как се играе")
	for text in [
		"1    Застани до твоя край и натисни „Хвани“. Партньорът помага.",
		"2    Движи се към жълтата зона. Плъзни по сцената за оглед.",
		"3    Наклони или завърти товара. При преграда избери „Действие“.",
		"4    За силно хвърляне двамата натиснете почти едновременно.",
		"5    Вземи звезди за доставка, добро време и малко щети.",
		"Компютър    WASD • E хвани • F действие • R хвърли • Q умение",
		"Shift тичай • Ctrl клек • интервал скок • Tab смяна на герой",
		"Z / X завърти • T / G височина • 1 – 7 команди • Esc пауза",
		"Задръж иконата за пауза, за да разместиш бутоните."
	]:
		_label(col,text,19,DIM if text.begins_with("Компютър") else CREAM,HORIZONTAL_ALIGNMENT_LEFT)
	_btn(col,"ДА ПОТЕГЛЯМЕ",show_page.bind("solo"),GOLD)

func _records(col):
	var t=profile.data.totals
	if page=="badges":
		_title(col,"Постижения   %d / %d"%[profile.earned(),profile.BADGES.size()])
		var scroll=ScrollContainer.new()
		scroll.custom_minimum_size.y=480
		col.add_child(scroll)
		var list=_column(scroll,7)
		for badge in profile.BADGES:
			var n=t.get(badge[1],0)
			var row=_row(list)
			_label(row,badge[0],19,MINT if n>=badge[2] else CREAM,HORIZONTAL_ALIGNMENT_LEFT)
			_label(row,"%d / %d"%[mini(n,badge[2]),badge[2]],18,GOLD if n>=badge[2] else DIM,HORIZONTAL_ALIGNMENT_RIGHT)
	else:
		_title(col,"Статистика")
		_label(col,"%d доставки   •   %d монети   •   %d опит"%[t.get("wins",0),profile.data.coins,profile.data.xp],22,MINT)
		_label(col,"%d м пеша   •   %d падания   •   %d € щети"%[t.get("metres",0),t.get("falls",0),t.get("cost",0)])
		_label(col,"Рекорд в безкрайна доставка   •   %d"%profile.data.streak,19)
		_cycler(col,Rules.WORLDS[level/15]+"   •   "+str(level%15+1),func(d): _change("level",d))
		_label(col,"Най-добри времена на устройството",20,GOLD)
		var times=profile.data.times.get(level,[])
		for i in times.size(): _label(col,"%d.     %s"%[i+1,Rules.pretty(times[i])],20,MINT)
		if not times: _label(col,"Няма завършена доставка на този адрес.",19,DIM)

func _pause(col):
	_title(col,"Смяната продължава",false)
	_btn(col,"ПРОДЪЛЖИ",app.resume,GOLD)
	if app.session.coop:
		_label(col,"Играта на партньора продължава.",18,DIM)
		if net.slot==0: _btn(col,"Смени адреса",net.lobby)
	else:
		_btn(col,"Върни товара до последния завой",app.rescue)
		_btn(col,"Отначало",app.restart)
	_btn(col,"Главно меню",app.home,SLATE)

func _results(col):
	var r=report
	var ok=r.success
	var title="Доставено!" if ok else "Товарът не издържа!"
	if r.mode==2: title+="    •    Серия "+str(app.streak)
	_title(col,title,false)
	var top=_row(col)
	_label(top,("%d / 3 звезди"%r.stars) if ok else "Нова смяна?",28,GOLD)
	_label(top,Rules.pretty(r.time)+"  /  "+Rules.pretty(r.limit),22)
	_label(top,"%d%% здраве   •   +%d монети"%[roundi(r.health),r.coins],20,MINT)
	if r.mode==1 and ok:
		_label(col,"Медал   •   "+("Злато" if r.time<r.limit*0.65 else ("Сребро" if r.time<r.limit else "Бронз")),19,GOLD)
	var body=_row(col,24)
	var crew=_column(body,7)
	_label(crew,"Комисия по вината",22,GOLD)
	for i in 2:
		var p=r.people[i]
		var name_text=app.session.game.config.players[i].name.left(16)
		_label(crew,"%s    •    %d%% вина"%[name_text,r.blame if i==0 else 100-r.blame],19,MINT)
		_label(crew,"%d м  •  %d падания  •  %d изпускания"%[roundi(p.metres),p.falls,p.drops],17)
	_label(crew,r.reason if r.reason!="" else "И двамата отричат.",16,DIM)
	var reaction=_column(body,0)
	var portrait=preload("res://ui/foreman.gd").new()
	reaction.add_child(portrait)
	var loss=(150 if ok else 0)<r.bill
	portrait.setup(loss)
	_label(reaction,"Шефът",17,ORANGE if loss else MINT)
	var bill=_column(body,4)
	_label(bill,"Фактура   •   %d счупени вещи"%r.broken,21,GOLD)
	_label(bill,"Доставка     +%d €"%(150 if ok else 0),18)
	for key in r.invoice:
		_label(bill,"%s     −%d €"%[key,r.invoice[key]],17,CREAM)
	var profit=(150 if ok else 0)-r.bill
	_label(bill,"Печалба    %d €"%profit,22,MINT if profit>=0 else ORANGE)
	_label(col,r.award.to_upper(),21,GOLD)
	_label(col,"Решението на комисията е окончателно и напълно несправедливо.",17,DIM)
	var bottom=_row(col)
	if not app.session.coop:
		_btn(bottom,"Реванш",app.restart,SLATE)
		if profile.options.replays and app.session.stored>1: _btn(bottom,"Повторение",app.session.play_replay,SLATE)
		if ok: _btn(bottom,"Следващо",app.next_level,GOLD)
	elif net.slot==0: _btn(bottom,"Реванш / карта",net.lobby,GOLD)
	else: _label(bottom,"Домакинът избира следващия адрес.",17,DIM)
	_btn(bottom,"Меню",app.home,CREAM)

