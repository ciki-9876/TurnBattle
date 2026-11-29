extends RefCounted

const FILE="user://station-v3.cfg"
const OPS=["黎明防线","停电街区","长夜核心"]
const CONTRACTS=["完成首次结算","累计击杀 150 名敌人","首次防守成功","通关停电街区"]
const TARGET=[1,150,1,1]
const BOUNTY=[30,45,50,75]
const LAB=["基地装甲","预充电池","应急屏障"]
const EFFECT=["每级增加 16 点基地生命上限","每级增加 8 点全员初始能量","每级增加 10 点开场护盾"]
var path=FILE
var data={"credits":0,"runs":0,"kills":0,"wins":0,"open":0,"lab":[0,0,0],"claimed":[false,false,false,false],"history":[],"checkpoint":{},"speed":1,"volume":75,"muted":false}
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
			if d.has(k) and typeof(d[k])==typeof(data[k]):data[k]=d[k]
		return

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
	for a in sim.members:actors.append([a.energy,a.dealt,a.ults])
	data.checkpoint={"op":op,"wave":sim.wave,"builds":builds.duplicate(true),"hp":sim.hp,"cap":sim.capacity,"shield":sim.shield,"kills":sim.kills,"mods":sim.upgrades.duplicate(),"actors":actors,"random":sim.rng.state}
	save()

func settle(sim,op):
	if data.checkpoint.is_empty():return {}
	var win=sim.state=="won"
	var reward=(15*(op+1) if win else 0)+sim.wave*4+int(sim.kills/10)
	var row={"win":win,"op":op,"wave":sim.wave,"kills":sim.kills,"reward":reward,"date":Time.get_date_string_from_system(),"hp":ceili(sim.hp),"dmg":[]}
	for a in sim.members:row.dmg.append(roundi(a.dealt))
	data.credits+=reward
	data.runs+=1
	data.kills+=sim.kills
	if win:
		data.wins+=1
		data.open=maxi(data.open,mini(2,op+1))
	data.history.push_front(row)
	if data.history.size()>8:data.history.pop_back()
	data.checkpoint={}
	save()
	return row
