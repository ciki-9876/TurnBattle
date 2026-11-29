extends RefCounted

const FILE="user://station-v3.cfg"
const OPS=["微光补给星系","赤砾风暴星系","澄海候居星系"]
const CONTRACTS=["完成首次星际护航","累计清除 150 个威胁目标","首次抵达补能星系","解锁候居星系航段"]
const TARGET=[1,150,1,1]
const BOUNTY=[30,45,50,75]
const LAB=["舰队装甲校准","聚变堆预充","行星引力护盾"]
const EFFECT=["每级提升全舰队装甲 8%","每级增加 8 点战舰初始能量","每级增加 10 点行星开场护盾"]
const MATERIALS={"character_exp":999999,"talent_manual":999999,"relic_exp":999999,"character_tickets":999,"weapon_tickets":999,"wish_shards":0,"relics":[]}
var path=FILE
var data={"credits":0,"runs":0,"kills":0,"wins":0,"open":0,"route_refuels":0,"lab":[0,0,0],"claimed":[false,false,false,false],"history":[],"checkpoint":{},"speed":1,"volume":75,"muted":false,"inventory":MATERIALS.duplicate(true),"wish":{"character":0,"weapon":0},"codex":{"monsters":[],"weapons":[],"relics":[]}}
var error=""

func load_local():
	var cfg=ConfigFile.new()
	for candidate in [path,path+".bak"]:
		if cfg.load(candidate)!=OK:continue
		var d=cfg.get_value("station","profile",{})
		if not d is Dictionary:continue
		if not ["lab","claimed","history","checkpoint"].all(func(k):return d.has(k) and typeof(d[k])==typeof(data[k])):continue
		if d.lab.size()!=3 or d.claimed.size()!=4:continue
		for k in data:
			if d.has(k) and typeof(d[k])==typeof(data[k]):
				if k in ["inventory","wish"] and d[k] is Dictionary:
					for subkey in d[k]:data[k][subkey]=d[k][subkey]
				else:data[k]=d[k]
		for key in MATERIALS:
			if not data.inventory.has(key):data.inventory[key]=MATERIALS[key].duplicate(true) if MATERIALS[key] is Array or MATERIALS[key] is Dictionary else MATERIALS[key]
		for pool in ["character","weapon"]:
			if not data.wish.has(pool):data.wish[pool]=0
		if not data.codex is Dictionary:data.codex={"monsters":[],"weapons":[],"relics":[]}
		for category in ["monsters","weapons","relics"]:
			if not data.codex.has(category) or not data.codex[category] is Array:data.codex[category]=[]
		return

func inventory_count(item):
	return int(data.inventory.get(item,0))

func consume(item,amount):
	if amount<=0:return true
	if inventory_count(item)<amount:return false
	data.inventory[item]=inventory_count(item)-amount
	return true

func add_relic(relic):
	if not relic is Dictionary:return false
	if not data.inventory.relics is Array:data.inventory.relics=[]
	data.inventory.relics.append(relic.duplicate(true))
	return true

func draw_wish(pool,amount):
	if pool not in ["character","weapon"]:return {"drawn":0,"rare":0}
	var ticket="character_tickets" if pool=="character" else "weapon_tickets"
	var drawn=mini(clampi(amount,1,10),inventory_count(ticket))
	if drawn<=0:return {"drawn":0,"rare":0,"pool":pool}
	consume(ticket,drawn)
	var rare=0
	var pity=int(data.wish.get(pool,0))
	for i in drawn:
		var chance=0.02
		if pity>=45:chance=minf(0.96,0.02+float(pity-44)*0.10)
		pity+=1
		if pity>=60 or randf()<chance:
			rare+=1
			pity=0
	data.wish[pool]=pity
	return {"drawn":drawn,"rare":rare,"pool":pool,"pity":pity}

func save():
	var cfg=ConfigFile.new()
	cfg.set_value("station","profile",data)
	var p=ProjectSettings.globalize_path(path)
	if cfg.save(path+".tmp")!=OK:error="保存失败：无法写入本机档案";return false
	if FileAccess.file_exists(p):
		if DirAccess.rename_absolute(p,p+".bak")!=OK:error="保存失败：无法备份旧档案";return false
	if DirAccess.rename_absolute(p+".tmp",p)!=OK:
		if FileAccess.file_exists(p+".bak"):DirAccess.rename_absolute(p+".bak",p)
		error="保存失败：请检查剩余空间"
		return false
	error=""
	return true

func progress(i):return [data.runs,data.kills,data.wins,int(data.open>=2)][i]
func claim(i):
	if data.claimed[i] or progress(i)<TARGET[i]:return false
	data.claimed[i]=true
	data.credits+=BOUNTY[i]
	save()
	return true

func cost(i):return 30+25*data.lab[i]
func train(i):
	if data.lab[i]>=3 or data.credits<cost(i):return false
	data.credits-=cost(i)
	data.lab[i]+=1
	save()
	return true

func checkpoint(sim,op,builds):
	var actors=[]
	for a in sim.members:actors.append([a.energy,a.dealt,a.ults,a.basic_count,a.enhanced_ready,a.ult_requested])
	data.checkpoint={"version":5,"op":op,"wave":sim.wave,"builds":builds.duplicate(true),"hp":sim.hp,"cap":sim.capacity,"shield":sim.shield,"kills":sim.kills,"actors":actors,"random":sim.rng.state}
	save()

func settle(sim,op):
	if data.checkpoint.is_empty():return {}
	var win=sim.state=="won"
	var reward=(15*(op+1) if win else 0)+sim.wave*4+int(sim.kills/10)
	var row={"win":win,"op":op,"wave":sim.wave,"kills":sim.kills,"reward":reward,"date":Time.get_date_string_from_system(),"hp":ceili(sim.hp),"dmg":[],"ults":[],"habitable":win and op>=2}
	for a in sim.members:
		row.dmg.append(roundi(a.dealt))
		row.ults.append(a.ults)
	data.credits+=reward
	data.runs+=1
	data.kills+=sim.kills
	if win:
		data.wins+=1
		data.open=maxi(data.open,mini(2,op+1))
		data.route_refuels=mini(3,int(data.get("route_refuels",0))+1)
	data.history.push_front(row)
	if data.history.size()>8:data.history.pop_back()
	data.checkpoint={}
	save()
	return row
