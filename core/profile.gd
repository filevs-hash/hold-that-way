extends RefCounted

const Rules=preload("res://core/catalog.gd")
const SAVE="user://dispatch.cfg"
const BADGES=[
	["Първа доставка","wins",1],["Първа смяна","wins",3],["Професионалист","wins",10],
	["Златни ръце","wins",25],["Транспортна империя","wins",100],
	["Леко като перце","clean",1],["Без нито една драскотина","clean",5],["Като в аптека","clean",15],
	["Клиентът няма да забележи","broken",1],["Разходи за ремонт","broken",10],["Майстор на разрухата","broken",100],
	["Първи работен ден, последен работен ден","fails",1],["Шефът се обади","fails",5],
	["Вратата беше така","cost",120],["Застрахователен кошмар","cost",1000],["Пари в канала","cost",10000],
	["Човекът без ръце","drops",1],["Пръсти от масло","drops",10],["Пусни го!","drops",30],
	["Експерт по гравитация","falls",1],["Паднал ангел","falls",10],["Килимът е удобен","falls",25],
	["Със засилка","throws",1],["Български катапулт","throws",12],["Директно през прозореца","throws",60],
	["Първи бакшиш","earned",100],["На частно","earned",500],["Собствен бус","earned",1500],
	["Закъснявам за мача","fast",1],["По часовник","fast",10],["Светкавична доставка","fast",30],
	["Трите звезди","gold",1],["Всичко по устав","gold",5],["Хамал на годината","gold",25],
	["Целият вход","unique",15],["Обиколка на Русе","unique",30],["Международни превози","unique",75],["Сто и пет адреса","unique",105],
	["Нова премяна","owned",1],["На модния подиум","owned",5],["Никакъв страх","skills",4],
	["Пълен хаос","chaotic",1],["Заедно можем","coop",1],["Мебелите също страдат","damaged",1],
	["Пеша до магазина","metres",500],["Пеша до морето","metres",5000]
]
var options={"lefty":false,"size":1.0,"opacity":0.92,"shift":0.0,"sensitivity":1.0,"vibration":true,
	"music":0.52,"voices":0.9,"ambient":0.58,"effects":0.85,"graphics":0,"replays":true,"nickname":"Хамалин"}
var data={"coins":0,"xp":0,"totals":{},"best":{},"owned":[0],"outfit":[0,0,0,0],"paint":0,"bonus":false,"streak":0,"times":{}}

func restore():
	var file=ConfigFile.new()
	if file.load(SAVE)==OK:
		data.merge(file.get_value("game","progress",{}),true)
		options.merge(file.get_value("game","options",{}),true)

func save():
	var file=ConfigFile.new()
	file.set_value("game","progress",data)
	file.set_value("game","options",options)
	var err=file.save(SAVE+".tmp")
	if err==OK:
		err=DirAccess.rename_absolute(ProjectSettings.globalize_path(SAVE+".tmp"),ProjectSettings.globalize_path(SAVE))
	if err!=OK: push_error("Неуспешен запис: "+error_string(err))
	return err

func add(key:String,n:int):
	data.totals[key]=data.totals.get(key,0)+n

func record(result:Dictionary,cooperative:bool):
	var r=result
	add("cost",r.bill)
	add("broken",r.broken)
	for p in r.people:
		for key in ["falls","drops","skills","throws","metres"]: add(key,int(p[key]))
	if r.success:
		add("wins",1)
		add("clean",int(r.health>=99.99))
		add("damaged",int(r.health<70))
		add("gold",int(r.stars==3))
		add("chaotic",int(r.mode==3))
		add("fast",int(r.time<=r.limit))
		add("coop",int(cooperative))
		add("earned",r.coins)
		data.coins+=r.coins
		data.xp+=r.stars*50
		data.best[r.level]=maxi(data.best.get(r.level,0),r.stars)
		data.totals.unique=data.best.size()
		if not data.times.has(r.level): data.times[r.level]=[]
		var times=data.times[r.level]
		times.append(r.time)
		times.sort()
		if times.size()>5: times.resize(5)
	else: add("fails",1)
	save()

func equip(id:int,hero:int):
	if id not in data.owned:
		if data.coins<price(id): return false
		data.coins-=price(id)
		data.owned.append(id)
		add("owned",1)
	if id<=6: data.outfit[hero]=id
	elif id<=9: data.paint=id-6
	else: data.bonus=true
	save()
	return true

func price(id:int)->int:
	return 40+20*id

func earned()->int:
	var count=0
	for badge in BADGES:
		if data.totals.get(badge[1],0)>=badge[2]: count+=1
	return count
