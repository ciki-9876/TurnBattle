extends "res://illustration.gd"

const Core=preload("res://battle.gd")
const Elements=preload("res://elements.gd")
const TalentTree=preload("res://talents.gd")
const Icons=preload("res://stat_icons.gd")
var sim=Core.new()
var builds=Kit.defaults()
var owned_ship_ids=Array(range(Kit.COUNT))
var formation_ids=Array(range(Kit.FORMATION_LIMIT))
var battle_mode="hunt"
var panel=false
var panel_page="attributes"
var selected=0
var selected_talent="basic"
var selected_relic_slot=0
var selected_bag_relic=""
var relic_bag_offset=0
var rate=1
var freeze=false
var muted=false
var build_save_path="user://formation-v2.cfg"
var sounds=[]
var players=[]
var cursor=0
var message=""
var pause_menu=false
var ult_shots=[]
var command_hint=""
var hint_left=0.0
var finisher_audio=AudioStreamPlayer.new()

func _ready():
	art_init()
	var cfg=ConfigFile.new()
	if cfg.load(build_save_path)==OK:
		var saved=[]
		for i in Kit.COUNT:saved.append(cfg.get_value("formation",str(i),{}))
		builds=normalize_builds(saved)
	for i in Kit.COUNT:
		var a=AudioStreamPlayer.new()
		add_child(a)
		players.append(a)
		var w=AudioStreamWAV.new()
		var data=PackedByteArray()
		for j in 2300:
			var t=j/2300.0
			data.append(roundi(30*pow(1-t,2)*sin(j*[0.061,0.15,0.19,0.10,0.073,0.17,0.12,0.083][i]*(1-0.35*t))) & 255)
		w.format=AudioStreamWAV.FORMAT_8_BITS
		w.mix_rate=22050
		w.data=data
		sounds.append(w)
	add_child(finisher_audio)
	var cue=AudioStreamWAV.new()
	var samples=PackedByteArray()
	for j in 13230:
		var t=j/22050.0
		var charge=sin(TAU*(240*t+1650*t*t))*clampf(1-absf(t-.075)/.075,0,1)
		var s=maxf(0,t-.14)
		var hit_sound=(sin(TAU*(67*s+1.3*(1-exp(-24*s))))+.35*sin(TAU*201*s))*minf(1,s*180)*exp(-8*s)
		samples.append(roundi(42*charge+60*hit_sound)&255)
	cue.format=AudioStreamWAV.FORMAT_8_BITS
	cue.mix_rate=22050
	cue.data=samples
	finisher_audio.stream=cue

func normalize_builds(source):
	var out=Kit.defaults()
	if not source is Array:return out
	for i in mini(Kit.COUNT,source.size()):
		var b=source[i]
		if not b is Dictionary:continue
		if int(b.get("schema",0))>=1:
			if typeof(b.get("level"))==TYPE_INT:out[i].level=clampi(b.level,1,Kit.CHARACTER_LEVEL_CAP)
			if typeof(b.get("signature"))==TYPE_BOOL:out[i].signature=b.signature
			if typeof(b.get("soul"))==TYPE_INT:out[i].soul=clampi(b.soul,0,6)
		if typeof(b.get("infusion"))==TYPE_STRING:out[i].infusion=b.infusion
		var em=b.get("element_mods",{})
		if em is Dictionary:out[i].element_mods=em.duplicate(true)
		var tr=b.get("talents",{})
		if tr is Dictionary:
			for node_id in tr:out[i].talents[node_id]=tr[node_id]
		for action in TalentTree.ACTIONS[i]:out[i].talents[action.id]=maxi(1,int(out[i].talents.get(action.id,1)))
		var relics=b.get("relics",[])
		if relics is Array and relics.size()<=5:out[i].relics=relics.duplicate(true)
		else:
			var old_gear=b.get("gear",[])
			if old_gear is Array and old_gear.size()==5:out[i].relics=Kit.migrate_relics(i,old_gear)
		out[i].schema=1
	return out

func save_builds():
	var cfg=ConfigFile.new()
	for i in Kit.COUNT:cfg.set_value("formation",str(i),builds[i])
	message="已保存至本机" if cfg.save(build_save_path)==OK else "本次已应用，保存失败"

func save_progress():save_builds()
func active_ship_ids():return formation_ids.duplicate()
func ship_is_owned(ship_id):return owned_ship_ids.has(int(ship_id))
func material_count(_id):return 0
func spend_material(_id,_amount):return false
func bag_relics():return []
func equip_bag_relic(_id,_slot):return false
func route_wish(_pool):pass

func level_character():
	var build=builds[selected]
	var next=mini(Kit.CHARACTER_LEVEL_CAP,int(build.get("level",1))+10)
	if next<=int(build.get("level",1)):message="战舰已达到等级上限";return
	var cost=(next-int(build.get("level",1)))*100
	if not terminal():message="航行中无法升级战舰";return
	if not spend_material("character_exp",cost):message="舰队经验材料不足";return
	build.level=next
	save_progress()
	message="%s 升至 %d 级"%[Kit.NAMES[selected],next]

func upgrade_talent(node_id):
	var cost=TalentTree.upgrade_cost(selected,builds[selected],node_id)
	if not terminal():message="行动中无法强化战术树";return
	if not TalentTree.can_upgrade(selected,builds[selected],node_id):message="节点尚未解锁或已达到等级上限";return
	if not spend_material("talent_manual",cost):message="战术数据不足";return
	TalentTree.upgrade(builds[selected],node_id)
	save_progress()
	message="战术节点强化完成"

func upgrade_equipped_relic():
	if not terminal():message="航行中无法强化挂载";return
	for relic in builds[selected].relics:
		if int(relic.get("slot",-1))!=selected_relic_slot:continue
		var cap=Kit.relic_level_cap(relic.get("stars",3))
		if int(relic.get("level",0))>=cap:message="该挂载已达到星级上限";return
		var cost=Kit.relic_upgrade_cost(relic)
		if not spend_material("relic_exp",cost):message="挂载合金不足";return
		relic.level=int(relic.get("level",0))+1
		save_progress()
		message="挂载强化至 +%d"%relic.level
		return

func current_equipped_relic():
	for relic in builds[selected].relics:
		if int(relic.get("slot",-1))==selected_relic_slot:return relic
	return {}

func begin(armor_level=0):
	ult_shots.clear()
	hint_left=0
	var lesson_rank=int(call("patrol_lesson_rank")) if has_method("patrol_lesson_rank") else -1
	sim.setup(builds,randi(),armor_level,active_ship_ids(),battle_mode,lesson_rank)
	rate=1
	freeze=false
	panel=false
	pause_menu=false

func _process(dt):
	clock+=dt
	if not panel and not freeze:
		hint_left=maxf(0,hint_left-dt)
		for cue in ult_shots:cue.age+=dt
		ult_shots=ult_shots.filter(func(cue):return cue.age<1.1)
	if sim.state in ["fight","intermission"] and not panel and not freeze:
		var old=[]
		var casts=[]
		for a in sim.members:old.append(a.flash)
		for a in sim.members:casts.append(a.ults)
		var slow_mo=not ult_shots.is_empty() and ult_shots.back().age<0.22
		for j in rate:sim.step(minf(dt,0.065)*(0.35 if slow_mo else 1.0))
		for i in sim.active_ids:
			var actor=sim.members[i]
			if actor.ults<=casts[i]:continue
			ult_shots.append({"i":i,"age":0.0,"facing":actor.heading,"origin":actor.origin})
			hint_left=0
			if not muted:
				finisher_audio.volume_db=players[0].volume_db
				finisher_audio.pitch_scale=0.94+i*.025
				finisher_audio.play()
		if not muted:
			for i in Kit.COUNT:
				if sim.members[i].flash>old[i]:
					players[cursor].stream=sounds[i]
					players[cursor].play()
				cursor=(cursor+1)%Kit.COUNT
	queue_redraw()

func terminal():return sim.state in ["ready","won","lost"]
func box(x,y,w,h):return Rect2(x,y,w,h)
func onboarding_combat():return has_method("onboarding_step") and str(call("onboarding_step"))!="complete"

func hud_card_width():
	if onboarding_combat():return minf(360.0,(1164.0-10.0*maxi(0,sim.active_ids.size()-1))/maxi(1,sim.active_ids.size()))
	return 184.0

func hud_card_x(slot):
	if onboarding_combat():
		var width=hud_card_width()
		var first_x=(1200.0-(width*sim.active_ids.size()+10.0*maxi(0,sim.active_ids.size()-1)))*0.5
		return roundf(first_x+slot*(width+10.0))
	return 18+slot*194

func guided_ultimate_slots():
	var ready=[]
	for slot in sim.active_ids.size():
		var id=int(sim.active_ids[slot])
		var actor=sim.members[id]
		if actor.energy>=100 and not actor.ult_requested:
			ready.append(slot)
			if onboarding_combat() and ready.size()>=2:break
	return ready

func energy_button(slot):
	if onboarding_combat():return box(hud_card_x(slot)+hud_card_width()-63,588,58,58)
	return box(18+slot*194+119,587,57,58)
func speed_button():return box(1081,18,46,40)
func pause_button():return box(1135,18,46,40)
func btn(r,text,bright=false):
	var hover=r.has_point(get_local_mouse_position())
	var c=(Color("#ffe1a2") if hover else Color("#efbe72")) if bright else (Color("#304756") if hover else Color("#203342"))
	var end=r.end
	draw_rect(Rect2(r.position+Vector2(0,3),r.size),Color("#09131c",0.55))
	poly([r.position,Vector2(end.x-9,r.position.y),Vector2(end.x,r.position.y+9),end,Vector2(r.position.x,end.y)],c)
	line(r.position,Vector2(end.x-10,r.position.y),CREAM if bright else Color("#557383"))
	rect(r.position.x,r.position.y+4,3,r.size.y-8,Color("#aa733c") if bright else MINT)
	label(r.position.x+11,r.position.y+r.size.y*0.66,text,16,INK if bright else CREAM,true)

func _unhandled_input(ev):
	var key=ev.keycode if ev is InputEventKey and ev.pressed and not ev.echo else 0
	var click=ev is InputEventMouseButton and ev.pressed and ev.button_index==MOUSE_BUTTON_LEFT
	var p=get_local_mouse_position()
	if panel:
		if key==KEY_C or key==KEY_ESCAPE or (click and box(1012,34,150,42).has_point(p)):
			panel=false
			return
		for tab in 5:
			if click and box(244+tab*181,84,174,40).has_point(p):
				panel_page=["attributes","relics","talents","weapon","eidolon"][tab]
				return
		if panel_page=="talents":
			for i in Kit.COUNT:
				if not ship_is_owned(i):continue
				if click and box(35+i*137,136,130,39).has_point(p):selected=i;selected_talent="basic";return
			if click:
				if box(897,621,247,40).has_point(p) and terminal():
					TalentTree.reset(builds[selected]);save_progress();message="战术树已重置"
					return
				if box(897,562,247,46).has_point(p):upgrade_talent(selected_talent);return
				var node_id=talent_node_at(p)
				if node_id!="":selected_talent=node_id
			return
		for i in Kit.COUNT:
			if not ship_is_owned(i):continue
			if key==KEY_1+i or (click and box(36,126+i*66,195,54).has_point(p)):selected=i;selected_bag_relic="";return
		if not click:return
		if panel_page=="attributes":
			if box(250,585,300,52).has_point(p):level_character();return
			if box(706,493,424,38).has_point(p) and terminal():
				builds[selected].infusion=Kit.next_infusion(selected,builds[selected].infusion)
				save_progress()
		elif panel_page=="relics":
			for slot in 5:
				if box(249,169+slot*91,390,76).has_point(p):selected_relic_slot=slot;selected_bag_relic="";return
			var available_relics=bag_relics()
			if box(656,550,70,34).has_point(p):relic_bag_offset=maxi(0,relic_bag_offset-7);selected_bag_relic="";return
			if box(1076,550,70,34).has_point(p):
				var max_offset=floori(float(maxi(0,available_relics.size()-1))/7.0)*7
				relic_bag_offset=mini(max_offset,relic_bag_offset+7);selected_bag_relic="";return
			var start=mini(relic_bag_offset,maxi(0,available_relics.size()-1))
			for row in mini(7,maxi(0,available_relics.size()-start)):
				if box(656,201+row*48,490,42).has_point(p):selected_bag_relic=str(available_relics[start+row].get("id",""));return
			if box(655,594,224,47).has_point(p):upgrade_equipped_relic();return
			if box(897,594,249,47).has_point(p) and selected_bag_relic!="" and terminal():
				if equip_bag_relic(selected_bag_relic,selected_relic_slot):selected_bag_relic="";save_progress();message="挂载已装配"
				else:message="该挂载无法装配"
		elif panel_page=="weapon":
			if box(825,463,306,52).has_point(p):route_wish("weapon")
		elif panel_page=="eidolon":
			if box(825,600,306,52).has_point(p):route_wish("character")
		return
	if pause_menu:
		if key in [KEY_ESCAPE,KEY_SPACE] or (click and box(420,328,360,48).has_point(p)):
			pause_menu=false;freeze=false;return
		if key==KEY_M or (click and box(420,384,360,48).has_point(p)):
			muted=not muted;return
		if click and box(420,440,360,48).has_point(p):
			rate=3-rate;return
		if click and box(420,496,360,48).has_point(p):
			exit_to_voyage_hub();return
		return
	if not onboarding_combat() and (key==KEY_F or (click and speed_button().has_point(p))):
		rate=3-rate;return
	if key in [KEY_ESCAPE,KEY_SPACE] or (click and pause_button().has_point(p)):
		if sim.state in ["fight","intermission"]:
			pause_menu=true;freeze=true
		return
	if sim.state=="fight" and (click or key in [KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6]):
		for slot in sim.active_ids.size():
			var x=hud_card_x(slot)
			if key==KEY_1+slot or (click and box(x,587,hud_card_width(),158).has_point(p)):
				var i=sim.active_ids[slot]
				var actor=sim.members[i]
				var notice="等待射程内目标"
				if actor.ult_requested:notice="已排队，等待目标"
				elif actor.energy<100:notice="能量未满  %d / 100"%floori(actor.energy)
				elif onboarding_combat() and not guided_ultimate_slots().has(slot):notice="请先释放已点亮的战舰"
				elif sim.request_ultimate(i):notice="指令确认 · 待锁敌"
				command_hint=Kit.NAMES[i].split(" · ")[0]+"   /   "+notice
				hint_left=1.15
				return
	if terminal() and ult_shots.is_empty():
		if key==KEY_ENTER or (click and box(674,95,150,38).has_point(p)):begin()

func exit_to_voyage_hub():
	pass

func _draw():
	rect(0,0,1200,760,DARK)
	if panel:
		build_page()
		return
	label(28,53,"行星 X",30,CREAM,true)
	label(219,51,"DEEP SPACE   /   自动航行",16,GOLD)
	label(856,48,"目标星系   /   %02d"%[sim.operation+1],16,PAPER)
	draw_combat_controls()
	stage()
	world_zoom=0.70
	draw_set_transform(Space.CENTER*(1.0-world_zoom),0,Vector2.ONE*world_zoom)
	orbit_guides()
	var module_activity=[]
	for i in Kit.COUNT:
		module_activity.append(sim.members[i].flash if sim.members.size()==Kit.COUNT else 0.0)
	fleet_with_modules(active_ship_ids(),module_activity,sim.fighter_hit if sim.wave>0 else 0.0,0.43,sim.members)
	if terminal() and ult_shots.is_empty():
		pass
	else:
		for e in sim.enemies:
			var p=pt(e.p)
			thought(p,e.k,e.age,e.hit,e.id)
			draw_enemy_status(e,p)
			rect(p.x-25,p.y+28,50,5,INK)
			rect(p.x-25,p.y+28,50*clampf(e.hp/e.max,0,1),5,RED)
			rect(p.x-25,p.y+35,50*clampf(float(e.t)/e.tmax,0,1),3,CREAM)
		for f in sim.events:draw_fx(f)
	world_zoom=1.0
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	if terminal() and ult_shots.is_empty():
		var terminal_title={"ready":"航行舰队待命","won":"星系航段完成","lost":"行星 X 航行受阻"}[sim.state]
		label(426,116,terminal_title,21,CREAM,true)
		btn(box(674,95,150,38),"开始航段   ENTER" if sim.state=="ready" else "重新部署",true)
	else:
		label(28,109,"WAVE  %02d / %02d"%[sim.wave,sim.max_waves],15,GOLD,true)
		label(166,109,"旗舰接触" if sim.wave==sim.max_waves and sim.mode=="hunt" else ("新手试炼" if sim.mode=="tutorial" else ("养成巡航" if sim.mode=="patrol" else "威胁波次")),14,PAPER)
		if sim.state=="intermission":
			label(1122,109,"%02d"%ceili(sim.intermission),16,GOLD,true)
	bottom_hud()
	if sim.operation==0 and sim.wave==1 and sim.state in ["fight","intermission"]:
		draw_combat_hint()
	draw_cast_feedback()
	if pause_menu:draw_pause_menu()

func draw_cast_feedback():
	if hint_left>0:label(34,507,command_hint,18,Color(GOLD,minf(1,hint_left*4)),true)
	for cue in ult_shots:
		var t=cue.age/1.1
		var origin=Space.CENTER+(cue.origin-Space.CENTER)*.70
		var axis=Vector2.from_angle(cue.facing)
		var tint=Ordnance.TINT[cue.i]
		for j in 3:
			var phase=clampf(t*2.8-j*.15,0,1)
			if phase<=0 or phase>=1:continue
			draw_arc(origin,10+phase*67,cue.facing-2.3,cue.facing+2.3,40,Color(tint,1-phase),3,true)
			Ordnance.ray(self,origin+axis*(8+phase*20),origin+axis*(12+phase*70),tint,2,1-phase)
	if ult_shots.is_empty():return
	var shot=ult_shots.back()
	var i=int(shot.i)
	var t=shot.age/1.1
	var alpha=clampf((1-t)*4,0,1)
	var x=33-28*exp(-20*t)
	var c=Ordnance.TINT[i]
	draw_texture_rect_region(FLEET,box(x,164,150,112),Rect2(i%4*256,int(i/4)*192,256,192),Color(1,1,1,alpha))
	label(x+136,200,"终结技启动   /   "+Kit.NAMES[i],15,Color(c,alpha),true)
	label(x+136,239,TalentTree.ACTIONS[i][3].name,32,Color(CREAM,alpha),true)

func draw_combat_hint():
	draw_rect(box(22,123,1156,31),Color("#101a2a",0.94))
	rect(22,123,4,31,MINT)
	if has_method("onboarding_step") and str(call("onboarding_step"))!="complete":
		label(36,144,"全向迎击中 · 点亮起的舰卡或按对应数字键释放终结技。",13,PAPER)
		return
	label(36,144,"自动交战；能量环变金后，点击对应战舰头像释放终结技。敌舰接触行星时会造成伤害。",13,PAPER)
	draw_status_marker(Vector2(936,138),true,MINT,clock,0.82)
	label(950,144,"增益",13,PAPER)
	draw_status_marker(Vector2(1011,138),false,RED,clock,0.82)
	label(1025,144,"减益",13,PAPER)
	label(1070,144,"红色 = 受击",12,GOLD)

func draw_combat_controls():
	if onboarding_combat():
		var guided_pause=pause_button()
		var guided_hover=guided_pause.has_point(get_local_mouse_position())
		draw_rect(guided_pause,Color(PLUM,0.94) if not guided_hover else Color(GOLD,0.9))
		line(guided_pause.position+Vector2(16,10),guided_pause.position+Vector2(16,29),CREAM,3)
		line(guided_pause.position+Vector2(28,10),guided_pause.position+Vector2(28,29),CREAM,3)
		return
	var speed=speed_button()
	var pause=pause_button()
	var speed_hover=speed.has_point(get_local_mouse_position())
	var pause_hover=pause.has_point(get_local_mouse_position())
	draw_rect(speed,Color(PLUM,0.94) if not speed_hover else Color(MINT,0.9))
	draw_rect(pause,Color(PLUM,0.94) if not pause_hover else Color(GOLD,0.9))
	ring(speed.get_center(),13,13,Color(PAPER,0.6),1)
	label(speed.position.x+7,speed.position.y+26,"×%d"%rate,16,CREAM,true)
	line(pause.position+Vector2(16,10),pause.position+Vector2(16,29),CREAM,3)
	line(pause.position+Vector2(28,10),pause.position+Vector2(28,29),CREAM,3)

func draw_status_marker(center,positive,color,phase=0.0,scale=1.0):
	var pulse=0.7+0.3*sin(clock*5.2+phase)
	var radius=7.0*scale+1.2*pulse*scale
	ring(center,radius,radius,Color(color,0.35+0.35*pulse),1.3*scale)
	pixel_disc(center,2.0*scale,Color(color,0.72*pulse))
	var direction=-1.0 if positive else 1.0
	var tip=center+Vector2(0,direction*4.8*scale)+Vector2(0,sin(clock*5.2+phase)*1.5*scale)
	var base_y=center.y-direction*2.0*scale
	poly([tip,Vector2(center.x-3.0*scale,base_y),Vector2(center.x+3.0*scale,base_y)],Color(CREAM,0.95))

func draw_enemy_status(enemy,p):
	var states=[]
	if enemy.mark>0:states.append([false,MINT])
	if enemy.shred>0:states.append([false,GOLD])
	if enemy.exposed>0:states.append([false,RED])
	if enemy.broken>0:states.append([false,Color("#f1d36c")])
	if enemy.stun>0:states.append([false,BLUE])
	if enemy.break_slow>0:states.append([false,Color("#91a8e8")])
	if enemy.ionized>0:states.append([false,Color("#6888dc")])
	var start=-0.5*(states.size()-1)
	for i in states.size():
		draw_status_marker(p+Vector2((start+i)*20.0,-48),states[i][0],states[i][1],i,1.08)
	var attached=[]
	for element in Elements.ORDER:
		if enemy.affinity.has(element) and float(enemy.affinity[element].get("meter",0.0))>0.01:attached.append(element)
	var affinity_start=-0.5*(attached.size()-1)
	for i in attached.size():
		var marker=p+Vector2((affinity_start+i)*11.0,44)
		ring(marker,4.5,4.5,Color(Elements.COLOR[attached[i]],0.9),1.5)
		pixel_disc(marker,2.0,Elements.COLOR[attached[i]])

func bottom_hud():
	var guided=onboarding_combat()
	var guided_ults=guided_ultimate_slots()
	var planet_hp=sim.hp if sim.wave>0 else 0.0
	var capacity=sim.capacity if sim.wave>0 else 0.0
	draw_rect(box(18,548,1164,31),PAPER)
	Icons.icon(self,"hp",Vector2(34,563),7.0,INK)
	label(48,569,"行星 X",14,INK,true)
	rect(128,556,610,14,Color("#526477"))
	if capacity>0:
		rect(128,556,610*clampf(planet_hp/capacity,0.0,1.0),14,MINT.darkened(0.20))
		label(748,569,"%d / %d"%[ceili(planet_hp),ceili(capacity)],14,INK,true)
	else:
		label(748,569,"待部署",14,INK)
	if not guided:
		Icons.icon(self,"defense",Vector2(851,563),7.0,INK)
		label(864,569,"装甲 %d"%roundi(sim.fighter_defense),14,INK,true)
		Icons.icon(self,"defense",Vector2(966,563),7.0,INK)
		label(979,569,"护盾 %d"%ceili(sim.shield),14,INK,true)
		if sim.shield>0:draw_status_marker(Vector2(952,558),true,BLUE,clock,0.72)
		label(1086,569,"击破 %03d"%sim.kills,13,PLUM,true)
	var slot_count=sim.active_ids.size() if guided else Kit.FORMATION_LIMIT
	var gap=10.0
	var card_width=minf(360.0,(1164.0-gap*maxi(0,slot_count-1))/maxi(1,slot_count)) if guided else 184.0
	var first_x=(1200.0-(card_width*slot_count+gap*maxi(0,slot_count-1)))*0.5 if guided else 18.0
	for slot in slot_count:
		var x=roundf(first_x+slot*(card_width+gap)) if guided else 18+slot*194
		var r=box(x,587,card_width if guided else 184,158)
		draw_rect(r,Color("#1a273a"))
		if slot>=sim.active_ids.size():
			if guided:continue
			rect(x,587,184,3,FADE)
			label(x+18,626,"空置编队位",15,FADE,true)
			label(x+18,653,"在舰队整备中编入战舰",12,FADE)
			continue
		var i=int(sim.active_ids[slot])
		var actor=sim.members[i]
		var card_color=UNIFORMS[i]
		draw_rect(r,Color("#496172"),false,1)
		rect(x,587,card_width,3,card_color)
		if guided:
			draw_texture_rect_region(FLEET,box(x+card_width-145,653,140,90),Rect2((i%4)*256,int(i/4)*192,256,192),Color(0.65,0.85,0.9,0.42))
			label(x+12,728,"FD   /   %02d       FLIGHT CONTROL"%(i+1),12,MINT)
		if actor.flash>0:ring(Vector2(x+31,616),27,25,Color(card_color,0.18+actor.flash*0.45),2.2)
		battleship(Vector2(x+31,616),i,actor.energy/100.0)
		var short_name=Kit.NAMES[i].split("·")[0].strip_edges()
		label(x+58,612,short_name,14,CREAM,true)
		label(x+58,632,Kit.ROLE[i].split("·")[0].strip_edges(),12,PAPER)
		var energy=actor.energy
		var center=Vector2(x+card_width-34,617) if guided else Vector2(x+150,617)
		var progress=clampf(energy/100.0,0.0,1.0)
		var can_release=energy>=100 and (not guided or guided_ults.has(slot)) and not actor.ult_requested
		if progress>=1.0 and can_release:
			var pulse=0.65+0.35*sin(clock*5.0+i)
			ring(center,26+2*pulse,26+2*pulse,Color(GOLD,0.56*pulse),3)
		draw_arc(center,21,0,TAU,48,Color(FADE,0.9),4.2,true)
		var ring_color=GOLD if can_release else (FADE if energy>=100 else MINT)
		if progress>0:draw_arc(center,21,-PI/2,TAU*progress-PI/2,40,ring_color,4.2,true)
		pixel_disc(center,15,Color("#796343") if can_release else PLUM.lightened(0.16))
		label(center.x-11,center.y+5,"终" if can_release else ("满" if energy>=100 else "%d"%roundi(energy)),13,CREAM if can_release else PAPER,true)
		if can_release:draw_status_marker(center+Vector2(0,-31),true,GOLD,i,0.78)
		if guided:
			var action_hint="点击释放  [%d]"%(slot+1) if can_release else ("已排队 · 等待目标" if actor.ult_requested else ("等待指令" if energy>=100 else "自动攻击"))
			label(x+12,676,action_hint,13,GOLD if can_release else FADE)
			continue
		var stat=Kit.stats(i,builds[i])
		label(x+12,663,"耐久 %d"%roundi(stat.hp),12,PAPER)
		label(x+103,663,"装甲 %d"%roundi(stat.defense),12,PAPER)
		line(Vector2(x+11,673),Vector2(x+173,673),Color(FADE,0.42),1)
		var markers=[]
		if actor.slow>0:markers.append([false,RED])
		if actor.enhanced_ready:markers.append([true,MINT])
		var pos=x+20.0
		for marker in markers:
			draw_status_marker(Vector2(pos,708),marker[0],marker[1],pos,1.0)
			pos+=23
		label(x+86,716,("待锁敌" if actor.ult_requested else "终结技 [%d]"%(slot+1)) if energy>=100 else "自动交战",12,GOLD if energy>=100 else FADE)

func draw_pause_menu():
	rect(0,0,1200,760,Color(DARK,0.72))
	draw_rect(box(390,130,420,483),Color("#202d40"))
	rect(390,130,420,4,MINT)
	label(430,171,"航行暂停",27,CREAM,true)
	if onboarding_combat():
		label(430,230,"战舰会自动迎击。",17,PAPER)
		label(430,260,"终结技亮起时，按顺序释放。",15,FADE)
		btn(box(420,328,360,48),"继续航行   ·   ESC",true)
		return
	label(430,197,"战场图例   /   BATTLE GUIDE",13,GOLD,true)
	draw_rect(box(420,211,360,104),Color("#182436"))
	label(435,235,"敌人红条为耐久，浅色条为韧性。",13,PAPER)
	label(435,255,"韧性耗尽会破韧；箭头指示增益/减益。",12,PAPER)
	draw_status_marker(Vector2(448,282),true,MINT,clock,0.9)
	label(462,287,"正面增益",13,PAPER)
	draw_status_marker(Vector2(558,282),false,RED,clock,0.9)
	label(572,287,"负面状态",13,PAPER)
	label(435,307,"红色光束与红色数字表示行星正在受击。",12,GOLD)
	btn(box(420,328,360,48),"继续航行   ·   ESC",true)
	btn(box(420,384,360,48),"战斗音效   ·   "+("关闭" if muted else "开启"))
	btn(box(420,440,360,48),"战斗速度   ·   ×%d"%rate)
	btn(box(420,496,360,48),"返回远征舱")

const Ordnance=preload("res://ordnance.gd")
func draw_fx(f):
	var p=pt(f.p)-Vector2(0,12)
	if f.k in ["heal","shield"]:p=planet_screen_pos()-Vector2(0,12)
	elif f.k=="fighter_hit":p=pt(f.p)-Vector2(0,12)
	var a=module_screen_pos(f.i,active_ship_ids())-Vector2(0,20) if f.src==null else pt(f.src)-Vector2(0,12)
	var r=clampf(f.life/f.max,0,1)
	var col=UNIFORMS[f.i]
	var direction=(p-a).normalized()
	if f.k.begins_with("shotgun") or f.k.begins_with("arc") or f.k.begins_with("laser") or f.k.begins_with("engineer") or f.k in ["chain","prism_chain"]:
		var muzzle=module_screen_pos(f.i,active_ship_ids()) if f.src==null else pt(f.src)
		Ordnance.attack(self,f,muzzle,pt(f.p))
		return
	elif f.k=="bullet":
		var tip=a.lerp(p,minf(1,(1-r)*6))
		line(tip,tip-direction*10,Color(GOLD,r),3)
	elif f.k=="shield":
		var hull_center=fighter_screen_pos()
		for j in 6:
			var start=TAU*j/6+0.08
			draw_arc(hull_center,42+(1-r)*12,start,start+.85,2 if f.i==6 else 12,Color(Ordnance.TINT[f.i],r),2.4,true)
	elif f.k=="monster_skill":
		Ordnance.hostile(self,f,f.src,f.p)
	elif f.k=="monster_passive":
		for layer in 2:ring(p,8+layer*9+(1-r)*16,8+layer*7+(1-r)*12,Color(Ordnance.VENOM,r*(0.8-layer*0.18)),1.8)
	elif f.k=="reaction":
		for layer in 3:ring(p,8+layer*9+(1-r)*26,7+layer*7+(1-r)*18,Color(GOLD,r*(0.9-layer*0.2)),2.2)
		for spark in 6:
			var angle=TAU*spark/6.0
			var start=p+Vector2.from_angle(angle)*(8+(1-r)*14)
			var end=p+Vector2.from_angle(angle)*(16+(1-r)*31)
			line(start,end,Color(GOLD,r),2.0)
	elif f.k=="fighter_hit":
		if f.src!=null:
			line(a,p,Color(RED,r*0.22),9*r+2)
			line(a,p,Color(RED,r*0.78),3*r+1)
			var travel=1-r
			var projectile=a.lerp(p,travel)
			pixel_disc(projectile,3.0*r+1,Color(CREAM,r))
			line(projectile-direction*6,projectile+direction*5,Color(RED,r),2)
		for layer in 2:ring(p,8+layer*8+(1-r)*12,6+layer*6+(1-r)*9,Color(RED,r*(0.9-layer*0.22)),2.5)
		for layer in 3:ring(planet_screen_pos(),18+layer*15+(1-r)*14,22+layer*10+(1-r)*8,Color(RED,r*(0.8-layer*0.16)),2)
	elif f.k=="rock_shatter":
		for shard in 6:
			var angle=TAU*shard/6.0+f.i*0.21
			var start=p+Vector2.from_angle(angle)*(4+(1-r)*8)
			var end=p+Vector2.from_angle(angle)*(11+(1-r)*28)
			line(start,end,Color(GOLD,r),2)
	elif f.k=="heal":
		for layer in 2:ring(p,10+layer*10+(1-r)*12,9+layer*8+(1-r)*8,Color(MINT,r*(0.85-layer*0.2)),2)
	elif f.k=="break":
		for layer in 4:
			ring(p,10+layer*9+(1-r)*31,8+layer*7+(1-r)*21,Color(GOLD,r*(0.88-layer*0.15)),2.3)
		for ray in 8:
			var angle=TAU*ray/8.0+clock*0.14
			var start=p+Vector2.from_angle(angle)*8
			var end=p+Vector2.from_angle(angle)*(19+(1-r)*25)
			line(start,end,Color(CREAM,r*0.9),1.7)
	var attack_fx=f.k in ["shotgun","shotgun_enhanced","shotgun_ult","arc","arc_enhanced","arc_ult","laser","laser_enhanced","laser_ult","chain","prism_chain","engineer","engineer_enhanced","engineer_ult","bullet"]
	if attack_fx:
		var flash_color=Color(RED,0.25*r) if f.side=="enemy" else Color(col,0.3*r)
		for layer in 3:ring(p,7+layer*8+(1-r)*24,6+layer*6+(1-r)*18,Color(flash_color,0.9-layer*0.22),1.8)
		for shard in 8:
			var angle=TAU*shard/8.0+f.i*0.31
			var start=p+Vector2.from_angle(angle)*(4+(1-r)*5)
			var end=p+Vector2.from_angle(angle)*(12+(1-r)*24)
			line(start,end,Color(CREAM,r*(0.8 if shard%2==0 else 0.42)),1.3 if shard%2 else 2.0)
		for layer in 2:ring(a,4+layer*5,4+layer*5,Color(col,r*(0.8-layer*0.25)),1.6)
	if f.k=="damage_number":
		var rise=(1-r)*34.0
		var number_color=RED if f.side=="enemy" else (MINT if str(f.text).begins_with("+") else (UNIFORMS[posmod(int(f.i),UNIFORMS.size())] if f.i>=0 else CREAM))
		var number_size=21 if f.side=="enemy" else 19
		var width=maxf(34.0,str(f.text).length()*number_size*0.67)
		var source_shift=(float(posmod(int(f.i),Kit.COUNT))-2.5)*9.0 if f.i>=0 else 0.0
		var vertical_shift=8.0 if f.i>=0 and posmod(int(f.i),2)==0 else 0.0
		var number_pos=p+Vector2(-width*0.5+source_shift,-rise-vertical_shift)
		label(number_pos.x+2,number_pos.y+1,f.text,number_size,Color(number_color,r),true)
	elif f.k=="skill_name" and str(f.text)!="":
		var rise=(1-r)*25.0
		var width=clampf(str(f.text).length()*17.0+30.0,86.0,200.0)
		var name_pos=p+Vector2(-width*0.5,-rise-23)
		label(name_pos.x+10,name_pos.y,str(f.text),16,Color(CREAM,r),true)

func build_page():
	if has_method("is_onboarding") and bool(call("is_onboarding")) and call("onboarding_step") in ["level","relic"]:
		call("guided_development_page")
		return
	var i=selected
	label(35,52,"护航舰队整备",31,CREAM,true)
	label(267,50,"ESCORT SHIP   /   %s"%Kit.NAMES[i],15,MINT)
	btn(box(1012,34,150,42),"返回    ESC")
	var tabs=["战舰参数","战术挂载","战术树","专属武装","星核共鸣"]
	var ids=["attributes","relics","talents","weapon","eidolon"]
	for j in 5:btn(box(244+j*181,84,174,40),tabs[j],panel_page==ids[j])
	if panel_page=="talents":talent_page();return
	for j in Kit.COUNT:
		var card=box(36,126+j*66,195,54)
		if ship_is_owned(j):btn(card,"%02d   %s"%[j+1,Kit.NAMES[j]],j==i)
		else:
			draw_rect(card,Color("#172235"))
			label(card.position.x+12,card.position.y+34,"%02d   未救援战舰"%[j+1],13,FADE)
	match panel_page:
		"attributes":attributes_page()
		"relics":relics_page()
		"weapon":weapon_page()
		"eidolon":eidolon_page()
	label(249,714,message if message!="" else ("升级与改装仅能在航段开始前进行。" if not terminal() else "舰队配置自动保存；行星 X 继承六艘护航舰的耐久与装甲总和。"),14,MINT)

func attributes_page():
	var i=selected
	var b=builds[i]
	var s=Kit.stats(i,b)
	label(250,153,Kit.NAMES[i]+"    /    "+Kit.ROLE[i],27,CREAM,true)
	label(250,199,"舰船等级   %d / %d"%[b.get("level",1),Kit.CHARACTER_LEVEL_CAP],19,GOLD,true)
	rect(250,216,860,7,FADE)
	rect(250,216,860*float(b.get("level",1))/Kit.CHARACTER_LEVEL_CAP,7,MINT)
	var inherited_hp=0.0
	var inherited_defense=0.0
	for module_id in active_ship_ids():
		var module_stats=Kit.stats(module_id,builds[module_id])
		inherited_hp+=module_stats.hp
		inherited_defense+=module_stats.defense
	label(250,246,"出战战舰承伤汇总（%d 艘）· 行星耐久 %d · 舰队装甲 %d（研发加成另计）"%[active_ship_ids().size(),roundi(inherited_hp),roundi(inherited_defense)],13,GOLD)
	var keys=["hp","atk","defense","spd","crit","cdmg","break_efficiency","regen"]
	for j in 8:
		var k=keys[j]
		var x=250+(j%4)*216
		var y=263+floori(j/4.0)*45
		draw_rect(box(x,y,202,35),PLUM)
		Icons.icon(self,k,Vector2(x+17,y+17),7.5,MINT)
		label(x+29,y+23,Kit.STAT[k].replace("能量恢复效率","回能效率"),13,MINT)
		label(x+106,y+24,Kit.number(k,s[k]),16,CREAM,true)
	label(250,379,"火力伤害构成",17,MINT,true)
	label(250,408,"物理 100%  +  "+Kit.element_profile_text(s).trim_prefix("物理 100% + "),15,GOLD)
	label(250,456,"固定战术程序",17,MINT,true)
	for j in 4:
		var action=TalentTree.ACTIONS[i][j]
		label(250,486+j*29,"%s   %s   Lv.%d   ·   %s"%[action.short,action.name,TalentTree.skill_rank(b,action.id),TalentTree.PATH_LABEL[action.path_type]],14,PAPER)
	var infusion="无"
	if b.infusion!="":infusion=Elements.NAME.get(b.infusion,b.infusion)
	btn(box(706,493,424,38),"相位副核   ·   %s    /    切换副属性伤害"%infusion)
	label(706,555,"舰队经验储备   %s"%_format_count(material_count("character_exp")),14,PAPER)
	var level=int(b.get("level",1))
	var next=mini(Kit.CHARACTER_LEVEL_CAP,level+10)
	if next>level:btn(box(250,585,300,52),"升至 %d 级   ·   消耗 %d 经验"%[next,(next-level)*100],true)
	else:
		draw_rect(box(250,585,300,52),DARK)
		label(269,618,"已达舰船等级上限",16,FADE,true)
	label(706,613,"校准数据与战术数据分开消耗。",14,FADE)

func relics_page():
	var b=builds[selected]
	label(249,148,"舰载挂载    /    航行遭遇掉落 · 3—5 星 · 五个挂点",20,CREAM,true)
	for slot in 5:
		var relic={}
		for item in b.relics:
			if int(item.get("slot",-1))==slot:relic=item;break
		var r=box(249,169+slot*91,390,76)
		draw_rect(r,MINT.darkened(0.5) if slot==selected_relic_slot else PLUM)
		label(262,r.position.y+23,Kit.SLOT[slot]+"   ·   "+("先锋" if int(relic.get("set",0))==0 else "护航"),15,CREAM,true)
		var main_stat=str(relic.get("main_stat","hp"))
		Icons.icon(self,main_stat,Vector2(270,r.position.y+50),7.0,GOLD)
		label(284,r.position.y+51,"★%d   +%d   %s  +%s"%[relic.get("stars",3),relic.get("level",0),Kit.STAT.get(main_stat,"生命"),Kit.relic_main_value(relic)],14,GOLD)
	label(656,148,"舰载挂载仓库   /   %d 件"%bag_relics().size(),20,CREAM,true)
	var items=bag_relics()
	if items.is_empty():label(662,212,"尚无额外挂载。击破敌方舰艇与旗舰可获取。",15,FADE)
	var start=mini(relic_bag_offset,maxi(0,items.size()-1))
	for row in mini(7,maxi(0,items.size()-start)):
		var relic=items[start+row]
		var r=box(656,201+row*48,490,42)
		draw_rect(r,MINT.lightened(0.2) if str(relic.get("id",""))==selected_bag_relic else PLUM)
		var suffix="  ·  %s"%Kit.SLOT[int(relic.get("slot",0))]
		label(668,r.position.y+27,"★%d  +%d   %s%s"%[relic.get("stars",3),relic.get("level",0),Kit.STAT.get(str(relic.get("main_stat","hp")),"生命"),suffix],14,INK if str(relic.get("id",""))==selected_bag_relic else PAPER)
	btn(box(656,550,70,34),"←")
	label(748,573,"%d–%d / %d"%[mini(relic_bag_offset+1,items.size()),mini(relic_bag_offset+7,items.size()),items.size()],13,PAPER)
	btn(box(1076,550,70,34),"→")
	var equipped=current_equipped_relic()
	label(656,590,"当前挂点：%s  ·  挂载合金 %s"%[Kit.SLOT[selected_relic_slot],_format_count(material_count("relic_exp"))],13,MINT)
	if int(equipped.get("level",0))<Kit.relic_level_cap(equipped.get("stars",3)):
		btn(box(655,594,224,47),"强化当前挂载   ·   %d"%Kit.relic_upgrade_cost(equipped),true)
	else:
		draw_rect(box(655,594,224,47),DARK)
		label(667,625,"已达星级强化上限",14,FADE,true)
	btn(box(897,594,249,47),"装配选中挂载" if selected_bag_relic!="" else "先从仓库选择挂载",selected_bag_relic!="")
	var assault=0
	var bulwark=0
	for relic in b.relics:
		if int(relic.get("set",0))==0:assault+=1
		else:bulwark+=1
	label(656,676,"先锋 %d/5：2件火力+12%%，4件暴伤+25%%    ·    护航 %d/5：2件装甲+15%%，4件回能+16%%"%[assault,bulwark],12,GOLD)

func weapon_page():
	var b=builds[selected]
	label(250,153,"专属武装    /    SIGNATURE ARMAMENT",20,MINT,true)
	line(Vector2(250,177),Vector2(1135,177),FADE)
	label(250,228,Kit.WEAPON[selected],32,CREAM,true)
	label(250,268,"★★★★★    ·    %s"%("已获得" if b.signature else "尚未获得"),18,GOLD)
	label(250,330,"武装协议",17,MINT,true)
	label(250,365,Kit.PASSIVE[selected] if b.signature else "专属武装的属性与协议在装配后生效。",19,PAPER)
	label(250,420,"当前增益",16,MINT,true)
	label(250,451,"制式武装火力 +2；专属武装装配后提升为 +5。",17,PAPER)
	btn(box(825,463,306,52),"前往专属武装池",true)
	label(250,545,"专属武装由独立的武装池获取；重复获取会转化为相位余辉。",15,FADE)

func eidolon_page():
	var b=builds[selected]
	label(250,153,"星核共鸣    /    CORE RESONANCE",20,MINT,true)
	label(250,198,"共鸣阶层   R%d / R6"%b.soul,27,GOLD,true)
	line(Vector2(250,216),Vector2(1135,216),FADE)
	var souls=Kit.soul_lines(selected)
	for j in 6:
		var y=241+j*52
		rect(250,y,880,43,MINT.darkened(0.55) if b.soul>j else PLUM)
		label(267,y+28,"R%d   %s"%[j+1,souls[j]],16,CREAM if b.soul>j else PAPER)
	btn(box(825,600,306,52),"前往星核共鸣池",true)
	label(250,645,"星核共鸣池以当前战舰为定向目标，重复获取后依序提升共鸣阶层。",15,FADE)

func talent_screen_pos(node):
	return Vector2(24,165)+node.pos

func talent_node_at(point):
	for node in TalentTree.nodes(selected):
		if point.distance_to(talent_screen_pos(node))<=31:return str(node.id)
	return ""

func talent_page():
	var b=builds[selected]
	var nodes=TalentTree.nodes(selected)
	var lookup={}
	for node in nodes:lookup[node.id]=node
	label(249,124,"机体战术树    /    四项固定程序与三类参数分支",15,MINT,true)
	for i in Kit.COUNT:
		var tab=box(35+i*137,136,130,39)
		if ship_is_owned(i):btn(tab,"%02d %s"%[i+1,Kit.NAMES[i].split("·")[0]],i==selected)
		else:
			draw_rect(tab,DARK)
			label(tab.position.x+9,tab.position.y+26,"%02d 锁定"%[i+1],12,FADE)
	for node in nodes:
		for requirement in node.requires:
			if not lookup.has(requirement):continue
			var parent=lookup[requirement]
			var active=requirement=="root" or TalentTree.rank(b,requirement)>0
			line(talent_screen_pos(parent),talent_screen_pos(node),Color(MINT,0.75) if active else Color(FADE,0.58),3 if active else 1.5)
	for node in nodes:
		var p=talent_screen_pos(node)
		var level=TalentTree.rank(b,node.id)
		var available=TalentTree.can_upgrade(selected,b,node.id)
		var radius=26 if node.kind in ["root","skill"] else 20
		var fill=GOLD if node.kind=="root" else (MINT if level>0 else (PLUM.lightened(0.22) if available and terminal() else PLUM.darkened(0.25)))
		pixel_disc(p,radius,fill)
		ring(p,radius+3,radius+3,Color(CREAM,0.9) if node.id==selected_talent else Color(FADE,0.7),2.0)
		var icon_color=INK if node.kind=="root" or level>0 else PAPER
		Icons.icon(self,node.icon,p,16 if node.kind=="skill" else 13,icon_color)
		if node.kind=="skill":label(p.x-10,p.y+radius+15,"%d/10"%level,12,GOLD if level>0 else PAPER)
		elif node.kind=="stat":rect(p.x-1,p.y+radius+6,3,3,GOLD if level>0 else FADE)
	var spent=TalentTree.spent(b)
	rect(878,151,286,522,PAPER)
	label(902,184,"战术数据   %s"%_format_count(material_count("talent_manual")),19,INK,true)
	label(902,212,"已升级节点级数   %d"%spent,15,PLUM)
	line(Vector2(900,232),Vector2(1143,232),FADE)
	var families=TalentTree.STAT_FAMILIES[selected]
	label(902,263,"战舰特性",15,PLUM,true)
	label(902,286," / ".join([families[0].name,families[1].name,families[2].name]),14,INK)
	var chosen=TalentTree.node(selected,selected_talent)
	if chosen.is_empty():chosen=TalentTree.node(selected,"basic")
	label(902,332,chosen.get("name","核心"),22,INK,true)
	var description=str(chosen.get("description","战术核心：连接四项固定程序与属性分支。"))
	for row in 3:
		var start=row*14
		if start<description.length():label(902,358+row*20,description.substr(start,14),14,PLUM)
	var level=TalentTree.rank(b,chosen.id)
	var max_level=TalentTree.SKILL_MAX if chosen.kind=="skill" else (0 if chosen.kind=="root" else 1)
	if chosen.kind=="skill":label(902,414,"作用路径   /   "+TalentTree.PATH_LABEL[chosen.path_type],13,INK)
	label(902,430,"节点等级   %d / %d"%[level,max_level],16,INK)
	if chosen.kind=="skill":
		label(902,459,"升级程序节点会强化对应战斗效果。",13,PLUM)
	elif chosen.kind=="stat":
		label(902,459,"每艘战舰有三类专属参数，各分布三个节点。",13,PLUM)
	else:
		label(902,459,"速射、强化攻击、被动、终结技各有一条节点。",13,PLUM)
	var cost=TalentTree.upgrade_cost(selected,b,chosen.id)
	if TalentTree.can_upgrade(selected,b,chosen.id):btn(box(897,562,247,46),"强化节点   ·   消耗 %d 份数据"%cost,true)
	else:
		draw_rect(box(897,562,247,46),DARK)
		label(910,591,"节点未解锁 / 已达等级上限",14,FADE)
	btn(box(897,621,247,40),"重置本舰战术树")
	label(36,714,message if message!="" else "程序最高 10 级；参数节点每类 3 个单级节点。升级消耗战术数据。",14,MINT)

func _format_count(value):
	return ("%d万"%int(value/10000)) if int(value)>=10000 else str(value)
