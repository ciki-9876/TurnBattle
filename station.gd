extends "res://defense.gd"

const Logbook=preload("res://station_log.gd")
const Codex=preload("res://codex_data.gd")
const StatIcons=preload("res://stat_icons.gd")
const SCENE_NAMES=["远星航路","星系导航","舰队研发","星际委托","航行记录","系统参数","航段复盘","战舰仓库","舰核共鸣","星海图鉴"]
const PAGES=["home","ops","lab","tasks","archive","settings","result","bag","wish","codex"]
const SUB=["DEEP SPACE ROUTE","SYSTEM NAVIGATOR","FLEET RESEARCH","STAR ORDERS","VOYAGE LOG","SYSTEM","ROUTE DEBRIEF","FLEET BAY","CORE RESONANCE","STELLAR ARCHIVE"]
const BRIEF=["恒星风帆可为行星 X 补充聚变能；舰队同步扫描宜居星体。","行星 X 穿越高密度碎屑带：敌方耐久 +22%，增援间隔缩短 8%。","航线抵达澄海星域：敌方耐久 +45%，扫描候居星球。"]
var book=Logbook.new()
var page="home"
var op=0
var buttons=[]
var confirm=""
var note=""
var source="home"
var reserve=[]
var report={}
var wish_pool="character"
var wish_target=0
var wish_message=""
var codex_category="monsters"
var codex_selected=0
var codex_skill_offset=0

func _ready():
	super()
	book.load_local()
	muted=book.data.muted
	volume()
	if sync_codex():book.save()

func volume():
	for a in players:a.volume_db=linear_to_db(maxf(0.0001,book.data.volume/100.0))

func material_count(id):return book.inventory_count(id)

func record_codex(category,id):
	if not book.data.codex is Dictionary:book.data.codex={"monsters":[],"weapons":[],"relics":[]}
	if not book.data.codex.has(category) or not book.data.codex[category] is Array:book.data.codex[category]=[]
	var records=book.data.codex[category]
	var value=str(id)
	if records.has(value):return false
	records.append(value)
	return true

func sync_codex():
	var changed=false
	for i in builds.size():
		if builds[i].get("signature",false):changed=record_codex("weapons",i) or changed
		for relic in builds[i].get("relics",[]):changed=record_codex("relics",int(relic.get("set",0))) or changed
	for relic in book.data.inventory.get("relics",[]):changed=record_codex("relics",int(relic.get("set",0))) or changed
	return changed

func spend_material(id,amount):return book.consume(id,amount)

func save_progress():
	save_builds()
	book.save()

func bag_relics():return book.data.inventory.get("relics",[])

func equip_bag_relic(relic_id,slot):
	if not terminal():return false
	var items=book.data.inventory.get("relics",[])
	if not items is Array:return false
	for index in items.size():
		var chosen=items[index]
		if str(chosen.get("id",""))!=relic_id or int(chosen.get("slot",-1))!=slot:continue
		var current={}
		for equipped in builds[selected].relics:
			if int(equipped.get("slot",-1))==slot:current=equipped;break
		if current.is_empty():return false
		builds[selected].relics.erase(current)
		builds[selected].relics.append(chosen.duplicate(true))
		items.remove_at(index)
		items.append(current)
		book.data.inventory.relics=items
		return true
	return false

func route_wish(pool):
	if not terminal():message="行动进行中，结算后可进入心愿系统";return
	wish_pool=pool
	wish_target=selected
	page="wish"
	panel=false
	wish_message=""
	buttons.clear()

func deploy(resume=false):
	reserve=builds.duplicate(true)
	var cp=book.data.checkpoint
	if resume:
		if cp.is_empty():return
		op=cp.op
		builds=normalize_builds(cp.builds)
	sim.operation=op
	begin(book.data.lab[0])
	rate=book.data.speed
	if resume:
		var checkpoint_wave=int(cp.wave)
		if int(cp.get("version",1))<3:checkpoint_wave=clampi(ceili(float(checkpoint_wave)/2.0),1,Core.WAVE_COUNT)
		sim.wave=checkpoint_wave-1
		sim.advance()
		# Old checkpoints stored base HP and per-module damage; retain hull durability as a ratio.
		sim.hp=sim.capacity*clampf(float(cp.get("hp",0.0))/maxf(float(cp.get("cap",sim.capacity)),1.0),0.0,1.0)
		sim.shield=minf(cp.shield,sim.capacity*0.32)
		sim.kills=cp.kills
		sim.rng.state=cp.random
		var checkpoint_version=int(cp.get("version",1))
		var checkpoint_modules=cp.get("actors",[])
		if checkpoint_modules is Array:
			for i in mini(Kit.COUNT,checkpoint_modules.size()):
				var saved_module=checkpoint_modules[i]
				if not saved_module is Array:continue
				if checkpoint_version>=5:
					if saved_module.size()>0:sim.members[i].energy=clampf(float(saved_module[0]),0.0,100.0)
					if saved_module.size()>1:sim.members[i].dealt=float(saved_module[1])
					if saved_module.size()>2:sim.members[i].ults=int(saved_module[2])
					if saved_module.size()>3:sim.members[i].basic_count=saved_module[3]
					if saved_module.size()>4:sim.members[i].enhanced_ready=saved_module[4]
					if saved_module.size()>5:sim.members[i].ult_requested=saved_module[5]
				elif saved_module.size()>=8:
					# Version 4 stored each old defender's HP at index 0 and its battle state after that.
					sim.members[i].energy=clampf(float(saved_module[1]),0.0,100.0)
					sim.members[i].dealt=float(saved_module[2])
					sim.members[i].ults=int(saved_module[3])
					sim.members[i].basic_count=saved_module[5]
					if saved_module.size()>6:sim.members[i].enhanced_ready=saved_module[6]
					if saved_module.size()>7:sim.members[i].ult_requested=saved_module[7]
				else:
					# Earlier compact checkpoints already stored module energy first.
					if saved_module.size()>0:sim.members[i].energy=clampf(float(saved_module[0]),0.0,100.0)
					if saved_module.size()>1:sim.members[i].dealt=float(saved_module[1])
					if saved_module.size()>2:sim.members[i].ults=int(saved_module[2])
	else:
		sim.shield=book.data.lab[2]*10
		var arrival_charge=mini(100,book.data.lab[1]*8+book.data.get("route_refuels",0)*20)
		for a in sim.members:a.energy=arrival_charge
		book.checkpoint(sim,op,builds)
	page="battle"
	confirm=""
	buttons.clear()

func leave_battle():
	builds=reserve.duplicate(true)
	sim=Core.new()
	panel=false
	freeze=false
	page="home"
	confirm=""
	buttons.clear()

func _process(dt):
	if page=="battle" and confirm=="":
		var old_wave=sim.wave
		super(dt)
		if sim.wave!=old_wave and sim.state=="fight":book.checkpoint(sim,op,builds)
		var codex_changed=false
		for i in sim.encountered.size():
			if sim.encountered[i]:codex_changed=record_codex("monsters",i) or codex_changed
		var drops=sim.take_relic_drops()
		if not drops.is_empty():
			for relic in drops:
				book.add_relic(relic)
				codex_changed=record_codex("relics",int(relic.get("set",0))) or codex_changed
		if not drops.is_empty() or codex_changed:
			book.save()
		if sim.state in ["won","lost"]:
			report=book.settle(sim,op)
			leave_battle()
			page="result"
	else:
		clock+=dt
		queue_redraw()

func go(dest):
	page=dest
	confirm=""
	buttons.clear()
	note=""
	wish_message=""

func act(id):
	match id:
		"close":confirm=""
		"exit":confirm="exit"
		"back":go("home")
		"ops","lab","tasks","archive","settings","bag","wish","codex":go(id)
		"codex_monsters","codex_weapons","codex_relics":
			codex_category=id.trim_prefix("codex_")
			codex_selected=0
			codex_skill_offset=0
		"codex_item_0","codex_item_1","codex_item_2","codex_item_3","codex_item_4","codex_item_5":
			codex_selected=int(id.right(1))
			codex_skill_offset=0
		"roster":
			source=page
			page="roster"
			panel=true
			panel_page="attributes"
			message=""
		"launch":
			if not book.data.checkpoint.is_empty():confirm="replace"
			else:deploy()
		"resume":deploy(true)
		"suspend":confirm="suspend"
		"accept":
			match confirm:
				"replace":deploy()
				"suspend":leave_battle()
				"exit":get_tree().quit()
		"speed":
			book.data.speed=3-book.data.speed
			book.save()
		"mute":
			muted=not muted
			book.data.muted=muted
			book.save()
		"minus","plus":
			book.data.volume=clampi(book.data.volume+(-25 if id=="minus" else 25),0,100)
			volume()
			book.save()
		"wish_character","wish_weapon":
			wish_pool="character" if id=="wish_character" else "weapon"
			wish_message=""
		"wish_target_0","wish_target_1","wish_target_2","wish_target_3","wish_target_4","wish_target_5":wish_target=int(id.right(1))
		"wish_single":draw_wishes(1)
		"wish_ten":draw_wishes(10)
		"wish_exchange":exchange_wish_shards()
		_:
			var i=int(id.right(1))
			if id.begins_with("op") and i<=book.data.open:op=i
			if id.begins_with("lab:"):
				note="升级完成，下次远征生效。" if book.train(i) else "无法升级：航行物资不足或已达上限。"
			if id.begins_with("claim:"):
				note="已领取 %d 航行物资。"%Logbook.BOUNTY[i] if book.claim(i) else "尚未完成，或已经领取。"
	buttons.clear()
	queue_redraw()

func draw_wishes(amount):
	var result=book.draw_wish(wish_pool,amount)
	if int(result.drawn)<=0:
		wish_message="对应心愿票不足。"
		return
	var rare=int(result.rare)
	var acquired=0
	var converted=0
	for i in rare:
		if wish_pool=="character":
			if builds[wish_target].soul<6:builds[wish_target].soul+=1;acquired+=1
			else:converted+=1
		else:
			if not builds[wish_target].signature:
				builds[wish_target].signature=true
				acquired+=1
				record_codex("weapons",wish_target)
			else:converted+=1
	var common=int(result.drawn)-rare
	var shards=common+converted*10
	book.data.inventory.wish_shards=int(book.data.inventory.get("wish_shards",0))+shards
	wish_message="抽取 %d 次：解锁 %d 个定向%s，重复转化 %d 次，获得 %d 相位余辉。当前保底 %d / 60。"%[result.drawn,acquired,"星核共鸣" if wish_pool=="character" else "专属武装",converted,shards,result.pity]
	if rare>0:save_builds()
	book.save()
	queue_redraw()

func exchange_wish_shards():
	if not book.consume("wish_shards",100):
		wish_message="相位余辉不足：兑换一张票需要 100 点。"
		return
	var ticket="character_tickets" if wish_pool=="character" else "weapon_tickets"
	book.data.inventory[ticket]=book.inventory_count(ticket)+1
	wish_message="已将 100 相位余辉兑换为一张%s许可。"%("星核共鸣" if wish_pool=="character" else "专属武装")
	book.save()
	queue_redraw()

func _unhandled_input(ev):
	var k=ev.keycode if ev is InputEventKey and ev.pressed and not ev.echo else 0
	var click=ev is InputEventMouseButton and ev.pressed and ev.button_index==MOUSE_BUTTON_LEFT
	var point=ev.position if click else Vector2.ZERO
	if page=="codex" and ev is InputEventMouseButton and ev.pressed and ev.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		var mouse=ev.position
		if codex_category=="monsters" and box(410,300,748,385).has_point(mouse):
			var entries=codex_entries()
			if not entries.is_empty():
				var skills=entries[clampi(codex_selected,0,entries.size()-1)].get("skill_labels",[])
				codex_skill_offset=clampi(codex_skill_offset+(-1 if ev.button_index==MOUSE_BUTTON_WHEEL_UP else 1),0,maxi(0,skills.size()-3))
				queue_redraw()
				return
	if confirm!="":
		if k==KEY_ESCAPE:act("close")
		elif k==KEY_ENTER:act("accept")
		elif click:
			if box(601,406,196,50).has_point(point):act("accept")
			elif box(399,406,183,50).has_point(point):act("close")
		return
	if page=="roster":
		super(ev)
		if page=="roster" and not panel:
			go(source)
		return
	if page=="battle":
		if not panel and (k==KEY_H or (click and box(230,695,202,44).has_point(point))):act("suspend");return
		var prev=muted
		super(ev)
		if muted!=prev:book.data.muted=muted;book.save()
		return
	if k==KEY_ESCAPE:
		act("exit" if page=="home" else "back")
		return
	if page=="home":
		if k==KEY_ENTER:act("ops" if book.data.checkpoint.is_empty() else "resume");return
		if k==KEY_C:act("roster");return
		if k==KEY_B:act("bag");return
		if k==KEY_W:act("wish");return
		if k==KEY_G:act("codex");return
	elif page=="ops" and k==KEY_ENTER:act("launch");return
	if click:
		for item in buttons:
			if item.r.has_point(point):
				act(item.id)
				return

func control(r,text,id,bright=false,enabled=true):
	if enabled:
		btn(r,text,bright)
		buttons.append({"r":r,"id":id})
	else:
		draw_rect(r,DARK)
		label(r.position.x+12,r.position.y+r.size.y*0.66,text,15,FADE)

func _draw():
	buttons.clear()
	if page=="roster":
		rect(0,0,1200,760,DARK)
		build_page()
	elif page=="battle":
		super()
		if not panel:control(box(230,695,202,44),"H    返回远征舱","suspend")
	else:
		rect(0,0,1200,760,DARK)
		var i=PAGES.find(page)
		label(39,48,"A / D",22,GOLD,true)
		line(Vector2(111,22),Vector2(111,54),FADE)
		label(130,47,"行星 X 远征    /    "+SUB[i],17,PAPER,true)
		label(852,46,"航行物资   %04d"%book.data.credits,17,GOLD,true)
		label(1030,46,"本地档案   01",15,MINT)
		line(Vector2(38,69),Vector2(1160,69),PLUM,2)
		if page=="home":home_page()
		else:
			label(43,119,"COMMAND DECK   /   "+SUB[i],14,MINT,true)
			label(41,176,SCENE_NAMES[i],40,CREAM,true)
			control(box(1008,103,150,45),"返回主菜单","back")
			match page:
				"ops":ops_page()
				"lab","tasks":growth_page()
				"archive":archive_page()
				"settings":settings_page()
				"result":result_page()
				"bag":bag_page()
				"wish":wish_page()
				"codex":codex_page()
		line(Vector2(40,704),Vector2(1160,704),PLUM,2)
		label(40,735,book.error if book.error!="" else (note if note!="" else "STELLAR DRIFT     /     行星 X 逐星航路"),14,RED if book.error!="" else PAPER)
		label(975,735,"远征版本     0.5",14,FADE)
	if confirm!="":modal()

func skyline():
	var r=box(40,100,741,420)
	draw_rect(r,Color("#172238"))
	for j in 54:
		var sx=roundf(52+fmod(j*129.4+clock*(18+j%4*7),711))
		var sy=roundf(109+fmod(j*57.61,365))
		rect(sx,sy,2 if j%5 else 3,2 if j%5 else 3,Color("#90a9bd",0.68))
	var origin=Vector2(402,310)
	var destination=Vector2(682,192)
	for dash in 14:
		var a=float(dash)/16.0
		line(origin.lerp(destination,a),origin.lerp(destination,a+0.035),Color(MINT,0.48),2)
	var star=destination
	for ray in 8:
		var direction=Vector2.from_angle(TAU*ray/8.0+clock*0.08)
		line(star-direction*5,star+direction*(26 if ray%2==0 else 17),Color(GOLD,0.74),2)
	ring(star,30,30,Color(GOLD,0.35),1)
	planet_x(origin)
	for ship in Space.SECTOR_COUNT:battleship(origin+Space.direction(ship)*Space.SHIP_ORBIT_RADIUS,ship,0.0)
	for j in 10:
		var point=Vector2(101+j*58,164+posmod(j*73,295))
		rect(point.x,point.y,3,3,Color("#a2bcc9",0.6))
	rect(61,125,192,29,INK)
	label(72,145,"AUTOPILOT   /   ROUTE 01",13,GOLD,true)
	label(68,231,"行星 X",53,CREAM,true)
	label(71,272,"自主航行 · 寻找新家园",23,PAPER)
	label(67,500,"当前编队    /    六艘轨道护航舰 · 自动索敌 · 星系补能",15,MINT,true)

func home_page():
	skyline()
	var cp=book.data.checkpoint
	rect(803,100,355,420,PAPER)
	label(829,141,"VOYAGE BOARD   /   星际远征简报",15,PLUM,true)
	label(828,207,"行星 X 自主航行中" if cp.is_empty() else "航段待续",32,INK,true)
	label(829,251,"航线星系    %d / 3"%(book.data.open+1),18,PLUM)
	label(829,290,"成功护航航段    %d 次"%book.data.wins,18,PLUM)
	label(829,312,"聚变补能    +%d%% 起航能量"%mini(60,book.data.get("route_refuels",0)*20),15,BLUE)
	var pending=0
	for i in 4:
		if not book.data.claimed[i] and book.progress(i)>=Logbook.TARGET[i]:pending+=1
	label(829,341,"待办星际委托    %d 项"%pending,18,PLUM)
	if cp.is_empty():
		label(829,389,"下一航段：恒星补能 · 搜索候居行星",16,PLUM)
		control(box(828,419,303,50),"选择目标星系       ENTER","ops",true)
	else:
		label(829,381,"%s   ·   第 %d 段航程检查点"%[Logbook.OPS[cp.op],cp.wave],16,PLUM)
		control(box(828,394,303,40),"继续航行       ENTER","resume",true)
		control(box(828,440,303,40),"改选目标星系","ops")
	control(box(828,484,146,30),"背包   ·   B","bag")
	control(box(984,484,147,30),"心愿   ·   W","wish",true)
	var names=["舰队整备","远航研发","星际委托","航行记录","系统参数","星海图鉴"]
	var tags=["FLEET","RESEARCH","ORDERS","LOG","SYSTEM","ARCHIVE"]
	var ids=["roster","lab","tasks","archive","settings","codex"]
	for j in 6:
		var r=box(40+j*188,545,180,116)
		draw_rect(r,PLUM.lightened(0.08) if r.has_point(get_local_mouse_position()) else PLUM)
		rect(r.position.x,545,180,3,[MINT,GOLD,RED,BLUE,FADE,Color("#d29a68")][j])
		label(r.position.x+12,579,"0%d   /   %s"%[j+1,tags[j]],12,MINT)
		label(r.position.x+12,630,names[j],21,CREAM,true)
		buttons.append({"r":r,"id":ids[j]})
	control(box(1023,665,135,32),"退出游戏","exit")

func ops_page():
	for i in 3:
		var r=box(42+i*377,221,360,256)
		draw_rect(r,PAPER if i==op else PLUM)
		var c=INK if i==op else CREAM
		label(r.position.x+20,264,"STAR SYSTEM  /  0%d"%(i+1),15,c)
		label(r.position.x+20,319,Logbook.OPS[i],32,c,true)
		label(r.position.x+20,361,["恒星风帆补能","碎屑带穿越","候居星球勘察"][i],18,c)
		control(box(r.position.x+18,402,324,50),"当前航段" if i==op else ("选择星系" if i<=book.data.open else "抵达前一星系后解锁"),"op%d"%i,i==op,i<=book.data.open)
	label(44,535,BRIEF[op],20,PAPER)
	label(44,572,"星系补能储备   /   六舰起航能量 +%d%%"%mini(60,book.data.get("route_refuels",0)*20),16,GOLD)
	label(44,597,"三波遭遇 · 第三波为旗舰战 · 航段起点自动保存 · 抵达奖励 %d 航行物资"%((op+1)*15),15,MINT)
	control(box(43,616,225,56),"整备六艘护航舰","roster")
	control(box(918,616,239,56),"编队起航     ENTER","launch",true)

func bag_page():
	var inventory=book.data.inventory
	var rows=[
		["character_exp","舰队经验储备","提升战舰等级"],
		["talent_manual","战术数据","升级程序与参数节点"],
		["relic_exp","战术挂载合金","强化舰载挂载"],
		["character_tickets","星核共鸣许可","提升战舰共鸣"],
		["weapon_tickets","武装许可","抽取专属武装"],
		["wish_shards","相位余辉","兑换对应池票券"]
	]
	for j in rows.size():
		var col=j%3
		var row=floori(j/3.0)
		var x=42+col*378
		var y=224+row*111
		draw_rect(box(x,y,360,96),PLUM)
		label(x+18,y+29,rows[j][1],17,MINT,true)
		label(x+18,y+63,_format_count(inventory.get(rows[j][0],0)),27,CREAM,true)
		label(x+177,y+62,rows[j][2],13,PAPER)
	label(43,473,"舰载挂载   /   %d 件"%inventory.get("relics",[]).size(),20,CREAM,true)
	label(43,496,"舰载挂载来自战斗遭遇；更换挂点后，原挂载会回到仓库。",14,MINT)
	var relics=inventory.get("relics",[])
	if relics.is_empty():label(43,552,"仓库里还没有额外挂载，旗舰战会保证掉落。",17,FADE)
	for j in mini(6,relics.size()):
		var item=relics[j]
		var y=515+j*30
		rect(42,y,1115,26,PLUM)
		label(56,y+19,"★%d   %s   +%d"%[item.get("stars",3),Kit.SLOT[int(item.get("slot",0))],item.get("level",0)],14,PAPER)
		var main_stat=str(item.get("main_stat","hp"))
		StatIcons.icon(self,main_stat,Vector2(334,y+13),7.0,GOLD)
		label(348,y+19,Kit.STAT.get(main_stat,"生命"),14,PAPER)
		label(838,y+19,"先锋" if int(item.get("set",0))==0 else "护航",14,GOLD)

func wish_page():
	var character_ticket=book.inventory_count("character_tickets")
	var weapon_ticket=book.inventory_count("weapon_tickets")
	var ticket=character_ticket if wish_pool=="character" else weapon_ticket
	var pity=int(book.data.wish.get(wish_pool,0))
	control(box(43,218,345,54),"星核共鸣池   ·   %d 票"%character_ticket,"wish_character",wish_pool=="character")
	control(box(405,218,345,54),"专属武装池   ·   %d 票"%weapon_ticket,"wish_weapon",wish_pool=="weapon")
	label(792,242,"保底   %d / 60"%pity,21,GOLD,true)
	label(43,311,"选择定向战舰",17,MINT,true)
	for i in Kit.COUNT:
		var col=i%3
		var row=floori(i/3.0)
		control(box(43+col*372,320+row*40,356,34),Kit.NAMES[i]+"   ·   "+Kit.ROLE[i],"wish_target_%d"%i,wish_target==i)
	var item_name=Kit.NAMES[wish_target]+" 的星核共鸣" if wish_pool=="character" else Kit.WEAPON[wish_target]
	var subline=""
	if wish_pool=="character":subline="当前 R%d / R6 · 重复获取后顺序解锁"%builds[wish_target].soul
	else:subline="已装配 · 重复转为相位余辉" if builds[wish_target].signature else "尚未装配 · 解锁专属协议与属性增益"
	draw_rect(box(43,408,1114,133),PLUM)
	label(67,448,"本期定向   /   "+item_name,24,CREAM,true)
	label(67,481,subline,17,PAPER)
	label(67,515,"普通抽取转为相位余辉；100 余辉可换本池许可，60 抽内必得定向物品。",15,GOLD)
	label(43,576,"许可   %d    ·    相位余辉   %s"%[ticket,_format_count(book.inventory_count("wish_shards"))],16,MINT)
	control(box(694,558,212,52),"许愿一次","wish_single",true,ticket>=1)
	control(box(925,558,232,52),"十连心愿","wish_ten",true,ticket>=10)
	control(box(43,558,230,52),"余辉 100 兑换许可","wish_exchange",true,book.inventory_count("wish_shards")>=100)
	label(43,628,"许可   %d    ·    相位余辉   %s"%[ticket,_format_count(book.inventory_count("wish_shards"))],15,MINT)
	if wish_message!="":label(43,662,wish_message,15,CREAM,true)
	else:label(43,662,"星核共鸣池与专属武装池分别累计保底；换池后各自进度保留。",14,FADE)

func codex_entries():return Codex.entries(codex_category)

func codex_recorded(category,item):
	return book.data.codex.get(category,[]).has(str(item.get("id","")))

func codex_progress(category):
	var count=0
	for item in Codex.entries(category):
		if codex_recorded(category,item):count+=1
	return count

func relic_owned_count(set_id):
	var count=0
	for build in builds:
		for relic in build.get("relics",[]):
			if int(relic.get("set",-1))==set_id:count+=1
	for relic in book.data.inventory.get("relics",[]):
		if int(relic.get("set",-1))==set_id:count+=1
	return count

func codex_page():
	var categories=["monsters","weapons","relics"]
	var names=["外来威胁","舰载武装","战术挂载"]
	for j in 3:control(box(43+j*178,220,168,43),names[j],"codex_"+categories[j],codex_category==categories[j])
	var entries=codex_entries()
	if entries.is_empty():return
	codex_selected=clampi(codex_selected,0,entries.size()-1)
	label(43,286,"收录条目    %d / %d"%[codex_progress(codex_category),entries.size()],16,MINT,true)
	label(426,286,"档案详目",16,MINT,true)
	var entry_step=58 if entries.size()>4 else 80
	for j in entries.size():
		var item=entries[j]
		var y=300+j*entry_step
		var card_height=entry_step-8
		var r=box(43,y,350,card_height)
		var active=j==codex_selected
		draw_rect(r,MINT.darkened(0.42) if active else PLUM)
		rect(r.position.x,y,3,card_height,GOLD if active else (MINT if codex_recorded(codex_category,item) else FADE))
		label(58,y+24,item.name,16,CREAM,true)
		var state_text="已收录" if codex_recorded(codex_category,item) else ("待遭遇" if codex_category=="monsters" else "待获取")
		label(58,y+44,item.rank+"    ·    "+state_text,11,MINT if codex_recorded(codex_category,item) else FADE)
		buttons.append({"r":r,"id":"codex_item_%d"%j})
	var item=entries[codex_selected]
	var detail=box(410,300,748,385)
	draw_rect(detail,PAPER)
	var tone=RED if codex_category=="monsters" else (MINT if codex_category=="weapons" else (GOLD if int(item.id)==0 else BLUE))
	rect(410,300,748,4,tone)
	codex_stamp(codex_category,codex_selected,Vector2(1064,378))
	label(440,342,item.name,28,INK,true)
	label(440,370,item.rank+"    ·    "+("已收录" if codex_recorded(codex_category,item) else ("尚未遭遇" if codex_category=="monsters" else "尚未获取")),15,PLUM)
	codex_paragraph(440,400,item.description,40,14,PLUM,18,2)
	if codex_category=="monsters":
		var stats=[["hp","耐久",item.hp_label],["defense","装甲",str(item.armor)],["speed","航速",str(item.speed)],["break_efficiency","韧性",str(item.toughness)]]
		for j in 4:
			var x=440+j*151
			draw_rect(box(x,438,139,46),PAPER.darkened(0.08))
			StatIcons.icon(self,stats[j][0],Vector2(x+16,454),7.0,FADE)
			label(x+29,459,stats[j][1],12,FADE)
			label(x+10,479,str(stats[j][2]),13,INK,true)
		label(440,497,"抗性",13,INK,true)
		var resist_keys=["physical","fire","lightning","light","wind"]
		var resist_labels=["物理","热能","电磁","光束","风压"]
		for j in resist_keys.size():
			var x=440+j*117
			var resist_color=FADE if j==0 else Elements.COLOR[resist_keys[j]]
			StatIcons.icon(self,"resist_"+resist_keys[j],Vector2(x+9,516),7.0,resist_color)
			label(x+24,519,"%d%%"%roundi(float(item.resistances.get(resist_keys[j],0.0))*100),12,INK,true)
			label(x,536,resist_labels[j],10,FADE)
		StatIcons.icon(self,"attack",Vector2(448,553),6.0,INK)
		label(460,557,"攻击 %d"%item.attack,12,PLUM)
		StatIcons.icon(self,"break_efficiency",Vector2(538,553),6.0,INK)
		label(550,557,"抗破韧 %s"%item.break_resist_label,12,PLUM)
		label(640,557,item.drop,12,PLUM)
		if item.get("kind","")=="asteroid":
			label(440,579,"引力轨迹 · 无智能与主动技能；接触行星后造成 %d 点基础撞击伤害"%item.attack,12,INK)
			label(440,598,"可被舰队火力击碎 · 不掉落舰载挂载",12,PLUM)
		else:
			label(440,579,"常规炮击 · 接近行星后攻击；旗舰每 2 秒重复齐射",12,INK)
			label(440,598,"被动协议 · "+item.trait,12,PLUM)
		var skill_count=item.skill_labels.size()
		var skill_start=mini(codex_skill_offset,maxi(0,skill_count-3))
		label(440,619,"战术程序 %d 项 · 滚轮查看  %d–%d"%[skill_count,mini(skill_start+1,skill_count),mini(skill_start+3,skill_count)],11,FADE)
		for row in mini(3,maxi(0,skill_count-skill_start)):
			label(440,640+row*17,item.skill_labels[skill_start+row],11,PLUM)
	elif codex_category=="weapons":
		label(440,465,"适配战舰   %s     ·     主属性   %s     ·     类型   %s"%[item.owner,item.element,item.type],16,INK,true)
		draw_rect(box(440,489,570,3),Color(FADE,0.35))
		label(440,521,"专属武装协议",15,PLUM,true)
		codex_paragraph(440,550,item.passive,35,16,INK,23,2)
		label(440,618,"武装池获取   ·   %s"%("已装配" if builds[codex_selected].signature else "尚未装配"),14,PLUM)
	elif codex_category=="relics":
		label(440,466,"套装效果",16,INK,true)
		label(440,497,"2 件   "+item.two_piece,15,PLUM)
		label(440,524,"4 件   "+item.four_piece,15,PLUM)
		label(440,565,"部位一览",15,INK,true)
		for j in 5:
			var x=440+j*126
			rect(x+9,585,16,16,tone)
			rect(x+13,589,8,8,PAPER)
			label(x+31,598,Codex.PARTS[j],13,PLUM)
		label(440,639,"已持有 %d 件    ·    随机主参数    ·    战斗掉落，3—5 星"%relic_owned_count(int(item.id)),14,PLUM)

func codex_stamp(category,index,p):
	rect(p.x-58,p.y-52,116,104,Color(INK,0.10))
	ring(p,51,51,Color(PAPER,0.8),1.4)
	if category=="monsters":
		thought(p,index,clock,0,index)
	elif category=="weapons":
		var accent=UNIFORMS[index]
		rect(p.x-28,p.y-28,56,56,Color(PLUM,0.9))
		ring(p,34,34,Color(accent,0.75),2)
		match index:
			0:
				line(p+Vector2(-23,-9),p+Vector2(21,-9),CREAM,5)
				line(p+Vector2(-22,2),p+Vector2(21,2),GOLD,4)
				line(p+Vector2(-11,7),p+Vector2(-17,24),INK,5)
			1:
				ring(p,22,22,MINT,4)
				line(p+Vector2(-6,15),p+Vector2(8,-1),CREAM,4)
				line(p+Vector2(8,-1),p+Vector2(1,-3),CREAM,4)
				line(p+Vector2(8,-1),p+Vector2(9,6),CREAM,4)
			2:
				line(p+Vector2(-25,0),p+Vector2(23,0),BLUE,8)
				line(p+Vector2(-24,0),p+Vector2(21,0),CREAM,2)
				ring(p+Vector2(0,0),12,12,Color(BLUE,0.8),2)
			3:
				ring(p,27,27,BLUE,3)
				for j in 4:line(p+Vector2(-18+j*8,-13),p+Vector2(-18+j*8,13),Color(CREAM,0.75),2)
			4:
				poly([p+Vector2(-25,-8),p+Vector2(18,-8),p+Vector2(27,0),p+Vector2(18,8),p+Vector2(-25,8)],accent)
				line(p+Vector2(-10,-18),p+Vector2(7,-9),CREAM,2)
				line(p+Vector2(-10,18),p+Vector2(7,9),CREAM,2)
			5:
				for j in 3:ring(p,15+j*6,15+j*6,Color(accent,0.8-j*0.16),2)
				rect(p.x-4,p.y-4,8,8,CREAM)
	else:
		var accent=GOLD if index==0 else BLUE
		rect(p.x-28,p.y-28,56,56,Color(PLUM,0.9))
		ring(p,29,29,Color(accent,0.9),2)
		for j in 5:
			var angle=TAU*j/5.0-PI/2
			var dot=p+Vector2(cos(angle),sin(angle))*21
			rect(dot.x-2,dot.y-2,5,5,Color(accent,0.9))
		line(p+Vector2(-14,0),p+Vector2(14,0),CREAM,2)

func codex_paragraph(x,y,content,width,size,color,line_height,max_lines):
	var value=str(content)
	for row in max_lines:
		var start=row*width
		if start>=value.length():return
		label(x,y+row*line_height,value.substr(start,width),size,color)

func growth_page():
	var lab=page=="lab"
	label(43,210,"局外永久升级，只对新行动生效。每项最高三级。" if lab else "委托进度随行动结算更新，每项奖励限领一次。",17,PAPER)
	for j in (3 if lab else 4):
		var y=240+j*103
		rect(42,y,1116,88,PLUM)
		label(61,y+36,("研发  " if lab else "委托  ")+"0%d"%(j+1),16,MINT)
		label(178,y+38,Logbook.LAB[j] if lab else Logbook.CONTRACTS[j],22,CREAM,true)
		label(178,y+68,Logbook.EFFECT[j] if lab else "奖励：%d 航行物资"%Logbook.BOUNTY[j],15,PAPER)
		if lab:
			var lv=book.data.lab[j]
			label(708,y+49,"等级   %d / 3"%lv,17,GOLD)
			control(box(897,y+19,235,50),"已满级" if lv>=3 else "升级  ·  %d 物资"%book.cost(j),"lab:%d"%j,true,lv<3 and book.data.credits>=book.cost(j))
		else:
			var done=book.data.claimed[j]
			var p=mini(book.progress(j),Logbook.TARGET[j])
			label(705,y+49,"%d / %d"%[p,Logbook.TARGET[j]],18,GOLD)
			control(box(897,y+19,235,50),"已领取" if done else ("领取物资" if p==Logbook.TARGET[j] else "进行中"),"claim:%d"%j,true,not done and p==Logbook.TARGET[j])

func archive_page():
	label(43,217,"远征 %d     星系抵达 %d     已清除目标 %d     /     最近八段航程"%[book.data.runs,book.data.wins,book.data.kills],18,MINT)
	if book.data.history.is_empty():label(43,322,"还没有航行记录。完成首次星系护航后，这里会记录结果。",22,PAPER)
	for i in book.data.history.size():
		var r=book.data.history[i]
		var y=249+i*52
		rect(42,y,1116,47,PLUM)
		label(60,y+30,r.date,16,PAPER)
		label(236,y+30,Logbook.OPS[r.op],18,CREAM,true)
		label(471,y+30,"已抵达" if r.win else "航行受阻",17,MINT if r.win else RED)
		label(602,y+30,"第 %d 波     清除 %d     行星耐久 %d"%[r.wave,r.kills,r.hp],15,PAPER)
		label(982,y+30,"+%d 物资"%r.reward,17,GOLD)

func settings_page():
	for j in 3:rect(42,241+j*107,1116,86,PLUM)
	label(69,294,"战斗音效",22,CREAM,true)
	control(box(855,258,276,48),"已静音" if muted else "已开启","mute")
	label(69,400,"音效音量",22,CREAM,true)
	control(box(853,365,66,48),"－","minus")
	label(941,397,"%d%%"%book.data.volume,18,GOLD)
	control(box(1065,365,66,48),"＋","plus")
	label(69,507,"默认战斗速度",22,CREAM,true)
	control(box(855,472,276,48),"×%d    点击切换"%book.data.speed,"speed")
	label(43,619,"设置自动保存。战斗中可用 F 临时切换倍速，M 切换静音。",17,MINT)

func result_page():
	if report.is_empty():return
	var outcome="发现候居行星" if report.get("habitable",false) else ("星系护航完成 · 已补充聚变能" if report.win else "行星 X 航行受阻")
	label(43,241,"%s     /     %s"%[Logbook.OPS[report.op],outcome],30,CREAM,true)
	label(44,289,"第 %d 波    ·    清除 %d 个目标    ·    行星耐久 %d    ·    航行物资 +%d"%[report.wave,report.kills,report.hp,report.reward],18,GOLD)
	if report.win:label(44,317,"星系补能完成：下一次起航能量储备 +%d%%（上限 60%%）。"%mini(60,book.data.get("route_refuels",0)*20),16,MINT)
	for i in Kit.COUNT:
		var y=322+45*i
		label(44,y+25,Kit.NAMES[i],18,PAPER)
		var max_d=maxi(1,report.dmg.max())
		rect(145,y+12,620*report.dmg[i]/float(max_d),12,UNIFORMS[i])
		label(797,y+26,"%d 火力"%report.dmg[i],17,MINT)
		label(944,y+26,"终结技 %d 次"%report.ults[i],15,PAPER)
	control(box(44,612,225,54),"查看委托","tasks",true)
	control(box(283,612,225,54),"远航研发","lab")
	control(box(924,612,232,54),"再次部署","ops")

func modal():
	rect(0,0,1200,760,Color(DARK,0.90))
	rect(354,260,492,237,PLUM)
	label(382,319,{"exit":"退出游戏？","replace":"替换已有航段？","suspend":"返回远征舱？"}[confirm],29,CREAM,true)
	label(382,364,{"exit":"本机档案仍会保留。","replace":"旧航段检查点将被新远征覆盖。","suspend":"下次继续时会从当前遭遇波次起点重新开始。"}[confirm],16,PAPER)
	btn(box(399,406,183,50),"取消    ESC")
	btn(box(601,406,196,50),"确定    ENTER",true)
