extends RefCounted

const Kit=preload("res://squad.gd")
const FILE="user://station-v3.cfg"
const PROFILE_VERSION=3
const OPS=["微光补给星系","赤砾风暴星系","澄海候居星系"]
const CONTRACTS=["完成首次战斗结算","累计清除 150 个威胁目标","首次抵达补能星系","解锁候居星系航段"]
const TARGET=[1,150,1,1]
const BOUNTY=[30,45,50,75]
const LAB=["舰队装甲校准","聚变堆预充","行星引力护盾"]
const EFFECT=["每级提升全舰队装甲 8%","每级增加 8 点战舰初始能量","每级增加 10 点行星开场护盾"]
const MATERIALS={"character_exp":999999,"talent_manual":999999,"relic_exp":999999,"character_tickets":999,"weapon_tickets":999,"wish_shards":0,"relics":[]}
const DEFAULT_DATA={"profile_version":PROFILE_VERSION,"credits":0,"runs":0,"kills":0,"wins":0,"open":0,"route_refuels":0,"lab":[0,0,0],"claimed":[false,false,false,false],"history":[],"checkpoint":{},"speed":1,"volume":75,"muted":false,"inventory":{"character_exp":999999,"talent_manual":999999,"relic_exp":999999,"character_tickets":999,"weapon_tickets":999,"wish_shards":0,"relics":[]},"wish":{"character":0,"weapon":0},"codex":{"monsters":[],"weapons":[],"relics":[]},"unlocked_ships":[0],"formation":[0],"story_flags":{},"tutorial_flags":{},"tutorial_step":0,"phase":"training","patrol_clears":0,"patrol_unlocks":["tutorial"],"hunt_unlocks":[],"hunt_records":{},"first_clears":{},"pending_comic":""}
var path=FILE
var is_new_profile=true
var data=DEFAULT_DATA.duplicate(true)
var error=""

func clear_local(extra_paths=[]):
	var files=[path,path+".bak",path+".tmp"]
	for extra_path in extra_paths:
		files.append(str(extra_path))
	for file_path in files:
		var absolute=ProjectSettings.globalize_path(str(file_path))
		if not FileAccess.file_exists(absolute):continue
		var result=DirAccess.remove_absolute(absolute)
		if result!=OK:
			error="清档失败：无法删除本机档案（%s）"%absolute
			return false
	data=DEFAULT_DATA.duplicate(true)
	is_new_profile=true
	error=""
	return true

func load_local():
	is_new_profile=true
	var cfg=ConfigFile.new()
	for candidate in [path,path+".bak"]:
		if cfg.load(candidate)!=OK:continue
		var d=cfg.get_value("station","profile",{})
		if not d is Dictionary:continue
		if not ["lab","claimed","history","checkpoint"].all(func(k):return d.has(k) and typeof(d[k])==typeof(data[k])):continue
		if d.lab.size()!=3 or d.claimed.size()!=4:continue
		var legacy=not d.has("unlocked_ships") or not d.has("formation")
		for k in data:
			if d.has(k) and typeof(d[k])==typeof(data[k]):
				if k in ["inventory","wish"] and d[k] is Dictionary:
					for subkey in d[k]:data[k][subkey]=d[k][subkey]
				else:data[k]=d[k]
		for key in MATERIALS:
			if not data.inventory.has(key):data.inventory[key]=MATERIALS[key].duplicate(true) if MATERIALS[key] is Array or MATERIALS[key] is Dictionary else MATERIALS[key]
		for pool in ["character","weapon"]:
			if not data.wish.has(pool):data.wish[pool]=0
		if legacy:
			data.profile_version=PROFILE_VERSION
			data.unlocked_ships=Array(range(Kit.COUNT))
			data.formation=Array(range(Kit.FORMATION_LIMIT))
			data.story_flags={"prologue":true,"first_battle":true,"rescue_second":true,"enemy_scan":true,"first_hunt":true}
			data.tutorial_flags={"battle":true,"level":true,"relic":true,"weapon":true,"resistance":true,"formation":true}
			data.tutorial_step=99
			data.patrol_unlocks=["materials","relics","elite"]
			data.hunt_unlocks=["flagship"]
			data.hunt_records={}
			data.first_clears={}
			data.phase="loop"
			data.patrol_clears=maxi(3,int(data.get("wins",0)))
		else:
			if not data.unlocked_ships is Array:data.unlocked_ships=[0]
			if not data.formation is Array:data.formation=[0]
			if not data.story_flags is Dictionary:data.story_flags={}
			if not data.tutorial_flags is Dictionary:data.tutorial_flags={}
			if not data.patrol_unlocks is Array:data.patrol_unlocks=["tutorial"]
			if not data.hunt_unlocks is Array:data.hunt_unlocks=[]
			if not data.hunt_records is Dictionary:data.hunt_records={}
			if not data.first_clears is Dictionary:data.first_clears={}
			if not data.has("phase"):data.phase="training" if int(data.get("tutorial_step",0))<5 else "loop"
			if not data.has("patrol_clears"):data.patrol_clears=0
			if not data.has("pending_comic"):data.pending_comic=""
			data.profile_version=PROFILE_VERSION
		if not data.codex is Dictionary:data.codex={"monsters":[],"weapons":[],"relics":[]}
		for category in ["monsters","weapons","relics"]:
			if not data.codex.has(category) or not data.codex[category] is Array:data.codex[category]=[]
		is_new_profile=false
		if legacy:save()
		return

func is_ship_unlocked(ship_id):
	return data.unlocked_ships is Array and data.unlocked_ships.has(int(ship_id))

func current_formation():
	var result=[]
	if not data.formation is Array:return [0]
	for raw_id in data.formation:
		var id=int(raw_id)
		if id>=0 and id<Kit.COUNT and is_ship_unlocked(id) and not result.has(id):result.append(id)
		if result.size()>=Kit.FORMATION_LIMIT:break
	return result if not result.is_empty() else [0]

func set_formation(ids):
	if not ids is Array:return false
	var next=[]
	for raw_id in ids:
		var id=int(raw_id)
		if id<0 or id>=Kit.COUNT or not is_ship_unlocked(id) or next.has(id):continue
		next.append(id)
		if next.size()>=Kit.FORMATION_LIMIT:break
	if next.is_empty():return false
	data.formation=next
	return save()

func unlock_ship(ship_id):
	var id=int(ship_id)
	if id<0 or id>=Kit.COUNT or is_ship_unlocked(id):return false
	data.unlocked_ships.append(id)
	return true

func set_story_flag(flag,value=true):
	if not data.story_flags is Dictionary:data.story_flags={}
	data.story_flags[str(flag)]=value

func story_seen(flag):
	return bool(data.story_flags.get(str(flag),false)) if data.story_flags is Dictionary else false

func set_tutorial_flag(flag,value=true):
	if not data.tutorial_flags is Dictionary:data.tutorial_flags={}
	data.tutorial_flags[str(flag)]=value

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
	var tutorial_guarantee=pool=="weapon" and not bool(data.get("tutorial_flags",{}).get("weapon",false)) and int(data.get("tutorial_step",0))>=2
	var pity=int(data.wish.get(pool,0))
	for i in drawn:
		if tutorial_guarantee:
			rare+=1
			pity=0
			tutorial_guarantee=false
			continue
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

func checkpoint(sim,op,builds,focus=""):
	var actors=[]
	for a in sim.members:actors.append([a.energy,a.dealt,a.ults,a.basic_count,a.enhanced_ready,a.ult_requested])
	data.checkpoint={"version":6,"op":op,"mode":sim.mode,"focus":focus,"ship_ids":sim.active_ids.duplicate(),"wave":sim.wave,"builds":builds.duplicate(true),"hp":sim.hp,"cap":sim.capacity,"shield":sim.shield,"kills":sim.kills,"actors":actors,"random":sim.rng.state}
	save()

func settle(sim,op,focus=""):
	if data.checkpoint.is_empty():return {}
	var win=sim.state=="won"
	var mode=str(sim.mode)
	var reward=(15*(op+1) if win else 12)+sim.wave*4+int(sim.kills/10)
	var first_clear=false
	var row={"win":win,"op":op,"mode":mode,"focus":focus,"ship_ids":sim.active_ids.duplicate(),"wave":sim.wave,"kills":sim.kills,"reward":reward,"date":Time.get_date_string_from_system(),"hp":ceili(sim.hp),"dmg":[],"ults":[],"habitable":false,"first_clear":false,"grant_id":"","grant_amount":0,"loss_reason":"行星 X 耐久归零" if not win else ""}
	for a in sim.members:
		row.dmg.append(roundi(a.dealt))
		row.ults.append(a.ults)
	if mode=="tutorial" and not story_seen("tutorial_materials"):
		data.inventory.character_exp=int(data.inventory.get("character_exp",0))+1500
		data.inventory.talent_manual=int(data.inventory.get("talent_manual",0))+500
		data.inventory.relic_exp=int(data.inventory.get("relic_exp",0))+1000
		data.inventory.weapon_tickets=int(data.inventory.get("weapon_tickets",0))+1
		set_story_flag("tutorial_materials",true)
	elif mode=="patrol" and win:
		data.patrol_clears=int(data.get("patrol_clears",0))+1
		var material={"experience":"character_exp","tactics":"talent_manual","relic":"relic_exp"}.get(focus,"character_exp")
		var grant=[700,900,1200][clampi(op,0,2)]
		data.inventory[material]=int(data.inventory.get(material,0))+grant
		data.inventory.character_tickets=int(data.inventory.get("character_tickets",0))+1
		var patrol_relic=Kit.new_relic("patrol_%d_%d"%[data.patrol_clears,Time.get_ticks_msec()])
		add_relic(patrol_relic)
		row.grant_id=material
		row.grant_amount=grant
		row.gacha_grant=1
		data.patrol_unlocks=["experience","tactics","relic"]
	elif mode=="hunt":
		var hunt_key=str(focus if focus!="" else "flagship")
		var record=data.hunt_records.get(hunt_key,{"wins":0,"attempts":0})
		record.attempts=int(record.get("attempts",0))+1
		if win:
			record.wins=int(record.get("wins",0))+1
			first_clear=not bool(data.first_clears.get(hunt_key,false))
			if first_clear:
				data.first_clears[hunt_key]=true
				var relic=Kit.new_relic("hunt_first_%s_%d"%[hunt_key,Time.get_ticks_msec()],4,1,5)
				add_relic(relic)
				data.inventory.relic_exp=int(data.inventory.get("relic_exp",0))+5000
			else:
				var relic=Kit.new_relic("hunt_%s_%d"%[hunt_key,Time.get_ticks_msec()])
				add_relic(relic)
			data.credits+=reward
		else:
			data.credits+=12+sim.wave*4
		data.hunt_records[hunt_key]=record
		row.first_clear=first_clear
		row.habitable=win
		row.reward=5000 if first_clear else (reward if win else 12+sim.wave*4)
	else:
		data.credits+=reward
	if mode!="hunt":data.credits+=reward
	data.runs+=1
	data.kills+=sim.kills
	if win:
		data.wins+=1
		data.open=maxi(data.open,mini(2,op+1))
		data.route_refuels=mini(3,int(data.get("route_refuels",0))+1)
	if mode=="tutorial" and win:
		data.tutorial_step=maxi(int(data.tutorial_step),2)
		set_story_flag("first_battle",true)
		set_tutorial_flag("battle",true)
		data.phase="training"
	data.history.push_front(row)
	if data.history.size()>8:data.history.pop_back()
	data.checkpoint={}
	save()
	return row
