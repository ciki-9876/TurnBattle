extends "res://defense.gd"

const Logbook=preload("res://station_log.gd")
const Codex=preload("res://codex_data.gd")
const StatIcons=preload("res://stat_icons.gd")
const Monsters=preload("res://monster_data.gd")
const SCENE_NAMES=["星际中枢","巡航与讨伐","舰队研发","星际委托","航行记录","系统参数","战斗复盘","战舰仓库","舰核共鸣","星海图鉴","舰队编成","航行漫画"]
const PAGES=["home","ops","lab","tasks","archive","settings","result","bag","wish","codex","formation","comics"]
const SUB=["DEEP SPACE HUB","PATROL / HUNT","FLEET RESEARCH","STAR ORDERS","VOYAGE LOG","SYSTEM","BATTLE DEBRIEF","FLEET BAY","CORE RESONANCE","STELLAR ARCHIVE","FLEET FORMATION","VOYAGE COMICS"]
const BRIEF=["恒星风帆可为行星 X 补充聚变能；舰队同步扫描宜居星体。","行星 X 穿越高密度碎屑带：敌方耐久 +22%，增援间隔缩短 8%。","航线抵达澄海星域：敌方耐久 +45%，扫描候居星球。"]
const COMICS={
	"prologue":[["漂泊者：行星 X 的旅程","恒星熄灭的那一天，行星 X 离开了故乡轨道。它将穿过漫长星海，寻找能够安居的恒星系。"],["中枢：能源储备只够维持航行。","沿途的恒星风帆可以补充聚变能，但无人星域也有被吸引来的碎石与未知信号。"],["漂泊者：先让护航舰守住行星。","目前只有烈隼号响应。它会自动索敌；指挥官可以在舰载能量充满时手动释放终结技。"]],
	"first_battle":[["中枢：外来目标正在逼近。","舰载火力会自动攻击射程内的威胁。敌人靠近行星后会造成撞击或炮击伤害。"],["漂泊者：我看到能量槽亮起了。","点击下方对应战舰头像释放终结技。守住行星，战斗结束后可以检查掉落与结算。"],["中枢：首轮警报解除。","接下来先升级烈隼号、装配挂载，再校准专属武装。不同系统使用各自的养成材料。"]],
	"rescue":[["救援信标：这里是鸣雷号。","护航舰队不必依赖单舰作战。新增战舰会独立输出技能，耐久与装甲则共同由行星 X 承担。"],["中枢：舰队整备已开放。","最多编入六艘战舰。改变编成会同时改变火力覆盖与行星的承伤能力。"],["漂泊者：巡航补给与讨伐行动，目标不同。","巡航面对较低压力的敌人，重复获取养成材料和挂载；讨伐要求完整编队，并以旗舰为最终目标。"]],
	"spectrum":[["扫描员：敌群的外壳带有元素抗性。","档案会显示物理与各元素抗性。高抗性会削弱相应伤害，编队的元素配置会影响战斗效率。"],["中枢：巡航回报稳定，但目标也会变化。","每次巡航可以选择经验、战术数据或挂载合金作为额外补给。"],["漂泊者：根据敌人调整舰队，再出航。","编成中的战舰可以从已救援名单里选择。最多六舰；尚未救援的战舰不会参与战斗。"]],
	"flagship":[["远端信号：旗舰正在集结舰群。","讨伐行动共三波，最后一波将遭遇旗舰。敌方技能由冷却控制，会覆盖多条航路或随机弹射。"],["中枢：失败也会留下战斗记录。","确认旗舰的技能、抗性与路径机制，准备好六舰编队后再进入。首次击破会提供高阶挂载与强化材料。"],["漂泊者：行星 X 不会停下。","巡航是稳定成长的日常循环，讨伐是阶段目标。补给、调整、再挑战，直到找到新的家园。"]]
}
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
var patrol_focus="experience"
var comic_episode=""
var comic_panel=0
var comic_return="home"
var pending_comic=""

func _ready():
	super()
	book.load_local()
	var old_tutorial_flags=book.data.get("tutorial_flags",{})
	if old_tutorial_flags is Dictionary and (old_tutorial_flags.has("hunt_recovery") or old_tutorial_flags.has("hunt_retry_ready")):
		old_tutorial_flags.erase("hunt_recovery")
		old_tutorial_flags.erase("hunt_retry_ready")
		book.save()
	if book.is_new_profile:
		initialize_fresh_profile()
		open_comic("prologue","home")
	else:
		builds=normalize_builds(builds)
		owned_ship_ids=book.data.unlocked_ships.duplicate()
		formation_ids=book.current_formation()
		if not book.data.checkpoint.is_empty():
			battle_mode=str(book.data.checkpoint.get("mode","patrol"))
			if battle_mode!="hunt":patrol_focus=str(book.data.checkpoint.get("focus","experience"))
		elif int(book.data.tutorial_step)<2:
			battle_mode="tutorial"
		else:
			battle_mode="patrol"
	if not ship_is_owned(selected):selected=owned_ship_ids[0] if not owned_ship_ids.is_empty() else 0
	muted=book.data.muted
	volume()
	if sync_codex():book.save()
	if not book.is_new_profile and book.data.get("pending_comic","")!="":
		open_comic(str(book.data.pending_comic),"home")

func initialize_fresh_profile():
	builds=Kit.fresh_builds()
	selected=0
	selected_talent="basic"
	selected_relic_slot=0
	selected_bag_relic=""
	relic_bag_offset=0
	battle_mode="tutorial"
	op=0
	owned_ship_ids=[0]
	formation_ids=[0]
	book.data=Logbook.DEFAULT_DATA.duplicate(true)
	book.data.unlocked_ships=[0]
	book.data.formation=[0]
	book.data.inventory.character_tickets=0
	book.data.inventory.weapon_tickets=0
	book.data.inventory.relics=[]
	for relic in Kit.defaults()[0].relics:book.data.inventory.relics.append(relic.duplicate(true))
	book.data.pending_comic="prologue"
	muted=false
	rate=1
	volume()
	comic_episode=""
	comic_panel=0
	comic_return="home"
	wish_pool="character"
	wish_target=0
	patrol_focus="experience"
	codex_category="monsters"
	codex_selected=0
	codex_skill_offset=0
	reserve=[]
	report={}
	sim=Core.new()
	panel=false
	freeze=false
	pause_menu=false
	confirm=""
	note=""
	message=""
	wish_message=""
	buttons.clear()
	save_progress()

func restart_from_scratch():
	confirm=""
	if not book.clear_local([build_save_path]):
		note=book.error
		return
	initialize_fresh_profile()
	open_comic("prologue","home")

func onboarding_step():
	if str(book.data.get("phase","training"))=="loop" or int(book.data.get("tutorial_step",0))>=99:return "complete"
	if int(book.data.get("tutorial_step",0))<2:return "trial"
	var flags=book.data.get("tutorial_flags",{})
	if not bool(flags.get("level",false)):return "level"
	if not bool(flags.get("relic",false)):return "relic"
	if not bool(flags.get("weapon",false)):return "weapon"
	if not book.story_seen("rescue"):return "rescue"
	if not book.data.get("hunt_unlocks",[]).has("flagship"):return "patrol"
	if not book.story_seen("flagship"):return "briefing"
	return "complete"

func is_onboarding():return onboarding_step()!="complete"

func patrol_lesson_rank():
	if not is_onboarding():return -1
	return clampi(int(book.data.get("patrol_clears",0)),0,2)

func advance_onboarding():
	if not book.data.checkpoint.is_empty():deploy(true);return
	match onboarding_step():
		"trial":
			battle_mode="tutorial"
			formation_ids=[0]
			op=0
			deploy()
		"level","relic":
			source=page
			page="roster"
			panel=true
			panel_page="attributes" if onboarding_step()=="level" else "relics"
			selected=0
			selected_relic_slot=0
			selected_bag_relic=""
			buttons.clear()
		"weapon":open_guided_weapon_pool()
		"rescue":open_comic("rescue","home")
		"patrol":
			battle_mode="patrol"
			op=0
			patrol_focus="experience"
			deploy()
		"briefing":open_comic("flagship","home")
		_:go("ops")
	queue_redraw()

func open_guided_weapon_pool():
	wish_pool="weapon"
	wish_target=0
	wish_message=""
	page="wish"
	buttons.clear()
	queue_redraw()

func equip_guided_relic():
	var equipped={}
	for relic in builds[0].get("relics",[]):
		if int(relic.get("slot",-1))==0:equipped=relic;break
	if not equipped.is_empty():
		book.set_tutorial_flag("relic",true)
		book.save()
		progress_training()
		open_guided_weapon_pool()
		return
	var items=bag_relics()
	var chosen={}
	for relic in items:
		if int(relic.get("slot",-1))!=0:continue
		if chosen.is_empty() or int(relic.get("stars",0))>int(chosen.get("stars",0)):chosen=relic
	if chosen.is_empty():
		chosen=Kit.defaults()[0].relics[0].duplicate(true)
		book.add_relic(chosen)
	if equip_bag_relic(str(chosen.get("id","")),0):
		open_guided_weapon_pool()
	else:
		note="初始挂载暂时无法装配，请重试。"

func start_guided_panel_action():
	match onboarding_step():
		"level":level_character()
		"relic":equip_guided_relic()
	queue_redraw()

func guided_development_page():
	var step=onboarding_step()
	var build=builds[0]
	draw_rect(box(0,0,1200,760),DARK)
	label(42,48,"行星 X 远征  /  主线整备",17,PAPER,true)
	line(Vector2(38,69),Vector2(1160,69),PLUM,2)
	var card=box(95,124,1010,552)
	draw_rect(card,PLUM)
	rect(95,124,1010,5,MINT if step=="level" else GOLD)
	var ship_center=Vector2(334,347)
	for orbit in 3:ring(ship_center,100+orbit*24,53+orbit*16,Color(UNIFORMS[0],0.40-orbit*0.08),1.5)
	battleship(ship_center,0,clock)
	label(154,518,"烈隼号",29,CREAM,true)
	label(154,548,"唯一出战战舰",15,MINT)
	if step=="level":
		label(575,205,"战舰升级",16,MINT,true)
		label(575,264,"烈隼号 · Lv.%d → Lv.%d"%[int(build.level),mini(Kit.CHARACTER_LEVEL_CAP,int(build.level)+10)],29,CREAM,true)
		var cost=(mini(Kit.CHARACTER_LEVEL_CAP,int(build.level)+10)-int(build.level))*100
		draw_rect(box(575,290,444,94),Color("#202d42"))
		StatIcons.icon(self,"attack",Vector2(608,324),12,GOLD)
		label(631,330,"提升火力与行星承伤",18,PAPER)
		StatIcons.icon(self,"hp",Vector2(608,358),12,MINT)
		label(631,364,"消耗舰队经验  %s"%_format_count(cost),16,PAPER)
		label(575,430,"经验材料已备好，升级后立即进入下一步。",16,FADE)
		control(box(448,570,304,58),"升级烈隼号","guided_level",true,material_count("character_exp")>=cost)
	else:
		var relic={}
		for item in bag_relics():
			if int(item.get("slot",-1))==0 and (relic.is_empty() or int(item.get("stars",0))>int(relic.get("stars",0))):relic=item
		if relic.is_empty():relic=Kit.defaults()[0].relics[0]
		var stat=str(relic.get("main_stat","hp"))
		label(575,205,"初始挂载",16,MINT,true)
		label(575,264,"为烈隼号装配推荐挂载",27,CREAM,true)
		draw_rect(box(575,290,444,117),Color("#202d42"))
		ring(Vector2(625,347),26,26,Color(GOLD,0.82),2)
		StatIcons.icon(self,stat,Vector2(625,347),13,GOLD)
		label(670,333,"★%d  ·  %s"%[int(relic.get("stars",3)),Kit.SLOT[0]],17,PAPER,true)
		label(670,367,"%s  +%s"%[Kit.STAT.get(stat,"生命"),Kit.relic_main_value(relic)],16,MINT)
		label(575,449,"装配后会自动前往专属武装校准。",16,FADE)
		control(box(448,570,304,58),"装配推荐挂载","guided_relic",true)

func open_comic(episode,return_to="home"):
	if not COMICS.has(str(episode)):return
	comic_episode=str(episode)
	comic_panel=0
	comic_return=return_to
	page="comics"
	buttons.clear()
	queue_redraw()

func finish_comic():
	if comic_episode!="":book.set_story_flag(comic_episode,true)
	if str(book.data.get("pending_comic",""))==comic_episode:book.data.pending_comic=""
	var finished=comic_episode
	comic_episode=""
	comic_panel=0
	if finished=="prologue":book.data.tutorial_step=maxi(1,int(book.data.tutorial_step))
	book.save()
	if finished=="rescue":
		book.data.phase="strategy"
		book.data.tutorial_step=maxi(4,int(book.data.tutorial_step))
		book.save()
	if finished=="flagship":
		book.data.phase="proficient"
		book.save()
	if finished=="spectrum" and book.data.hunt_unlocks.has("flagship") and not book.story_seen("flagship"):
		book.data.pending_comic="flagship"
		book.save()
		open_comic("flagship","home")
		return
	if comic_return=="launch_hunt":
		page="ops"
		battle_mode="hunt"
		deploy()
	else:
		page=comic_return
	if finished=="first_battle":progress_training()
	buttons.clear()
	queue_redraw()

func progress_training():
	if int(book.data.tutorial_step)<2:return
	var flags=book.data.tutorial_flags
	if not (bool(flags.get("level",false)) and bool(flags.get("relic",false)) and bool(flags.get("weapon",false))):return
	if book.story_seen("rescue") or str(book.data.get("pending_comic",""))!="":return
	book.unlock_ship(1)
	owned_ship_ids=book.data.unlocked_ships.duplicate()
	builds[1]=Kit.defaults()[1]
	formation_ids=[0,1]
	book.set_formation(formation_ids)
	book.data.phase="strategy"
	book.data.pending_comic="rescue"
	book.save()
	save_progress()
	open_comic("rescue","home")

func level_character():
	var before=int(builds[selected].get("level",1))
	super()
	if selected==0 and int(builds[selected].get("level",1))>before and int(book.data.tutorial_step)>=2:
		book.set_tutorial_flag("level",true)
		book.save()
		progress_training()

func choose_battle_mode(mode_id):
	if mode_id not in ["patrol","hunt"]:return
	if mode_id=="patrol" and int(book.data.tutorial_step)<2:
		battle_mode="tutorial"
		return
	if mode_id=="hunt" and not book.data.hunt_unlocks.has("flagship"):
		message="完成三次巡航救援后，讨伐行动开放。"
		return
	battle_mode=mode_id
	if mode_id=="hunt":op=2

func battle_focus():
	return "flagship" if battle_mode=="hunt" else patrol_focus

func launch_selected_mission():
	if not book.data.checkpoint.is_empty():confirm="replace";return
	if battle_mode=="hunt":
		if not book.data.hunt_unlocks.has("flagship"):message="讨伐尚未开放。";return
		if formation_ids.size()<Kit.FORMATION_LIMIT:message="讨伐要求编入六艘战舰；请在舰队编成页补足。";return
		if not book.story_seen("flagship"):
			book.data.pending_comic="flagship"
			book.save()
			open_comic("flagship","launch_hunt")
			return
		op=2
	else:
		if int(book.data.tutorial_step)<2:
			battle_mode="tutorial"
			formation_ids=[0]
		else:battle_mode="patrol"
	deploy()

func unlock_story_ships():
	var clear_count=int(book.data.patrol_clears)
	var newly=[]
	if clear_count>=1:newly.append_array([2,3])
	if clear_count>=2:newly.append_array([4,5])
	if clear_count>=3:newly.append_array([6,7])
	for id in newly:
		if book.unlock_ship(id):
			builds[id]=Kit.defaults()[id]
			record_codex("weapons",id)
			if formation_ids.size()<Kit.FORMATION_LIMIT:formation_ids.append(id)
	owned_ship_ids=book.data.unlocked_ships.duplicate()
	if clear_count>=1 and not book.story_seen("spectrum") and str(book.data.get("pending_comic",""))=="":
		book.data.pending_comic="spectrum"
	if clear_count>=3:
		book.data.hunt_unlocks=["flagship"]
		book.data.phase="proficient"
		if not book.story_seen("flagship") and str(book.data.get("pending_comic",""))=="":
			if book.story_seen("spectrum"):book.data.pending_comic="flagship"
	book.set_formation(formation_ids)
	save_progress()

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
		if not current.is_empty():builds[selected].relics.erase(current)
		builds[selected].relics.append(chosen.duplicate(true))
		items.remove_at(index)
		if not current.is_empty():items.append(current)
		book.data.inventory.relics=items
		if selected==0 and int(book.data.tutorial_step)>=2:book.set_tutorial_flag("relic",true)
		book.save()
		progress_training()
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
		battle_mode=str(cp.get("mode","patrol"))
		patrol_focus=str(cp.get("focus","experience"))
		var saved_ids=cp.get("ship_ids",[])
		if saved_ids is Array and not saved_ids.is_empty():formation_ids=saved_ids.duplicate()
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
		book.checkpoint(sim,op,builds,battle_focus())
	page="battle"
	confirm=""
	buttons.clear()

func leave_battle():
	builds=reserve.duplicate(true)
	sim=Core.new()
	panel=false
	freeze=false
	pause_menu=false
	page="home"
	confirm=""
	buttons.clear()

func exit_to_voyage_hub():
	act("suspend")

func _process(dt):
	if page=="battle" and confirm=="":
		var old_wave=sim.wave
		super(dt)
		if sim.wave!=old_wave and sim.state=="fight":book.checkpoint(sim,op,builds,battle_focus())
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
		if sim.state in ["won","lost"] and ult_shots.is_empty():
			var completed_mode=sim.mode
			report=book.settle(sim,op,battle_focus())
			if completed_mode=="tutorial" and sim.state=="won":
				battle_mode="patrol"
				book.data.pending_comic="first_battle"
				book.save()
			elif completed_mode=="patrol" and sim.state=="won":unlock_story_ships()
			elif completed_mode=="hunt" and sim.state=="won":
				book.set_story_flag("first_hunt",true)
				book.data.phase="loop"
				book.save()
			leave_battle()
			page="result"
	else:
		clock+=dt
		queue_redraw()

func go(dest):
	if page=="comics" and dest!="comics":comic_episode=""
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
		"guided_next":advance_onboarding()
		"ops":
			if is_onboarding():advance_onboarding();return
			battle_mode="tutorial" if int(book.data.tutorial_step)<2 else "patrol"
			go(id)
		"lab","tasks","archive","settings","bag","wish","codex","formation","comics":
			if id=="comics":comic_episode=""
			go(id)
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
			if is_onboarding():advance_onboarding()
			else:launch_selected_mission()
		"open_hunt":
			battle_mode="hunt"
			go("ops")
		"resume":deploy(true)
		"mode_patrol":choose_battle_mode("patrol")
		"mode_hunt":choose_battle_mode("hunt")
		"focus_experience":patrol_focus="experience"
		"focus_tactics":patrol_focus="tactics"
		"focus_relic":patrol_focus="relic"
		"op0","op1","op2":op=int(id.right(1))
		"story_next":
			if comic_episode=="":
				if str(book.data.get("pending_comic",""))!="":open_comic(str(book.data.pending_comic),"home")
				else:open_comic("prologue","comics")
			elif comic_panel+1<COMICS[comic_episode].size():comic_panel+=1
			else:finish_comic()
		"story_skip":finish_comic()
		"comic_replay_0","comic_replay_1","comic_replay_2","comic_replay_3","comic_replay_4":
			var episode_ids=["prologue","first_battle","rescue","spectrum","flagship"]
			open_comic(episode_ids[int(id.right(1))],"comics")
		"formation_toggle_0","formation_toggle_1","formation_toggle_2","formation_toggle_3","formation_toggle_4","formation_toggle_5","formation_toggle_6","formation_toggle_7":
			var ship_id=int(id.right(1))
			if ship_is_owned(ship_id):
				if formation_ids.has(ship_id):
					if formation_ids.size()>1:formation_ids.erase(ship_id)
				elif formation_ids.size()<Kit.FORMATION_LIMIT:formation_ids.append(ship_id)
				book.set_formation(formation_ids)
		"pending_story":
			var episode=str(book.data.get("pending_comic",""))
			if episode!="":open_comic(episode,"result" if report.size()>0 else "home")
		"suspend":confirm="suspend"
		"clear_save":confirm="clear_save"
		"accept":
			match confirm:
				"replace":
					book.data.checkpoint={}
					book.save()
					deploy()
				"suspend":leave_battle()
				"exit":get_tree().quit()
				"clear_save":restart_from_scratch()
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
		"wish_target_0","wish_target_1","wish_target_2","wish_target_3","wish_target_4","wish_target_5","wish_target_6","wish_target_7":
			var target=int(id.right(1))
			if ship_is_owned(target):wish_target=target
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
	if wish_pool=="weapon" and wish_target==0 and acquired>0 and int(book.data.tutorial_step)>=2:
		book.set_tutorial_flag("weapon",true)
	book.save()
	progress_training()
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
	if page=="roster" and onboarding_step() in ["level","relic"]:
		if k==KEY_ESCAPE:
			panel=false
			go(source)
		elif k in [KEY_ENTER,KEY_SPACE] or (click and box(448,570,304,58).has_point(point)):
			start_guided_panel_action()
		return
	if page=="roster":
		super(ev)
		if page=="roster" and not panel:
			go(source)
		return
	if page=="battle":
		var prev=muted
		super(ev)
		if muted!=prev:book.data.muted=muted;book.save()
		return
	if page=="comics" and k in [KEY_ENTER,KEY_SPACE]:
		act("story_next")
		return
	if k==KEY_ESCAPE:
		act("exit" if page=="home" else "back")
		return
	if page=="home":
		if k==KEY_ENTER:act("guided_next" if is_onboarding() else ("ops" if book.data.checkpoint.is_empty() else "resume"));return
		if not is_onboarding():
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
	var guided=is_onboarding()
	if page=="roster":
		rect(0,0,1200,760,DARK)
		build_page()
	elif page=="battle":
		super()
	else:
		rect(0,0,1200,760,DARK)
		var i=PAGES.find(page)
		if guided:
			label(42,48,"行星 X 远征  /  主线",17,PAPER,true)
		else:
			label(39,48,"A / D",22,GOLD,true)
			line(Vector2(111,22),Vector2(111,54),FADE)
			label(130,47,"行星 X 远征    /    "+SUB[i],17,PAPER,true)
			label(852,46,"航行物资   %04d"%book.data.credits,17,GOLD,true)
			label(1030,46,"本地档案   01",15,MINT)
		line(Vector2(38,69),Vector2(1160,69),PLUM,2)
		if page=="home":home_page()
		else:
			if not guided:
				label(43,119,"COMMAND DECK   /   "+SUB[i],14,MINT,true)
				label(41,176,SCENE_NAMES[i],40,CREAM,true)
				control(box(1008,103,150,45),"返回主菜单","back")
			elif page!="comics":
				var titles={"ops":"当前行动","result":"战斗结算","wish":"专属武装","bag":"当前物资"}
				label(43,119,str(titles.get(page,"主线任务")),16,MINT,true)
			match page:
				"ops":ops_page()
				"lab","tasks":growth_page()
				"archive":archive_page()
				"settings":settings_page()
				"result":result_page()
				"bag":bag_page()
				"wish":wish_page()
				"codex":codex_page()
				"formation":formation_page()
				"comics":comics_page()
		if not guided:
			line(Vector2(40,704),Vector2(1160,704),PLUM,2)
			label(40,735,book.error if book.error!="" else (note if note!="" else "STELLAR DRIFT     /     行星 X 逐星航路"),14,RED if book.error!="" else PAPER)
			label(975,735,"远征版本     0.5",14,FADE)
		elif book.error!="":label(43,735,book.error,14,RED)
	if confirm!="":modal()

func skyline():
	var guided=is_onboarding()
	var r=box(40,100,741,420)
	draw_texture_rect(RIFT,r,false)
	draw_rect(r,Color("#456674"),false,1)
	var origin=Vector2(489,322)
	var destination=Vector2(682,192)
	for dash in 14:
		var a=float(dash)/16.0
		line(origin.lerp(destination,a),origin.lerp(destination,a+0.035),Color(MINT,0.48),2)
	var star=destination
	for ray in 8:
		var direction=Vector2.from_angle(TAU*ray/8.0+clock*0.08)
		line(star-direction*5,star+direction*(26 if ray%2==0 else 17),Color(GOLD,0.74),2)
	ring(star,30,30,Color(GOLD,0.35),1)
	planet_x(origin,0,1.58)
	for ship in formation_ids:battleship(origin+Space.direction(ship)*171,ship,0.0,1.3)
	for j in 10:
		var point=Vector2(101+j*58,164+posmod(j*73,295))
		rect(point.x,point.y,3,3,Color("#a2bcc9",0.6))
	rect(61,125,205,29,INK)
	label(72,145,"AUTOPILOT   /   ROUTE 01",13,GOLD,true)
	label(68,231,"行星 X",53,CREAM,true)
	label(71,272,"自主航行 · 寻找新家园",23,PAPER)
	if not guided:label(67,500,"当前编队    /    %d 艘护航舰 · 自动索敌 · 星系补能"%formation_ids.size(),15,MINT,true)

func home_page():
	var step=onboarding_step()
	if step!="complete":
		guided_home_page(step)
		return
	skyline()
	var cp=book.data.checkpoint
	rect(803,100,355,420,PAPER)
	label(829,141,"VOYAGE BOARD   /   星际远征简报",15,PLUM,true)
	var phase_names={"training":"新手期","strategy":"策略期","proficient":"熟练期","loop":"循环期"}
	var phase=str(book.data.get("phase","training"))
	label(829,195,str(phase_names.get(phase,"新手期")),23,INK,true)
	label(829,225,"航段待续" if not cp.is_empty() else "行星 X 自主航行",16,PLUM)
	label(829,258,"已救援战舰    %d / %d"%[owned_ship_ids.size(),Kit.COUNT],17,PLUM)
	label(829,286,"完成巡航    %d 次"%book.data.get("patrol_clears",0),15,PLUM)
	label(829,310,"讨伐状态    %s"%("已开放" if book.data.hunt_unlocks.has("flagship") else "完成三次巡航后开放"),14,BLUE)
	var pending=0
	for i in 4:
		if not book.data.claimed[i] and book.progress(i)>=Logbook.TARGET[i]:pending+=1
	label(829,337,"待办星际委托    %d 项"%pending,14,PLUM)
	if cp.is_empty():
		var primary="开始新手试炼" if int(book.data.tutorial_step)<2 else "进入养成巡航"
		label(829,371,"%s"%("主线：完成单舰试炼并装配成长" if int(book.data.tutorial_step)<2 else "主线：巡航救援，集结六舰编队"),14,PLUM)
		control(box(828,389,303,39),primary,"ops",true)
		control(box(828,433,303,38),"讨伐行动" if book.data.hunt_unlocks.has("flagship") else "讨伐行动 · 尚未开放","open_hunt",false,book.data.hunt_unlocks.has("flagship"))
	else:
		label(829,376,"%s   ·   第 %d 波检查点"%["讨伐副本" if cp.get("mode","")=="hunt" else ("新手试炼" if cp.get("mode","")=="tutorial" else "养成巡航"),cp.wave],15,PLUM)
		control(box(828,394,303,39),"继续行动       ENTER","resume",true)
		control(box(828,437,303,34),"改选任务","ops")
	control(box(828,479,72,29),"背包","bag")
	control(box(904,479,72,29),"心愿","wish",true)
	control(box(980,479,72,29),"编队","formation")
	control(box(1056,479,75,29),"漫画","comics")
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

func guided_home_page(step):
	skyline()
	draw_rect(box(803,100,355,452),PAPER)
	label(829,146,"主线指令",15,PLUM,true)
	var titles={"trial":"单舰试炼","level":"整备烈隼号","relic":"装配初始挂载","weapon":"取得专属武装","rescue":"护航舰救援","patrol":"养成巡航","briefing":"旗舰讨伐简报"}
	var details={
		"trial":"烈隼号会自动迎敌。能量环亮起后，点击舰载头像释放终结技。",
		"level":"提升烈隼号等级，增强火力与行星的承伤能力。",
		"relic":"给烈隼号装配一件初始挂载，提升战斗属性。",
		"weapon":"使用已准备好的许可，取得烈隼号专属武装。",
		"rescue":"新的护航舰已响应信号，继续主线完成救援。",
		"patrol":"舰队会自动迎敌。完成三次巡航后即可挑战旗舰。",
		"briefing":"讨伐共三波，最后一波将遭遇旗舰。舰队已自动编成。"
	}
	var has_comic=str(book.data.get("pending_comic",""))!=""
	var checkpoint=not book.data.checkpoint.is_empty()
	var title="继续主线剧情" if has_comic else ("继续当前航段" if checkpoint else str(titles.get(step,"继续主线")))
	label(829,222,title,27,INK,true)
	var detail="阅读新解锁的主线漫画。" if has_comic else ("航段可从当前遭遇继续。" if checkpoint else str(details.get(step,"")))
	for row in 2:
		var start=row*18
		if start<detail.length():label(829,270+row*27,detail.substr(start,18),16,PLUM)
	var action="pending_story" if has_comic else ("resume" if checkpoint else "guided_next")
	var button_text="继续阅读" if has_comic else ("继续航段" if checkpoint else str({"trial":"开始试炼","level":"升级烈隼号","relic":"装配推荐挂载","weapon":"使用专属许可","rescue":"继续救援","patrol":"开始巡航","briefing":"阅读讨伐简报"}.get(step,"继续主线")))
	control(box(829,443,303,56),button_text,action,true)

func ops_page():
	if is_onboarding():
		var step=onboarding_step()
		var heading="单舰试炼" if step=="trial" else ("养成巡航" if step=="patrol" else "旗舰讨伐简报")
		var explanation="烈隼号自动迎敌；能量充满后点击头像释放终结技。" if step=="trial" else ("舰队已自动编成，完成这趟巡航即可继续主线。" if step=="patrol" else "三波连续作战，最后一波为旗舰战。")
		label(44,250,heading,27,CREAM,true)
		label(44,300,explanation,18,PAPER)
		control(box(918,616,239,56),"开始行动","guided_next",true)
		return
	control(box(43,211,536,48),"新手试炼 / 养成巡航   ·   获取成长材料","mode_patrol",battle_mode!="hunt",true)
	var hunt_open=book.data.hunt_unlocks.has("flagship")
	control(box(593,211,564,48),"讨伐行动   ·   三波副本 / 旗舰战","mode_hunt",battle_mode=="hunt",hunt_open)
	if battle_mode=="hunt":
		draw_rect(box(43,278,1114,270),PLUM)
		label(70,319,"讨伐目标   /   寂潮收割者",26,CREAM,true)
		label(70,358,"三波连续作战 · 最后一波为旗舰波 · 编队必须满六舰",18,MINT)
		var resist=Monsters.definition(3).resistances
		label(70,398,"旗舰抗性   物理 %d%%   热能 %d%%   电磁 %d%%   光束 %d%%   风压 %d%%"%[roundi(resist.physical*100),roundi(resist.fire*100),roundi(resist.lightning*100),roundi(resist.light*100),roundi(resist.wind*100)],16,PAPER)
		label(70,431,"技能预警   ·   前两波压制 / 随机弹射 / 多路齐射",15,GOLD)
		label(70,468,"首次击破：五星战术挂载 + 5000 挂载合金。",16,CREAM)
		label(70,507,"本次记录   %d 胜 / %d 次挑战"%[int(book.data.hunt_records.get("flagship",{}).get("wins",0)),int(book.data.hunt_records.get("flagship",{}).get("attempts",0))],14,FADE)
		control(box(43,566,245,42),"检查六舰编成","formation")
		control(box(302,566,240,42),"重看旗舰简报","comic_replay_4",false,book.story_seen("flagship"))
		control(box(918,616,239,56),"进入讨伐     ENTER","launch",true,hunt_open and formation_ids.size()==Kit.FORMATION_LIMIT)
	else:
		label(44,280,"选择一条巡航航路",18,MINT,true)
		for i in 3:
			var r=box(43+i*377,299,360,116)
			draw_rect(r,PAPER if i==op else PLUM)
			var c=INK if i==op else CREAM
			label(r.position.x+18,329,"巡航航路  /  难度 %d"%(i+1),13,c)
			label(r.position.x+18,365,["微光补给星系","赤砾风暴星系","澄海候居星系"][i],21,c,true)
			label(r.position.x+18,397,["轻量","标准","强化"][i]+" · 1 波 · 可重复",13,c)
			buttons.append({"r":box(r.position.x+10,299,340,116),"id":"op%d"%i})
		var focus_names={"experience":"舰队经验","tactics":"战术数据","relic":"挂载合金"}
		label(43,451,"本次补给偏好",16,MINT,true)
		control(box(43,466,214,44),"经验材料","focus_experience",patrol_focus=="experience")
		control(box(268,466,214,44),"战术数据","focus_tactics",patrol_focus=="tactics")
		control(box(493,466,214,44),"挂载合金","focus_relic",patrol_focus=="relic")
		label(43,546,"胜利固定获得通用物资与所选材料；敌人会掉落 3—5 星挂载。无体力限制，可重复巡航。",15,PAPER)
		label(43,575,"当前预估   +%d %s"%[[700,900,1200][op],focus_names.get(patrol_focus,"经验材料")],16,GOLD)
		control(box(43,616,245,56),"舰队编成   %d / 6"%formation_ids.size(),"formation")
		control(box(918,616,239,56),"开始巡航     ENTER","launch",true)

func formation_page():
	label(43,219,"出战编成   /   %d 艘已编入，最多 6 艘"%formation_ids.size(),20,MINT,true)
	label(43,247,"点击已救援战舰卡片加入或移出。行星 X 的耐久和装甲由出战战舰合计继承。",14,PAPER)
	for slot in Kit.FORMATION_LIMIT:
		var r=box(43+slot*186,267,172,78)
		draw_rect(r,PLUM if slot>=formation_ids.size() else Color("#d9e7e5"))
		if slot<formation_ids.size():
			var id=int(formation_ids[slot])
			label(r.position.x+12,r.position.y+26,"SLOT  0%d"%(slot+1),11,FADE)
			label(r.position.x+12,r.position.y+54,Kit.NAMES[id],16,INK,true)
		else:
			label(r.position.x+12,r.position.y+45,"待命空位",15,FADE)
	label(43,390,"可用战舰   /   %d 艘救援"%owned_ship_ids.size(),17,GOLD,true)
	for id in Kit.COUNT:
		var col=id%4
		var row=floori(id/4.0)
		var r=box(43+col*281,409+row*104,264,88)
		if not ship_is_owned(id):
			draw_rect(r,Color("#172235"))
			label(r.position.x+15,r.position.y+31,"未救援战舰",15,FADE)
			label(r.position.x+15,r.position.y+58,"主线巡航后逐步加入",12,FADE)
		else:
			var active=formation_ids.has(id)
			draw_rect(r,Color("#c7e4dc") if active else PLUM)
			rect(r.position.x,r.position.y,4,r.size.y,UNIFORMS[id])
			label(r.position.x+15,r.position.y+28,Kit.NAMES[id],18,INK if active else CREAM,true)
			label(r.position.x+15,r.position.y+54,Kit.ROLE[id],12,PLUM if active else MINT)
			label(r.position.x+15,r.position.y+76,"已编入" if active else "点击编入",12,INK if active else GOLD)
			buttons.append({"r":r,"id":"formation_toggle_%d"%id})
	control(box(918,616,239,56),"完成编队","back",true)

func comics_page():
	if comic_episode=="":
		label(43,218,"航行漫画档案   /   可重看已解锁章节",19,MINT,true)
		var ids=["prologue","first_battle","rescue","spectrum","flagship"]
		var titles=["01  漂泊者启程","02  第一场警报","03  护航舰救援","04  抗性与编队","05  旗舰讨伐简报"]
		for i in ids.size():
			var y=254+i*76
			var unlocked=book.story_seen(ids[i]) or ids[i]=="prologue"
			draw_rect(box(43,y,1114,64),PLUM if unlocked else Color("#172235"))
			label(64,y+28,titles[i],18,CREAM if unlocked else FADE,true)
			label(64,y+51,"%d 格分镜   ·   %s"%[COMICS[ids[i]].size(),"已解锁，可重看" if unlocked else "随主线推进解锁"],12,MINT if unlocked else FADE)
			control(box(850,y+10,281,44),"开始阅读" if unlocked else "尚未解锁","comic_replay_%d"%i,unlocked,unlocked)
		if str(book.data.get("pending_comic",""))!="":
			control(box(43,644,290,43),"继续主线漫画","pending_story",true)
		return
	var panels=COMICS[comic_episode]
	comic_panel=clampi(comic_panel,0,panels.size()-1)
	var scene=panels[comic_panel]
	var episode=["prologue","first_battle","rescue","spectrum","flagship"].find(comic_episode)
	draw_texture_rect(RIFT,box(40,91,1118,590),false)
	draw_rect(box(40,91,1118,590),Color("#3b5364"),false,1)
	var center=[Vector2(241,369),Vector2(180,404),Vector2(290,333)][comic_panel]
	var magnify=[1.94,1.45,1.12][comic_panel]
	planet_x(center,0,magnify)
	draw_arc(center,100*magnify+24,0.4,4.8,100,Color(MINT,0.4),1,true)
	var hero=1 if comic_episode=="rescue" else 0
	battleship(center+Vector2(105,128),hero,0,2.1+0.7*comic_panel)
	label(66,139,"FIG. %02d     /     ORBITAL SURVEY"%(episode+1),14,MINT,true)
	label(66,641,"X    /    VOYAGER ARCHIVE",14,CREAM,true)
	draw_rect(box(500,180,657,405),Color("#101d2b",0.96))
	draw_rect(box(500,180,657,405),Color("#53717f"),false,1)
	rect(500,180,95,4,GOLD)
	label(534,227,"远征档案   /   FLIGHT RECORDER     %02d . %02d"%[episode+1,comic_panel+1],14,MINT)
	label(534,290,scene[0],26,CREAM,true)
	var body=str(scene[1])
	for row in 4:
		var start=row*31
		if start<body.length():label(534,342+row*31,body.substr(start,31),18,PAPER)
	for j in panels.size():rect(534+j*46,532,38,3,GOLD if j==comic_panel else FADE)
	label(534,565,"TRANSMISSION    /    %02d OF %02d"%[comic_panel+1,panels.size()],12,MINT)
	if not is_onboarding():control(box(534,604,185,44),"跳过本章","story_skip")
	var next_box=box(925,604,205,44) if not is_onboarding() else box(716,604,205,44)
	control(next_box,"%s  →"%("继续" if comic_panel+1<panels.size() else "完成"),"story_next",true)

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
	if is_onboarding() and onboarding_step()=="weapon":
		var weapon_ticket=book.inventory_count("weapon_tickets")
		var weapon_name=Kit.WEAPON[0]
		draw_rect(box(92,151,1016,500),PLUM)
		rect(92,151,1016,5,GOLD)
		label(143,205,"武装校准",16,MINT,true)
		label(143,267,"烈隼号 · "+weapon_name,29,CREAM,true)
		draw_rect(box(143,297,914,112),Color("#202d42"))
		label(169,342,"专属武装",16,GOLD,true)
		label(169,379,Kit.PASSIVE[0],17,PAPER)
		label(143,467,"专属许可   %d"%weapon_ticket,19,MINT,true)
		label(143,501,"本次校准必定取得烈隼号专属武装。",16,PAPER)
		if wish_message!="":label(143,535,wish_message,14,FADE)
		control(box(448,570,304,58),"校准专属武装","wish_single",true,weapon_ticket>=1)
		return
	var character_ticket=book.inventory_count("character_tickets")
	var weapon_ticket=book.inventory_count("weapon_tickets")
	var ticket=character_ticket if wish_pool=="character" else weapon_ticket
	var pity=int(book.data.wish.get(wish_pool,0))
	control(box(43,218,345,54),"星核共鸣池   ·   %d 票"%character_ticket,"wish_character",wish_pool=="character")
	control(box(405,218,345,54),"专属武装池   ·   %d 票"%weapon_ticket,"wish_weapon",wish_pool=="weapon")
	label(792,242,"保底   %d / 60"%pity,21,GOLD,true)
	label(43,311,"选择定向战舰",17,MINT,true)
	for i in Kit.COUNT:
		var col=i%4
		var row=floori(i/4.0)
		control(box(43+col*279,318+row*40,268,34),Kit.NAMES[i]+"   ·   "+Kit.ROLE[i],"wish_target_%d"%i,wish_target==i,ship_is_owned(i))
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
	label(43,210,"局外永久升级，只对新行动生效。失败也有基础物资；首航委托可领取 30 物资。" if lab else "委托进度随行动结算更新，每项奖励限领一次。",17,PAPER)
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
		var mode=str(r.get("mode","patrol"))
		var route={"tutorial":"新手单舰试炼","patrol":"养成巡航 · 难度 %d"%(int(r.get("op",0))+1),"hunt":"讨伐 · 寂潮旗舰"}.get(mode,"远航行动")
		label(236,y+30,route,17,CREAM,true)
		label(471,y+30,"已抵达" if r.win else "航行受阻",17,MINT if r.win else RED)
		label(602,y+30,"第 %d 波     清除 %d     行星耐久 %d"%[r.wave,r.kills,r.hp],15,PAPER)
		label(982,y+30,"+%d 物资"%r.reward,17,GOLD)

func settings_page():
	for j in 4:rect(42,225+j*94,1116,76,PLUM)
	label(69,269,"战斗音效",22,CREAM,true)
	control(box(855,239,276,48),"已静音" if muted else "已开启","mute")
	label(69,363,"音效音量",22,CREAM,true)
	control(box(853,333,66,48),"－","minus")
	label(941,365,"%d%%"%book.data.volume,18,GOLD)
	control(box(1065,333,66,48),"＋","plus")
	label(69,457,"默认战斗速度",22,CREAM,true)
	control(box(855,427,276,48),"×%d    点击切换"%book.data.speed,"speed")
	label(69,551,"清除本机存档",22,CREAM,true)
	label(69,574,"重新开始序章，并重置舰队、养成和航行记录。",14,FADE)
	control(box(855,521,276,48),"清除存档并重开","clear_save",true)
	label(43,619,"设置自动保存。战斗中可用 F 临时切换倍速，M 切换静音。",17,MINT)

func result_page():
	if report.is_empty():return
	var mode=str(report.get("mode","patrol"))
	if is_onboarding():
		var won=bool(report.get("win",false))
		var pending=str(book.data.get("pending_comic",""))!=""
		var title="试炼完成" if mode=="tutorial" and won else ("巡航完成" if won else "再整备一次")
		var detail="新手补给已送达。接下来按提示完成战舰整备。" if mode=="tutorial" and won else ("补给已送达，舰队会随主线自动扩编。" if won else ("旗舰压力较高，先完成巡航补给，再重新出发。" if mode=="hunt" else "本次没有守住，舰队已为下一次出航重新整备。"))
		label(58,235,title,32,CREAM,true)
		label(60,286,detail,19,PAPER)
		if pending:
			control(box(448,621,304,58),"继续主线","pending_story",true)
		else:
			var step=onboarding_step()
			var action_name={"level":"整备烈隼号","relic":"装配初始挂载","weapon":"获取专属武装","patrol":"继续巡航","briefing":"阅读讨伐简报","hunt":"开始旗舰讨伐","recovery":"开始补给巡航"}.get(step,"继续主线")
			control(box(448,621,304,58),action_name,"guided_next",true)
		return
	var mode_label={"tutorial":"新手试炼","patrol":"养成巡航","hunt":"讨伐副本"}.get(mode,"行动结算")
	var outcome="旗舰击破 · 首通" if report.get("first_clear",false) else ("行动完成" if report.win else "行星 X 耐久归零 · 本次未能守住")
	label(43,235,"%s   /   %s"%[mode_label,outcome],29,CREAM,true)
	label(44,276,"第 %d 波    ·    清除 %d 个目标    ·    行星耐久 %d"%[report.wave,report.kills,report.hp],17,GOLD)
	if mode=="patrol" and int(report.get("grant_amount",0))>0:
		var grant_names={"character_exp":"舰队经验","talent_manual":"战术数据","relic_exp":"挂载合金"}
		label(44,307,"巡航补给   +%d %s   ·   通用航行物资 +%d"%[report.grant_amount,grant_names.get(report.grant_id,"成长材料"),report.reward],16,MINT)
	elif mode=="hunt" and report.win:
		label(44,307,"讨伐结算   ·   %s"%("首通五星挂载 + 5000 挂载合金" if report.get("first_clear",false) else "获得一件随机战术挂载"),16,MINT)
	elif mode=="tutorial" and report.win:
		label(44,307,"新手补给已发放：升级经验、战术数据、挂载合金与专武心愿票。",16,MINT)
	else:
		label(44,307,"复盘提示   ·   查看舰队编成与敌方抗性，再调整元素覆盖后重试。",16,FADE)
	if report.get("loss_reason","")!="":label(44,331,"失败原因   /   "+report.loss_reason,14,RED)
	var active=report.get("ship_ids",[])
	if active.is_empty():active=Array(range(Kit.FORMATION_LIMIT))
	var max_d=1
	for ship_id in active:max_d=maxi(max_d,int(report.dmg[int(ship_id)]))
	for slot in mini(Kit.FORMATION_LIMIT,active.size()):
		var id=int(active[slot])
		var y=354+43*slot
		label(44,y+24,Kit.NAMES[id],16,PAPER)
		rect(235,y+10,490*float(report.dmg[id])/max_d,11,UNIFORMS[id])
		label(752,y+24,"%d 伤害"%report.dmg[id],15,MINT)
		label(907,y+24,"终结技 %d 次"%report.ults[id],14,PAPER)
	if str(book.data.get("pending_comic",""))!="":
		control(box(44,621,247,48),"继续主线漫画","pending_story",true)
	control(box(310,621,220,48),"舰队编成","formation")
	control(box(542,621,220,48),"查看战舰养成","roster")
	control(box(924,621,232,48),"返回行动中心","ops",true)

func modal():
	rect(0,0,1200,760,Color(DARK,0.90))
	rect(354,260,492,237,PLUM)
	label(382,319,{"exit":"退出游戏？","replace":"替换已有航段？","suspend":"返回远征舱？","clear_save":"确定清除本机存档？"}[confirm],29,CREAM,true)
	label(382,364,{"exit":"本机档案仍会保留。","replace":"旧航段检查点将被新远征覆盖。","suspend":"下次继续时会从当前遭遇波次起点重新开始。","clear_save":"舰队、装备、剧情和设置都会重置，并重新开始序章。"}[confirm],16,PAPER)
	btn(box(399,406,183,50),"取消    ESC")
	btn(box(601,406,196,50),"确定    ENTER",true)
