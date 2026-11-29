extends "res://illustration.gd"

const Core=preload("res://battle.gd")
const Kit=preload("res://squad.gd")
const Elements=preload("res://elements.gd")
const TalentTree=preload("res://talents.gd")
const Icons=preload("res://stat_icons.gd")
var sim=Core.new()
var builds=Kit.defaults()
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
var sounds=[]
var players=[]
var cursor=0
var message=""

func _ready():
	art_init()
	var cfg=ConfigFile.new()
	if cfg.load("user://formation-v2.cfg")==OK:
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
			data.append(roundi(30*pow(1-t,2)*sin(j*[0.061,0.15,0.19,0.10,0.073,0.17][i]*(1-0.35*t))) & 255)
		w.format=AudioStreamWAV.FORMAT_8_BITS
		w.mix_rate=22050
		w.data=data
		sounds.append(w)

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
		if relics is Array and relics.size()==5:out[i].relics=relics.duplicate(true)
		else:
			var old_gear=b.get("gear",[])
			if old_gear is Array and old_gear.size()==5:out[i].relics=Kit.migrate_relics(i,old_gear)
		out[i].schema=1
	return out

func save_builds():
	var cfg=ConfigFile.new()
	for i in Kit.COUNT:cfg.set_value("formation",str(i),builds[i])
	message="已保存至本机" if cfg.save("user://formation-v2.cfg")==OK else "本次已应用，保存失败"

func save_progress():save_builds()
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
	sim.setup(builds,randi(),armor_level)
	rate=1
	freeze=false
	panel=false

func _process(dt):
	clock+=dt
	if sim.state in ["fight","intermission"] and not panel and not freeze:
		var old=[]
		for a in sim.members:old.append(a.flash)
		for j in rate:sim.step(minf(dt,0.065))
		if not muted:
			for i in Kit.COUNT:
				if sim.members[i].flash>old[i]:
					players[cursor].stream=sounds[i]
					players[cursor].play()
				cursor=(cursor+1)%Kit.COUNT
	queue_redraw()

func terminal():return sim.state in ["ready","won","lost"]
func box(x,y,w,h):return Rect2(x,y,w,h)
func ultimate_button(i):return box(1033,262+i*64,112,20)
func btn(r,text,bright=false):
	var hover=r.has_point(get_local_mouse_position())
	draw_rect(r,(CREAM if hover else GOLD) if bright else (PLUM.lightened(0.15) if hover else PLUM))
	label(r.position.x+12,r.position.y+r.size.y*0.66,text,16,INK if bright else PAPER,true)

func _unhandled_input(ev):
	var key=ev.keycode if ev is InputEventKey and ev.pressed and not ev.echo else 0
	var click=ev is InputEventMouseButton and ev.pressed and ev.button_index==MOUSE_BUTTON_LEFT
	var p=get_local_mouse_position()
	if key==KEY_M:muted=not muted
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
			if key==KEY_1+i or (click and box(36,130+i*77,195,62).has_point(p)):selected=i;selected_bag_relic="";return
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
	if key==KEY_C or (click and box(28,695,185,44).has_point(p)):
		panel=true;panel_page="attributes";message="";return
	if sim.state=="fight" and click:
		for i in Kit.COUNT:
			if ultimate_button(i).has_point(p):sim.request_ultimate(i);return
	if click and box(861,215,312,390).has_point(p):
		selected=clampi(int((p.y-218)/64),0,Kit.COUNT-1);panel=true;panel_page="attributes";return
	if click and box(1030,695,140,44).has_point(p):muted=not muted
	if terminal():
		if key==KEY_ENTER or (click and box(674,95,150,38).has_point(p)):begin()
	elif sim.state in ["fight","intermission"]:
		if key in [KEY_SPACE,KEY_ESCAPE] or (click and box(875,695,140,44).has_point(p)):freeze=not freeze
		if key==KEY_F or (click and box(719,695,140,44).has_point(p)):rate=3-rate

func _draw():
	rect(0,0,1200,760,DARK)
	if panel:
		build_page()
		return
	label(28,53,"行星 X",30,CREAM,true)
	label(219,51,"DEEP SPACE   /   自动航行",16,GOLD)
	label(941,48,"目标星系    /    %02d"%[sim.operation+1],17,PAPER)
	stage()
	var module_activity=[]
	for i in Kit.COUNT:
		module_activity.append(sim.members[i].flash if sim.members.size()==Kit.COUNT else 0.0)
	fleet_around_planet(module_activity,sim.fighter_hit if sim.wave>0 else 0.0)
	if terminal():
		label(44,114,"DESTINATION   /   恒星系航段",14,GOLD,true)
		label(274,119,{"ready":"行星 X 正在自主航行；护航舰队自动迎击全向威胁。","won":"本星系抵达 · 补能与宜居扫描完成","lost":"行星 X 失去航行能力"}[sim.state],16,CREAM,true)
		btn(box(674,95,150,38),"开始航段   ENTER",true)
	else:
		label(45,114,"WAVE  %02d / %02d"%[sim.wave,Core.WAVE_COUNT],15,GOLD,true)
		label(184,114,Core.WAVE_NAMES[sim.wave-1],16,PAPER)
		for e in sim.enemies:
			var p=pt(e.p)
			thought(p,e.k,e.age,e.hit,e.id)
			if e.mark>0:ring(p,15,6,MINT,1.6)
			if e.stun>0:label(p.x+14,p.y-22,"眩晕",11,GOLD,true)
			elif e.break_slow>0:label(p.x+14,p.y-22,"缓速",11,BLUE,true)
			var pip=0
			for element in Elements.ORDER:
				if not e.affinity.has(element) or e.affinity[element].meter<=0:continue
				rect(p.x-10+pip*10,p.y-24,5,5,Elements.COLOR[element])
				pip+=1
			if e.shred>0:label(p.x+14,p.y-9,"↓防",11,GOLD)
			rect(p.x-16,p.y+24,32,3,INK)
			rect(p.x-16,p.y+24,32*clampf(e.hp/e.max,0,1),3,RED)
			rect(p.x-16,p.y+29,32*clampf(float(e.t)/e.tmax,0,1),2,CREAM)
		for f in sim.events:draw_fx(f)
		label(43,649,"敌舰从各个方向逼近  ·  碎石受行星引力牵引  ·  撞击前可击碎",13,PAPER)
		if sim.state=="intermission":
			draw_rect(box(203,315,466,96),Color(DARK,0.88))
			label(239,357,"本航段威胁已清除",23,MINT,true)
			label(239,390,"自动航行继续 · 下一批目标 %d 秒后进入引力圈"%ceili(sim.intermission),17,CREAM)
	sidebar()
	btn(box(28,695,185,44),"C    战舰 / 校准")
	btn(box(719,695,140,44),"F    速度 ×%d"%rate)
	btn(box(875,695,140,44),"空格    继续" if freeze else "空格    暂停")
	btn(box(1030,695,140,44),"M    声音"+("关" if muted else "开"))
	if freeze and sim.state in ["fight","intermission"]:
		rect(22,84,824,590,Color(DARK,0.83))
		label(301,361,"自动航行已暂停",38)
		label(312,409,"按空格恢复航行",20,GOLD)

func draw_fx(f):
	var p=pt(f.p)-Vector2(0,12)
	if f.k in ["heal","shield"]:p=planet_screen_pos()-Vector2(0,12)
	elif f.k=="fighter_hit":p=pt(f.p)-Vector2(0,12)
	var a=module_screen_pos(f.i)-Vector2(0,20) if f.src==null else pt(f.src)-Vector2(0,12)
	var r=clampf(f.life/f.max,0,1)
	var col=UNIFORMS[f.i]
	var direction=(p-a).normalized()
	var normal=direction.orthogonal()
	if f.k.begins_with("shotgun"):
		var spread=13.0 if f.k=="shotgun" else (20.0 if f.k=="shotgun_enhanced" else 27.0)
		for pellet in 7:
			var offset=(float(pellet)-3.0)*spread/3.0
			var start=a+normal*offset*0.12
			var end=p+normal*offset
			line(start,start.lerp(end,0.76),Color(GOLD,r*0.35),7*r+1)
			line(start,end,Color(CREAM,r*0.88),1.2)
			pixel_disc(a+direction*9,5*r+2,Color(CREAM,r*0.75))
		if f.k!="shotgun":ring(p,9+(1-r)*15,8+(1-r)*12,Color(GOLD,r*0.72),2)
	elif f.k.begins_with("arc"):
		var previous=a
		for step_id in range(1,7):
			var t=step_id/6.0
			var offset=sin(step_id*2.7+f.i*1.9)*(10+step_id%2*5)*(0.4+r*0.6)
			var point=a.lerp(p,t)+normal*offset
			line(previous,point,Color(MINT,r*0.45),6*r+1)
			line(previous,point,Color(CREAM,r),2)
			previous=point
		line(previous,p,Color(CREAM,r),2)
		for spark in 4:
			var t=0.38+spark*0.14
			var spark_pos=a.lerp(p,t)+normal*sin((spark+1)*2.7+f.i*1.9)*12
			line(spark_pos-normal*4,spark_pos+normal*4,Color(MINT,r),1.5)
	elif f.k in ["laser","laser_enhanced","laser_ult","chain","prism_chain"]:
		var beam_width=6.0 if f.k=="laser" else (10.0 if f.k=="laser_enhanced" else 15.0)
		line(a,p,Color(col,r*0.22),beam_width*2)
		line(a,p,Color(MINT,r*0.75),beam_width)
		line(a,p,Color(CREAM,r),2.0 if f.k in ["chain","prism_chain"] else 3.0)
		if f.k in ["laser_enhanced","laser_ult","prism_chain"]:
			for flare in 3:ring(p,7+flare*6+(1-r)*9,5+flare*4+(1-r)*7,Color(BLUE,r*(0.7-flare*0.12)),1.4)
		else:pixel_disc(p,3*r+1,Color(CREAM,r))
	elif f.k.begins_with("engineer"):
		var progress=1-r
		var orb=a.lerp(p,progress)+normal*sin(progress*PI)* (15 if f.k=="engineer" else 27)
		line(a,orb,Color(BLUE,r*0.55),2)
		line(orb-direction*8,orb,Color(CREAM,r),2)
		rect(orb.x-3,orb.y-3,6,6,Color(BLUE,r))
		ring(orb,8+(1-r)*5,8+(1-r)*5,Color(BLUE,r*0.8),1.4)
	elif f.k=="bullet":
		var tip=a.lerp(p,minf(1,(1-r)*6))
		line(tip,tip-direction*10,Color(GOLD,r),3)
	elif f.k=="shield":
		var hull_center=fighter_screen_pos()
		for layer in 3:ring(hull_center,56+layer*12,40+layer*10,Color(BLUE,r*(0.8-layer*0.17)),2.2)
	elif f.k=="monster_skill":
		var enemy_color=Color(RED,r)
		if f.src!=null:
			line(a,p,Color(RED,r*0.24),11*r+3)
			line(a,p,Color(RED,r*0.8),5*r+1)
			var travel=1-r
			var pulse=a.lerp(p,travel)
			rect(pulse.x-3,pulse.y-3,6,6,Color(CREAM,r*0.88))
		for layer in 3:ring(p,7+layer*8+(1-r)*18,7+layer*6+(1-r)*13,Color(enemy_color,r*(0.9-layer*0.2)),1.8)
	elif f.k=="monster_passive":
		for layer in 3:ring(p,8+layer*9+(1-r)*16,8+layer*7+(1-r)*12,Color(BLUE,r*(0.8-layer*0.18)),1.8)
	elif f.k=="reaction":
		for layer in 3:ring(p,8+layer*9+(1-r)*26,7+layer*7+(1-r)*18,Color(GOLD,r*(0.9-layer*0.2)),2.2)
		for spark in 6:
			var angle=TAU*spark/6.0
			var start=p+Vector2.from_angle(angle)*(8+(1-r)*14)
			var end=p+Vector2.from_angle(angle)*(16+(1-r)*31)
			line(start,end,Color(GOLD,r),2.0)
	elif f.k=="fighter_hit":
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
	var color=Color(GOLD if f.k=="break" or f.text.begins_with("暴击") else CREAM,r)
	var size=14
	if f.k=="reaction":color=Color(GOLD,r);size=17
	if f.k=="fighter_hit":color=Color(RED,r);size=16
	if f.k=="heal":color=Color(MINT,r)
	if f.k=="monster_skill":color=Color(RED,r);size=15
	if f.k=="monster_passive":color=Color(BLUE,r);size=13
	label(p.x-12,p.y-14-(1-r)*22-(16 if f.k=="break" else 0),f.text,size,color,true)

func sidebar():
	rect(861,84,312,590,PAPER)
	label(887,125,"行星 X · 六舰护航",22,INK,true)
	label(887,164,"行星耐久   %d / %d"%[ceili(sim.hp),ceili(sim.capacity)] if sim.wave else "行星耐久   /   待部署",15,PLUM)
	if sim.wave:
		rect(887,174,255,4,FADE)
		rect(887,174,255*sim.hp/sim.capacity,4,MINT.darkened(0.3))
	label(887,198,"舰队装甲   %d     行星护盾   %d"%[roundi(sim.fighter_defense),ceili(sim.shield)],12,PLUM)
	for i in Kit.COUNT:
		var y=218+i*64
		var actor=sim.members[i] if sim.wave else null
		battleship(Vector2(906,y+25),i,actor.energy/100.0 if actor!=null else 0.0)
		label(934,y+14,Kit.NAMES[i],14,INK,true)
		var pos_name="扇区 · "+Core.SECTOR_NAMES[Kit.sector(i)]
		if actor==null:
			label(934,y+33,Kit.ROLE[i]+"  /  "+pos_name,10,PLUM)
		else:
			label(934,y+33,Kit.ROLE[i]+"  /  "+pos_name,10,PLUM)
			rect(934,y+39,214,4,FADE)
			rect(934,y+39,214*actor.energy/100,4,Color("#478c83"))
			if actor.energy>=100:
				btn(ultimate_button(i),"释放终结技" if not actor.ult_requested else "等待行动",true)
			else:
				label(934,y+60,"能量 %d%%"%roundi(actor.energy),10,PLUM)
	label(886,615,"点舰名整备 · 满能量点按钮释放",12,PLUM)
	label(886,646,"已清除目标   %03d"%sim.kills,16,INK,true)

func build_page():
	var i=selected
	label(35,52,"护航舰队整备",31,CREAM,true)
	label(267,50,"ESCORT SHIP   /   %s"%Kit.NAMES[i],15,MINT)
	btn(box(1012,34,150,42),"返回    ESC")
	var tabs=["战舰参数","战术挂载","战术树","专属武装","星核共鸣"]
	var ids=["attributes","relics","talents","weapon","eidolon"]
	for j in 5:btn(box(244+j*181,84,174,40),tabs[j],panel_page==ids[j])
	if panel_page=="talents":talent_page();return
	for j in Kit.COUNT:btn(box(36,130+j*77,195,62),"%02d   %s"%[j+1,Kit.NAMES[j]],j==i)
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
	for module_id in Kit.COUNT:
		var module_stats=Kit.stats(module_id,builds[module_id])
		inherited_hp+=module_stats.hp
		inherited_defense+=module_stats.defense
	label(250,246,"六舰承伤属性汇总  ·  行星耐久 %d  ·  舰队装甲 %d（研发加成另计）"%[roundi(inherited_hp),roundi(inherited_defense)],13,GOLD)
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
	for i in Kit.COUNT:btn(box(35+i*137,136,130,39),"%02d %s"%[i+1,Kit.NAMES[i].split("·")[0]],i==selected)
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
