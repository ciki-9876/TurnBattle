extends RefCounted

const Kit=preload("res://squad.gd")
const Elements=preload("res://elements.gd")
const TalentTree=preload("res://talents.gd")
const MonsterData=preload("res://monster_data.gd")
const Space=preload("res://space_layout.gd")
const SECTOR_COUNT=Space.SECTOR_COUNT
const LANE_COUNT=SECTOR_COUNT
const ATTACK_RANGE=[610.0,620.0,640.0,560.0,615.0,620.0,600.0,630.0]
const BASIC_ATTACK_RANGE=275.0
const ACT_CD=[1.65,2.55,1.9,3.45,1.95,2.45,3.2,1.75]
const SECTOR_NAMES=["东向","东南向","西南向","西向","西北向","东北向"]
const LANE_NAMES=SECTOR_NAMES
const WAVE_TOTAL=[30,57,66]
const WAVE_COUNT=3
const WAVE_NAMES=["星尘漂流带","碎星风暴","恒星系边缘 · 寂潮收割者"]
var rng=RandomNumberGenerator.new()
var members=[]
var enemies=[]
var events=[]
var state="ready"
var wave=0
var max_waves=WAVE_COUNT
var mode="hunt"
var active_ids=[]
var intermission=0.0
var hp=0.0
var capacity=0.0
var fighter_defense=0.0
var fighter_hit=0.0
var shield=0.0
var spawned=0
var serial=0
var spawn_cd=0.0
var kills=0
var leaks=0
var totals=[]
var operation=0
var relic_drops=[]
var encountered=[false,false,false,false,false,false]
var patrol_lesson_rank=-1

func setup(loadouts,seed_value,armor_level=0,active_ship_ids=[],battle_mode="hunt",lesson_rank=-1):
	rng.seed=seed_value
	mode=str(battle_mode)
	patrol_lesson_rank=clampi(int(lesson_rank),0,2) if mode=="patrol" and int(lesson_rank)>=0 else -1
	max_waves=1 if mode in ["tutorial","patrol"] else WAVE_COUNT
	active_ids=active_ship_ids.duplicate() if active_ship_ids is Array and not active_ship_ids.is_empty() else Array(range(Kit.COUNT))
	active_ids=active_ids.filter(func(id):return int(id)>=0 and int(id)<Kit.COUNT)
	members.clear()
	capacity=0.0
	fighter_defense=0.0
	for i in Kit.COUNT:
		var build=loadouts[i] if loadouts.size()>i else Kit.defaults()[i]
		var s=Kit.stats(i,build)
		s.defense*=1.0+0.08*clampi(int(armor_level),0,3)
		var active=active_ids.has(i)
		if active:
			capacity+=s.hp
			fighter_defense+=s.defense
		members.append({"id":i,"active":active,"s":s,"build":build.duplicate(true),"cd":0.0,"energy":0.0,"slow":0.0,"slow_amount":0.0,"last":"待命","flash":0.0,"dealt":0.0,"ults":0,"basic_count":0,"enhanced_ready":false,"ult_requested":false})
		var sector=Kit.sector(i)
		var peers=active_ids.filter(func(j):return Kit.sector(j)==sector)
		members[i].origin=Space.berth(sector,peers.find(i),peers.size())
		members[i].heading=Space.direction(sector).angle()
		members[i].lock_id=-1
	hp=capacity
	fighter_hit=0.0
	shield=0
	kills=0
	serial=0
	wave=0
	advance()

func advance():
	wave+=1
	if wave>max_waves:
		state="won"
		return
	state="fight"
	fighter_hit=0.0
	spawned=0
	spawn_cd=0
	intermission=0.0
	leaks=0
	totals=[0,0,0.0,0.0,0]
	enemies.clear()
	events.clear()
	relic_drops.clear()
	encountered=[]
	for _index in MonsterData.DEFINITIONS.size():encountered.append(false)
	for i in Kit.COUNT:members[i].cd=i*0.12

func spawn(k,sector_override=-1,spawn_pos=Vector2(-1,-1)):
	serial+=1
	if k>=0 and k<encountered.size():encountered[k]=true
	var definition=MonsterData.definition(k)
	var mode_scale=0.62 if mode=="tutorial" else (0.78 if mode=="patrol" else 1.0)
	if mode=="patrol" and patrol_lesson_rank>=0:mode_scale=[0.62,0.68,0.73][patrol_lesson_rank]
	var h=roundi((float(definition.hp_base)+float(definition.hp_per_wave)*wave)*[1.0,1.22,1.45][operation]*mode_scale)
	var t=int(definition.toughness)
	var angle=rng.randf_range(0.0,TAU)
	if sector_override>=0:
		angle=Space.direction(sector_override).angle()+rng.randf_range(-PI/6.0+0.04,PI/6.0-0.04)
	var p=spawn_pos if spawn_pos.x>=0 else Space.spawn_position(angle,rng.randf_range(0.89,0.99))
	var cooldowns=[]
	for skill in definition.skills:
		if str(skill.get("kind","active"))=="passive":cooldowns.append(INF)
		else:cooldowns.append(rng.randf_range(1.0,maxf(1.0,float(skill.cooldown)*0.4)))
	var kind=str(definition.get("kind","ship"))
	var radial=Space.CENTER-p
	var tangent=Vector2(-radial.y,radial.x).normalized()
	var velocity=Vector2.ZERO
	if kind=="asteroid":velocity=tangent*rng.randf_range(3.0,9.0)+radial.normalized()*rng.randf_range(1.0,4.0)
	var attack_scale=0.55 if mode=="tutorial" else (0.78 if mode=="patrol" else 1.0)
	var speed_scale=0.72 if mode=="tutorial" else (0.86 if mode=="patrol" else 1.0)
	if mode=="patrol" and patrol_lesson_rank>=0:
		attack_scale=[0.38,0.50,0.62][patrol_lesson_rank]
		speed_scale=[0.62,0.71,0.79][patrol_lesson_rank]
	var enemy={"p":p,"sector":Space.sector_of(p),"k":k,"kind":kind,"name":definition.name,"id":serial,"hp":float(h),"max":h,"attack":float(definition.attack)*attack_scale,"speed":float(definition.speed)*speed_scale,"armor":float(definition.armor),"radius":float(definition.get("radius",20.0)),"gravity":float(definition.get("gravity",0.0)),"velocity":velocity,"t":t,"tmax":t,"break_resist":float(definition.break_resist),"resist":definition.resistances.duplicate(true),"passive":definition.passive.duplicate(true),"skills":definition.skills.duplicate(true),"skill_cds":cooldowns,"passive_death_triggered":false,"broken":0.0,"stun":0.0,"break_slow":0.0,"mark":0.0,"shred":0.0,"shred_power":0.0,"affinity":{},"exposed":0.0,"exposed_power":0.0,"ionized":0.0,"age":0.0,"bite":0.0,"hit":0.0}
	enemies.append(enemy)
	trigger_monster_passive(enemy,"on_summon")
	return enemy

func take_relic_drops():
	var result=relic_drops.duplicate(true)
	relic_drops.clear()
	return result

func drop_relic(e):
	if e.kind=="asteroid":return
	if e.k!=3 and rng.randf()>0.16:return
	var id="battle_%d_%d_%d_%d"%[operation,wave,e.id,rng.randi()]
	var relic=Kit.new_relic(id)
	relic_drops.append(relic)
	effect("relic_drop",0,e.p,"舰载挂载掉落  ★%d"%relic.stars)

func effect(kind,who,p,text="",origin=null,side="ally"):
	var lifetime=0.62
	if kind=="skill_name":lifetime=0.94
	elif kind=="damage_number":lifetime=0.72
	events.append({"k":kind,"i":who,"p":p,"src":origin,"text":text,"side":side,"life":lifetime,"max":lifetime})

func gain(i,n):
	if i<0 or i>=members.size() or not members[i].active:return
	members[i].energy=minf(100,members[i].energy+n*members[i].s.regen)

func resolve_damage(i,e,components,can_crit=true):
	var a=members[i]
	var critical=can_crit and rng.randf()<a.s.crit
	var defense=e.armor*(1-e.shred_power if e.shred>0 else 1.0)
	var total=0
	var parts=[]
	for component in components:
		var element=str(component.get("element",""))
		var resist=clampf(float(e.get("resist",{}).get(element,0.0)), -0.5, 0.8) if element!="" else 0.0
		var exposed=1+e.exposed_power if e.exposed>0 else 1.0
		var passive_factor=monster_passive_multiplier(e,"damage_taken_mult") if e.broken<=0 else 1.0
		var value=maxi(1,roundi(float(component.raw)*(1+a.s.cdmg if critical else 1.0)*100/(100+defense)*(1.25 if e.broken>0 else 1.0)*exposed*(1-resist)*passive_factor))
		total+=value
		parts.append({"element":element,"value":value})
	a.dealt+=minf(maxf(e.hp,0),total)
	e.hp-=total
	e.hit=0.17
	if e.hp>0:trigger_monster_passive(e,"on_hurt")
	return {"critical":critical,"total":total,"parts":parts}

func apply_damage(i,e,raw,can_crit=true,element="physical"):
	var result=resolve_damage(i,e,[{"raw":raw,"element":element}],can_crit)
	effect("damage_number",i,e.p,"-%d"%result.total,null,"ally")
	return result.total

func add_affinity(e,element,amount):
	if amount<=0:return
	var affinity=e.affinity
	if not affinity.has(element):affinity[element]={"meter":0.0,"life":0.0}
	var state=affinity[element]
	state.meter=minf(1.5,float(state.get("meter",0.0))+amount)
	state.life=5.0

func apply_element(i,e,element,ratio,can_react=true):
	if e.hp<=0:return false
	var amount=clampf(ratio*1.6,0.18,0.72)
	var other=""
	if can_react:
		for candidate in Elements.ORDER:
			if candidate==element or not e.affinity.has(candidate):continue
			if float(e.affinity[candidate].get("meter",0.0))>0.01:
				other=candidate
				break
	if other=="":
		add_affinity(e,element,amount)
		return false
	var prior=e.affinity[other]
	var consumed=minf(amount,minf(0.55,float(prior.meter)))
	prior.meter-=consumed
	if prior.meter<=0.01:e.affinity.erase(other)
	else:prior.life=5.0
	add_affinity(e,element,amount-consumed)
	resolve_reaction(i,e,other,element)
	return true

func reaction_damage(i,e,raw):
	if e.hp<=0:return 0
	var total=resolve_damage(i,e,[{"raw":raw,"element":""}],false).total
	effect("damage_number",i,e.p,"-%d"%total,null,"ally")
	return total

func nearest_enemy(source):
	var target=null
	var distance=INF
	for candidate in enemies:
		if candidate==source or candidate.hp<=0:continue
		var d=source.p.distance_squared_to(candidate.p)
		if d<distance:
			distance=d
			target=candidate
	return target if distance<=180*180 else null

func resolve_reaction(i,e,first,second):
	var reaction=Elements.reaction(first,second)
	if reaction.is_empty():return
	totals[4]+=1
	var power=members[i].s.atk
	var event_pos=e.p
	match reaction.kind:
		"burst":
			reaction_damage(i,e,power*0.55)
			e.exposed=maxf(e.exposed,1.5)
			e.exposed_power=maxf(e.exposed_power,0.12)
		"splash":
			var other=nearest_enemy(e)
			if other!=null:
				event_pos=other.p
				reaction_damage(i,other,power*0.38)
		"shred":
			e.shred=maxf(e.shred,2.0)
			e.shred_power=maxf(e.shred_power,0.16)
		"energy":
			gain(i,8)
			for j in active_ids:
				if j!=i:gain(j,2)
		"slow":
			e.ionized=maxf(e.ionized,1.2)
		"expose":
			e.exposed=maxf(e.exposed,2.4)
			e.exposed_power=maxf(e.exposed_power,0.14)
	effect("reaction",i,event_pos)

func skill_multiplier(i,skill,base,per_rank=0.05):
	var rank=int(members[i].s.skill_levels.get(skill,0))
	return base*(1+per_rank*rank)

func add_shield(i,scale):
	var before=shield
	var source=members[i]
	shield=minf(capacity*0.32,shield+source.s.defense*scale*(1.20 if source.build.signature else 1.0))
	var amount=shield-before
	totals[2]+=amount
	if amount>=0.5:
		effect("shield",i,Space.CENTER)
		effect("damage_number",i,Space.CENTER,"+%d"%roundi(amount),null,"ally")
	return amount

func repair_fighter(i,amount):
	if hp>=capacity:return 0.0
	var repaired=minf(maxf(0.0,amount),capacity-hp)
	hp+=repaired
	if repaired>=0.5:
		effect("heal",i,Space.CENTER)
		effect("damage_number",i,Space.CENTER,"+%d"%roundi(repaired),null,"ally")
	return repaired

func request_ultimate(i):
	if state!="fight" or i<0 or i>=members.size():return false
	var actor=members[i]
	if not actor.active or actor.energy<100 or actor.ult_requested:return false
	actor.ult_requested=true
	return true

func lanes_for(main_lane,path_type):
	if path_type=="all":return range(SECTOR_COUNT)
	if path_type=="split":
		return [main_lane,posmod(main_lane-1,SECTOR_COUNT),posmod(main_lane+1,SECTOR_COUNT)]
	return [main_lane]

func select_targets(actor,action_index,near,extra_per_lane=0):
	var action=TalentTree.ACTIONS[actor][action_index]
	var origin=members[actor].origin
	var eligible=[]
	var primary=null
	for e in near:
		if e.hp<=0 or origin.distance_squared_to(e.p)>ATTACK_RANGE[actor]*ATTACK_RANGE[actor]:continue
		eligible.append(e)
		if primary==null or (Kit.archetype(actor)==2 and e.max>primary.max):primary=e
	if primary==null:return []
	var main_sector=primary.sector
	var sectors=lanes_for(main_sector,str(action.path_type))
	if action.path_type=="all":sectors=[main_sector]+Array(range(SECTOR_COUNT)).filter(func(j):return j!=main_sector)
	var result=[]
	for sector in sectors:
		var sector_targets=[]
		if Kit.archetype(actor)==2 and sector==main_sector:
			sector_targets.append({"enemy":primary})
		else:
			for e in eligible:
				if e.sector!=sector:continue
				sector_targets.append({"enemy":e})
				if sector_targets.size()>=1+extra_per_lane:break
		var sector_scale=1.0 if sector==main_sector else (0.62 if action.path_type=="split" else 0.46)
		for entry in sector_targets:
			entry.scale=sector_scale
			result.append(entry)
	return result

func damage_fighter(e,raw,sector,skill_visual=false):
	var incoming_scale=1.0
	if mode=="tutorial":incoming_scale=0.62
	elif mode=="patrol":
		incoming_scale=0.78
		if patrol_lesson_rank>=0:incoming_scale=[0.38,0.50,0.62][patrol_lesson_rank]
	elif operation==0:incoming_scale=[0.72,0.86,0.94][clampi(wave-1,0,WAVE_COUNT-1)]
	var incoming=raw*incoming_scale*100/(100+fighter_defense)
	var absorbed=minf(shield,incoming)
	shield-=absorbed
	totals[3]+=absorbed
	hp=maxf(0.0,hp-incoming+absorbed)
	fighter_hit=0.32
	var actual=roundi(incoming-absorbed)
	effect("fighter_hit",sector,Space.surface_point(sector),"",null if skill_visual else e.p,"enemy")
	if actual>0:effect("damage_number",sector,Space.surface_point(sector),"-%d"%actual,e.p,"enemy")
	if hp<=0:state="lost"
	return incoming-absorbed

func monster_lanes(main_lane,skill):
	var path_type=str(skill.get("path_type","single"))
	if path_type=="all":return range(SECTOR_COUNT)
	if path_type=="split":
		return [posmod(main_lane-1,SECTOR_COUNT),main_lane,posmod(main_lane+1,SECTOR_COUNT)]
	if path_type=="bounce":
		var bounced=[]
		for _hit in maxi(1,int(skill.get("bounce_count",1))):bounced.append(rng.randi_range(0,SECTOR_COUNT-1))
		return bounced
	return [main_lane]

func monster_passives(e):
	var result=[]
	var primary=e.get("passive",{})
	if primary is Dictionary and not primary.is_empty():result.append(primary)
	for skill in e.get("skills",[]):
		if str(skill.get("kind","active"))=="passive":result.append(skill)
	return result

func monster_passive_multiplier(e,key):
	var value=1.0
	for passive in monster_passives(e):
		if str(passive.get("trigger","always")) in ["always",""]:value*=float(passive.get(key,1.0))
	return value

func apply_monster_effect(e,skill,lane,effect_data):
	if state=="lost":return
	var kind=str(effect_data.get("type",""))
	match kind:
		"damage":
			var raw=float(e.attack)*float(effect_data.get("multiplier",1.0))
			damage_fighter(e,raw,lane,true)
		"slow":
			for module in Kit.modules_for_sector(lane):
				if not active_ids.has(module):continue
				members[module].slow=maxf(members[module].slow,float(effect_data.get("duration",1.0)))
				members[module].slow_amount=maxf(members[module].slow_amount,float(effect_data.get("amount",0.2)))
		"energy_drain":
			var focused=Kit.modules_for_sector(lane).filter(func(module):return active_ids.has(module))
			if not focused.is_empty():
				var drained=focused[0]
				for module in focused:
					if members[module].energy<members[drained].energy:drained=module
				var amount=minf(members[drained].energy,float(effect_data.get("amount",0.0)))
				members[drained].energy-=amount
		"spawn":
			spawn(int(effect_data.get("monster_id",2)),lane)
			trigger_monster_passive(e,"on_summon")

func cast_monster_skill(e,skill,index):
	if state!="fight" or e.hp<=0:return
	e.skill_cds[index]=float(skill.cooldown)
	effect("skill_name",e.sector,e.p,str(skill.get("name","")),null,"enemy")
	var lanes=monster_lanes(e.sector,skill)
	for lane in lanes:
		for effect_data in skill.get("effects",[]):apply_monster_effect(e,skill,lane,effect_data)
		effect("monster_skill",lane,Space.surface_point(lane),skill.id,e.p,"enemy")
		if state=="lost":return
	trigger_monster_passive(e,"on_skill")

func trigger_monster_passive(e,trigger):
	if trigger=="on_death":
		if e.passive_death_triggered:return
		e.passive_death_triggered=true
	for passive in monster_passives(e):
		if str(passive.get("trigger",""))!=trigger:continue
		if passive.has("heal_on_summon"):
			var healed=minf(float(passive.heal_on_summon),e.max-e.hp)
			e.hp+=healed
			if healed>0:
				effect("monster_passive",e.sector,e.p)
				effect("damage_number",e.sector,e.p,"+%d"%roundi(healed),null,"enemy")
			continue
		for lane in monster_lanes(e.sector,passive):
			for effect_data in passive.get("effects",[]):apply_monster_effect(e,passive,lane,effect_data)
			effect("monster_passive",lane,e.p)
			if state=="lost":return

func run_monster_skills(e,dt):
	for index in e.skills.size():
		var skill=e.skills[index]
		if str(skill.get("kind","active"))=="passive":continue
		e.skill_cds[index]=maxf(0.0,float(e.skill_cds[index])-dt)
		if e.stun>0 or e.hp<=0:continue
		if e.skill_cds[index]<=0 and e.p.distance_to(Space.CENTER)<=float(skill.get("range",0.0))*1.2+40.0:
			cast_monster_skill(e,skill,index)
			return

func hit(i,e,mult,cut,kind,origin=null):
	if e.hp<=0:return
	var a=members[i]
	var archetype=Kit.archetype(i)
	if archetype==2 and e.mark>0:mult*=1+0.10+0.02*int(a.s.skill_levels.get("passive",0))
	var power=a.s.atk
	var raw=power*mult
	var components=[{"raw":raw,"element":"physical"}]
	for element in Elements.ORDER:
		var ratio=float(a.s.element_ratios.get(element,0.0))
		if ratio<=0:continue
		components.append({"raw":raw*ratio*(1+float(a.s.element_bonus.get(element,0.0))),"element":element})
	var result=resolve_damage(i,e,components)
	effect(kind,i,e.p,"",origin)
	effect("damage_number",i,e.p,"-%d"%result.total,origin,"ally")
	var reacted=false
	for element in Elements.ORDER:
		var ratio=float(a.s.element_ratios.get(element,0.0))
		if ratio<=0:continue
		if apply_element(i,e,element,ratio,not reacted):reacted=true
	if archetype==0 and e.hp>0 and e.shred>0:cut+=0.5+0.25*int(a.s.skill_levels.get("passive",0))
	if archetype==1 and e.mark>0:gain(i,2+int(a.s.skill_levels.get("passive",0)))
	if e.broken<=0 and cut>0 and e.hp>0:
		var break_factor=(1.0+a.s.break_efficiency)*(1.0-float(e.break_resist))
		e.t-=cut*break_factor
		if e.t<=0:
			apply_damage(i,e,power*0.40,false)
			e.broken=2.8
			if e.break_resist<0.35:
				e.stun=1.8*(1.0-float(e.break_resist)*0.55)
				e.break_slow=0.0
			else:
				e.stun=0.0
				e.break_slow=2.0+float(e.break_resist)
			totals[0]+=1
			effect("break",i,e.p)
			if archetype==0 and a.build.soul>=6:gain(2,12)

func act(i,near):
	var a=members[i]
	var b=a.build
	var ult=a.ult_requested and a.energy>=100
	var enhanced=not ult and a.enhanced_ready
	var action_index=3 if ult else (1 if enhanced else 0)
	var archetype=Kit.archetype(i)
	var candidates=select_targets(i,action_index,near,1 if archetype==1 and b.soul>=1 else 0)
	if candidates.is_empty():return false
	if ult:
		a.energy=0
		a.ults+=1
		a.ult_requested=false
	elif enhanced:
		a.enhanced_ready=false
	var target_entry=candidates[0]
	var target=target_entry.enemy
	a.lock_id=target.id
	a.heading=(target.p-a.origin).angle()
	var skill=TalentTree.ACTIONS[i][action_index].id
	var title=TalentTree.ACTIONS[i][action_index].name
	match archetype:
		0:
			for entry in candidates:
				var e=entry.enemy
				e.shred=4+(2 if b.soul>=1 else 0)
				e.shred_power=0.36 if b.signature else 0.20
				if not ult:
					var recoil=12 if e.k==3 else 22
					e.p+=(e.p-Space.CENTER).normalized()*recoil
				var mult=1.65 if ult else (1.22 if enhanced else 0.88)
				var cut=3 if ult else (2.5 if enhanced else 2)
				hit(i,e,skill_multiplier(i,skill,mult,0.07 if enhanced else 0.04)*entry.scale,cut*entry.scale,"shotgun_ult" if ult else ("shotgun_enhanced" if enhanced else "shotgun"))
		1:
			for entry in candidates:
				var e=entry.enemy
				e.mark=5.5+(2 if b.signature else 0)+(1 if enhanced or ult else 0)
				var mult=1.25 if ult else (0.82 if enhanced else 0.40)
				hit(i,e,skill_multiplier(i,skill,mult,0.08 if enhanced else 0.04)*entry.scale,(1 if enhanced or ult else 0)*entry.scale,"arc_ult" if ult else ("arc_enhanced" if enhanced else "arc"))
			if ult and b.soul>=6:gain(2,25)
		2:
			var mult=3.5 if ult else (1.95 if enhanced else 1.40)
			if target.mark>0 and b.signature:mult*=1.22
			if target.broken>0 and b.soul>=1:mult*=1.3
			mult=skill_multiplier(i,skill,mult,0.08 if enhanced or ult else 0.04)
			hit(i,target,mult*target_entry.scale,(2 if ult else 1)*target_entry.scale,"laser_ult" if ult else ("laser_enhanced" if enhanced else "laser"))
			if target.mark>0:
				var chain=0
				for entry in candidates:
					var e=entry.enemy
					if e==target or e.mark<=0:continue
					hit(i,e,mult*entry.scale*(0.55 if not enhanced else 0.68),0,"prism_chain" if enhanced else "chain",target.p)
					totals[1]+=1
					chain+=1
					if chain>=(2 if ult or enhanced or b.soul>=6 else 1):break
		3:
			add_shield(i,0.90 if ult else (0.52 if enhanced else 0.25))
			repair_fighter(i,1.5+float(a.s.skill_levels.get("passive",0)))
			gain(2,14 if ult else 5)
			if b.soul>=1:gain(0,5)
			if ult:
				for j in [0,1]:gain(j,12)
				repair_fighter(i,capacity*0.08)
				if b.soul>=6:repair_fighter(i,0.25*a.s.defense)
			for entry in candidates:
				hit(i,entry.enemy,skill_multiplier(i,skill,1.45 if ult else (0.92 if enhanced else 0.55),0.08 if enhanced or ult else 0.04)*entry.scale,0,"engineer_ult" if ult else ("engineer_enhanced" if enhanced else "engineer"))
	a.last=("终结技 · " if ult else ("强化 · " if enhanced else ""))+title
	a.flash=1.0
	if ult or enhanced:effect("skill_name",i,a.origin,title,null,"ally")
	if not ult:
		gain(i,22)
		if not enhanced:
			a.basic_count+=1
			if a.basic_count>=3:
				a.basic_count=0
				a.enhanced_ready=true
	return true

func step(dt):
	if state=="intermission":
		intermission-=dt
		if intermission<=0:advance()
		return
	if state!="fight":return
	fighter_hit=maxf(0.0,fighter_hit-dt)
	spawn_cd-=dt
	if spawned<wave_total() and spawn_cd<=0:
		var k=0
		if mode=="patrol":
			if spawned%4==1:k=1
			if spawned%7==4:k=4
		elif mode=="hunt":
			if spawned%4==1:k=1
			if wave>=2 and spawned%4==2:k=2
			if wave>=2 and spawned%5==3:k=1
			if spawned%7==4:k=4
			if wave>=2 and spawned%11==7:k=5
			if wave==max_waves and spawned==5:k=3
		var spawn_sector=-1
		if mode in ["tutorial","patrol"] and not active_ids.is_empty():
			var covered=[]
			for ship_id in active_ids:
				var sector=Kit.sector(int(ship_id))
				if not covered.has(sector):covered.append(sector)
			if not covered.is_empty():spawn_sector=covered[rng.randi_range(0,covered.size()-1)]
		spawn(k,spawn_sector)
		spawned+=1
		var base_spawn=[1.55,0.98,0.88][wave-1] if mode=="hunt" else (1.55 if mode=="tutorial" else 1.45)
		if mode=="patrol" and patrol_lesson_rank>=0:base_spawn=[2.15,1.85,1.60][patrol_lesson_rank]
		spawn_cd=(base_spawn+rng.randf_range(-0.16,0.16))*[1.0,0.92,0.84][operation]
	for e in enemies.duplicate():
		if e.hp<=0:continue
		e.age+=dt
		e.hit-=dt
		e.bite=maxf(0.0,e.bite-dt)
		e.stun=maxf(0,e.stun-dt)
		e.break_slow=maxf(0,e.break_slow-dt)
		e.mark-=dt
		e.shred-=dt
		e.exposed=maxf(0,e.exposed-dt)
		e.ionized=maxf(0,e.ionized-dt)
		for element in e.affinity.keys().duplicate():
			var affinity_state=e.affinity[element]
			affinity_state.life-=dt
			if affinity_state.life<=0:e.affinity.erase(element)
		if e.broken>0:
			e.broken-=dt
			if e.broken<=0:e.t=e.tmax
		if e.stun<=0:
			var speed_factor=0.48 if e.ionized>0 else 1.0
			if e.break_slow>0:speed_factor*=0.48
			var to_planet=Space.CENTER-e.p
			var distance=to_planet.length()
			var contact=Space.CONTACT_RADIUS+float(e.radius)
			if distance>contact:
				var direction=to_planet/distance
				if e.kind=="asteroid":
					var gravity=float(e.gravity)*pow(Space.PLANET_RADIUS/maxf(distance,Space.PLANET_RADIUS),2.0)
					e.velocity+=direction*gravity*dt
					e.velocity=e.velocity.limit_length(float(e.speed)*speed_factor)
					e.p+=e.velocity*dt
				else:
					var passive_speed=monster_passive_multiplier(e,"move_speed_mult")
					e.velocity=direction*float(e.speed)*passive_speed*speed_factor
					e.p+=e.velocity*dt
				var after_move=e.p.distance_to(Space.CENTER)
				if after_move<contact:e.p=Space.CENTER+(e.p-Space.CENTER).normalized()*contact
				e.sector=Space.sector_of(e.p)
		if e.kind=="ship" and e.p.distance_to(Space.CENTER)<=BASIC_ATTACK_RANGE and e.bite<=0:
			trigger_monster_passive(e,"on_attack")
			damage_fighter(e,e.attack,e.sector)
			e.bite=1.7 if e.k==3 else 2.5
			if state=="lost":return
		run_monster_skills(e,dt)
		if state=="lost":return
	var near=enemies.duplicate()
	near.sort_custom(func(x,y):return x.p.distance_squared_to(Space.CENTER)<y.p.distance_squared_to(Space.CENTER))
	for i in [1,0,3,2,5,4,6,7]:
		if not active_ids.has(i):continue
		var a=members[i]
		a.flash=maxf(0,a.flash-dt*2)
		a.slow=maxf(0,a.slow-dt)
		if a.slow<=0:a.slow_amount=0.0
		a.cd-=dt*(1.0-clampf(a.slow_amount,0.0,0.85) if a.slow>0 else 1.0)
		for e in near:
			if e.id==a.lock_id and e.hp>0:
				a.heading=(e.p-a.origin).angle()
				break
		var manual=a.ult_requested and a.energy>=100
		if (a.cd<=0 or manual) and act(i,near):
			if not manual:a.cd=ACT_CD[i]*100/a.s.spd
	for e in enemies.duplicate():
		if e.hp<=0:
			trigger_monster_passive(e,"on_death")
			if hp<=0:state="lost";return
			kills+=1
			if e.kind=="asteroid":effect("rock_shatter",e.sector,e.p,"天体碎裂")
			else:drop_relic(e)
			enemies.erase(e)
		elif e.stun<=0 and e.p.distance_to(Space.CENTER)<=Space.CONTACT_RADIUS+float(e.radius):
			if e.kind=="asteroid":
				damage_fighter(e,e.attack,e.sector)
				effect("rock_shatter",e.sector,e.p,"陨石撞击碎裂")
				leaks+=1
				enemies.erase(e)
				if hp<=0:return
				continue
			if e.bite>0:continue
			trigger_monster_passive(e,"on_attack")
			damage_fighter(e,e.attack,e.sector)
			leaks+=1
			if e.k==3:e.bite=2.0
			else:enemies.erase(e)
			if hp<=0:state="lost";return
	for f in events.duplicate():
		f.life-=dt
		if f.life<=0:events.erase(f)
	if enemies.is_empty() and spawned>=wave_total():
		if wave>=max_waves:state="won"
		else:
			state="intermission"
			intermission=3.0

func wave_total():
	if mode=="tutorial":return 5
	if mode=="patrol":return [5,7,9][patrol_lesson_rank] if patrol_lesson_rank>=0 else [12,16,20][clampi(operation,0,2)]
	return WAVE_TOTAL[wave-1]
