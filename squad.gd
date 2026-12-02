extends RefCounted

const Elements=preload("res://elements.gd")
const TalentTree=preload("res://talents.gd")

const COUNT=8
const FORMATION_LIMIT=6
const ARCHETYPE=[0,1,2,3,0,1,3,2]
const FOCUS_SECTORS=[0,1,2,3,4,5,0,3]
const NAMES=["烈隼号 · A1","鸣雷号 · B2","光矛号 · C3","壁垒号 · D4","陨星号 · E5","幽影号 · F6","棱卫号 · G7","岚影号 · H8"]
const ROLE=["突击舰 · 热能","干扰舰 · 电磁","聚焦舰 · 光束","护航舰 · 风压","重炮舰 · 热能","游击舰 · 风压","防卫舰 · 光束","破袭舰 · 电磁"]
const WEAPON=["赤羽轨道炮","雷暴线圈炮","日冕光矛","磁暴护航阵列","陨星裂解炮","幽影风切刃","棱卫棱镜盾","岚影相位刃"]
const PASSIVE=["穿甲弹增幅至 36%；热能伤害 +8%","锁定标记延长 2 秒；电磁伤害 +8%","攻击锁定目标伤害 +22%；光束伤害 +8%","护盾输出 +20%；风压伤害 +8%","穿甲弹增幅至 36%；热能伤害 +8%","锁定标记延长 2 秒；风压伤害 +8%","行星护盾上限 +12%；光束伤害 +8%","对破韧目标伤害 +20%；电磁伤害 +8%"]
const E1=["穿甲标记持续时间 +2 秒","电磁锁定目标数 +1","攻击破韧目标时伤害 +30%","展开护航阵列时为烈隼号回能 5","穿甲标记持续时间 +2 秒","电磁锁定目标数 +1","护盾吸收伤害时为自身回能 5","破韧效率 +12%"]
const E6=["自身破韧时为光矛号回能 12","终结技额外为光矛号回能 25","光矛号可传导至第二个锁定目标","终结技按自身装甲的 25% 修复行星 X","自身破韧时为光矛号回能 12","终结技额外为光矛号回能 25","行星护盾耗尽时立刻回复 20 点护盾","终结技命中后使目标受到光束伤害 +15%"]
const SLOT=["机首","翼载","装甲","引擎","反应堆"]
const SET=["先锋","护航"]
const STAT={"hp":"耐久","atk":"火力","defense":"装甲","hp_pct":"耐久百分比","atk_pct":"火力百分比","defense_pct":"装甲百分比","spd":"机动","crit":"暴击率","cdmg":"暴击伤害","break_efficiency":"破韧效率","regen":"能量效率","element_fire":"热能伤害比例","element_lightning":"电磁伤害比例","element_light":"光束伤害比例","element_wind":"风压伤害比例"}
const MAIN_STATS=[
	["hp"],
	["atk"],
	["hp_pct","defense_pct","crit","cdmg"],
	["hp_pct","atk_pct","defense_pct","spd","break_efficiency"],
	["hp_pct","atk_pct","defense_pct","break_efficiency","regen","element_fire","element_lightning","element_light","element_wind"]
]
const BASE=[[52,20,22,100,0.10,0.50,0.06,1.0],[34,16,12,111,0.10,0.50,0.10,1.12],[35,27,10,96,0.22,0.65,0.08,1.0],[48,15,25,98,0.05,0.5,0.06,1.1],[58,24,26,91,0.16,0.58,0.10,0.95],[40,18,15,116,0.14,0.55,0.08,1.16],[54,18,23,97,0.08,0.54,0.09,1.08],[38,23,12,119,0.15,0.60,0.12,1.08]]
const PRIMARY=["fire","lightning","light","wind","fire","wind","light","lightning"]
const BASE_ELEMENTS=[{"fire":0.14},{"lightning":0.32},{"light":0.20},{"wind":0.10},{"fire":0.22},{"wind":0.16},{"light":0.12},{"lightning":0.22}]
const CHARACTER_LEVEL_CAP=80
const RELIC_CAP={3:9,4:12,5:15}
const RELIC_VALUE={"hp":6.0,"atk":4.0,"defense":4.0,"hp_pct":0.025,"atk_pct":0.025,"defense_pct":0.025,"crit":0.018,"cdmg":0.036,"spd":1.5,"break_efficiency":0.035,"regen":0.025,"element_fire":0.05,"element_lightning":0.05,"element_light":0.05,"element_wind":0.05}

static func defaults():
	var out=[]
	for i in COUNT:
		var set_id=1 if i in [3,5] else 0
		var relics=[]
		var talents={"basic":1,"enhanced":1,"passive":1,"ultimate":1}
		for slot in 5:
			var main=["hp","atk","hp_pct","spd","atk_pct"][slot]
			if set_id==1:main=["hp","defense","defense_pct","spd","regen"][slot]
			relics.append({"id":"starter_%d_%d"%[i,slot],"slot":slot,"set":set_id,"stars":4,"level":0,"main_stat":main})
		out.append({"schema":1,"level":1,"signature":false,"soul":0,"relics":relics,"infusion":"","element_mods":{},"talents":talents})
	return out

static func fresh_builds():
	var out=defaults()
	for i in COUNT:out[i].relics=[]
	return out

static func relic_level_cap(stars):
	return RELIC_CAP.get(int(stars),0)

static func relic_upgrade_cost(relic):
	var level=int(relic.get("level",0))
	return 100+level*50

static func new_relic(id,slot=-1,set_id=-1,stars=-1):
	var rng=RandomNumberGenerator.new()
	rng.randomize()
	if slot<0:slot=rng.randi_range(0,4)
	if set_id<0:set_id=rng.randi_range(0,1)
	if stars<0:
		var roll=rng.randf()
		stars=5 if roll<0.08 else (4 if roll<0.39 else 3)
	var choices=MAIN_STATS[slot]
	var main=choices[rng.randi_range(0,choices.size()-1)]
	return {"id":str(id),"slot":slot,"set":set_id,"stars":stars,"level":0,"main_stat":main}

static func migrate_relics(actor,old_gear):
	var out=[]
	for slot in 5:
		var set_id=1 if old_gear is Array and old_gear.size()>slot and int(old_gear[slot])==1 else 0
		var main=["hp","atk","hp_pct","spd","atk_pct"][slot]
		if set_id==1:main=["hp","defense","defense_pct","spd","regen"][slot]
		out.append({"id":"migrated_%d_%d"%[actor,slot],"slot":slot,"set":set_id,"stars":4,"level":0,"main_stat":main})
	return out

static func archetype(i):
	return ARCHETYPE[clampi(i,0,COUNT-1)]

static func sector(i):
	return FOCUS_SECTORS[clampi(i,0,COUNT-1)]

static func lane(i):return sector(i)

static func modules_for_sector(sector_index):
	var result=[]
	for i in COUNT:
		if sector(i)==sector_index:result.append(i)
	return result

static func modules_for_lane(lane_index):return modules_for_sector(lane_index)

static func stats(i,b):
	i=clampi(i,0,COUNT-1)
	var level=clampi(int(b.get("level",1)),1,CHARACTER_LEVEL_CAP)
	var growth=1.0+0.035*float(level-1)
	var s={"hp":float(BASE[i][0])*growth,"atk":float(BASE[i][1])*growth,"defense":float(BASE[i][2])*growth,"spd":float(BASE[i][3]),"crit":float(BASE[i][4]),"cdmg":float(BASE[i][5]),"break_efficiency":float(BASE[i][6]),"regen":float(BASE[i][7])}
	s.atk+=5 if b.get("signature",false) else 2
	var relics=b.get("relics",[])
	var set_counts=[0,0]
	var relic_element_ratios={}
	if relics is Array:
		for relic in relics:
			if not relic is Dictionary:continue
			var star=int(relic.get("stars",3))
			var rlevel=int(relic.get("level",0))
			var scale=(0.72+star*0.16)*(1.0+0.11*rlevel)
			var key=str(relic.get("main_stat","hp"))
			var amount=RELIC_VALUE.get(key,0.0)*scale
			if key.begins_with("element_"):
				var element=key.trim_prefix("element_")
				relic_element_ratios[element]=float(relic_element_ratios.get(element,0.0))+amount
			elif key in ["hp_pct","atk_pct","defense_pct"]:s[key.replace("_pct","")]*=1.0+amount
			elif s.has(key):s[key]+=amount
			var sid=int(relic.get("set",0))
			if sid>=0 and sid<2:set_counts[sid]+=1
	if set_counts[0]>=2:s.atk*=1.12
	if set_counts[0]>=4:s.cdmg+=0.25
	if set_counts[1]>=2:s.defense*=1.15
	if set_counts[1]>=4:s.regen+=0.16
	if int(b.get("soul",0))>=2:s.spd+=8
	if int(b.get("soul",0))>=3:s.atk*=1.15
	if int(b.get("soul",0))>=4:s.regen+=0.20
	if int(b.get("soul",0))>=5:s.defense*=1.2;s.break_efficiency+=0.30
	var talent=TalentTree.attribute_totals(i,b)
	s.atk*=1+talent.atk_pct
	s.hp*=1+talent.hp_pct
	s.defense*=1+talent.defense_pct
	s.spd+=talent.spd
	s.crit+=talent.crit
	s.cdmg+=talent.cdmg
	s.break_efficiency+=talent.break_efficiency
	s.regen+=talent.regen
	var skill_levels={}
	for action in TalentTree.ACTIONS[i]:skill_levels[action.id]=TalentTree.skill_rank(b,action.id)
	var ratios=BASE_ELEMENTS[i].duplicate(true)
	for element in relic_element_ratios:ratios[element]=float(ratios.get(element,0.0))+float(relic_element_ratios[element])
	var mods=b.get("element_mods",{})
	if mods is Dictionary:
		for element in mods:
			if element in Elements.ORDER:ratios[element]=maxf(0.0,float(ratios.get(element,0.0))+float(mods[element]))
	var infusion=str(b.get("infusion",""))
	if infusion in Elements.ORDER and infusion!=PRIMARY[i]:ratios[infusion]=float(ratios.get(infusion,0.0))+0.12
	var bonuses={}
	for element in Elements.ORDER:bonuses[element]=0.0
	if b.get("signature",false):bonuses[PRIMARY[i]]+=0.08
	if set_counts[0]>=2:bonuses[PRIMARY[i]]+=0.04
	if set_counts[0]>=4:bonuses[PRIMARY[i]]+=0.08
	var extra_bonus=b.get("element_bonus",{})
	if extra_bonus is Dictionary:
		for element in extra_bonus:
			if element in Elements.ORDER:bonuses[element]=float(bonuses[element])+float(extra_bonus[element])
	s["element_ratios"]=ratios
	s["element_bonus"]=bonuses
	s["skill_levels"]=skill_levels
	return s

static func next_infusion(i,current):
	return Elements.next_infusion(PRIMARY[i],current)

static func element_profile_text(s):
	var parts=["物理 100%"]
	for element in Elements.ORDER:
		var ratio=float(s.element_ratios.get(element,0.0))
		ratio*=1+float(s.element_bonus.get(element,0.0))
		if ratio>0.001:parts.append("%s %d%%"%[Elements.NAME[element],roundi(ratio*100)])
	return " + ".join(parts)

static func soul_lines(i):
	return [E1[i],"机动 +8","火力 +15%","能量效率 +20%","装甲 +20%，破韧效率 +30%",E6[i]]

static func number(k,v):
	return "%d%%"%roundi(v*100) if k in ["crit","cdmg","break_efficiency","regen"] or k.begins_with("element_") else str(roundi(v))

static func relic_main_value(relic):
	var key=str(relic.get("main_stat","hp"))
	var star=int(relic.get("stars",3))
	var level=int(relic.get("level",0))
	var scale=(0.72+star*0.16)*(1.0+0.11*level)
	var amount=RELIC_VALUE.get(key,0.0)*scale
	return number(key,amount)
