extends SceneTree

const Kit=preload("res://squad.gd")
const Core=preload("res://battle.gd")
const Logbook=preload("res://station_log.gd")
const Monsters=preload("res://monster_data.gd")
const IsolatedStation=preload("res://tests/isolated_station.gd")

var failures=0
var game
var profile_path=""
var legacy_path=""
var build_path=""

func _initialize():
	call_deferred("_run")

func expect(condition,message):
	if condition:
		print("PASS  ",message)
	else:
		printerr("FAIL  ",message)
		failures+=1

func simulate_battle(sim,max_steps=16000):
	var steps=0
	while sim.state in ["fight","intermission"] and steps<max_steps:
		sim.step(0.1)
		steps+=1
	return steps

func _run():
	var unique="%d_%s"%[OS.get_process_id(),str(Time.get_unix_time_from_system()).replace(".","_")]
	profile_path="user://flow_acceptance_%s.cfg"%unique
	legacy_path="user://flow_legacy_%s.cfg"%unique
	build_path="user://flow_builds_%s.cfg"%unique
	game=IsolatedStation.new()
	game.book=Logbook.new()
	game.book.path=profile_path
	game.build_save_path=build_path
	root.add_child(game)
	await process_frame

	expect(game.book.is_new_profile and game.owned_ship_ids==[0],"新档只有 1 艘可用战舰")
	expect(game.onboarding_step()=="trial","主线从单舰试炼开始")
	expect(game.formation_ids==[0] and game.builds[0].level==1 and game.builds[0].relics.is_empty(),"新档以 1 级单舰和空挂载起步")
	expect(game.builds.all(func(build):return int(build.get("level",0))==1),"全部战舰初始等级均为 1 级")
	expect(game.page=="comics" and game.comic_episode=="prologue","新档首先播放序章漫画")
	for _panel in 3:game.act("story_next")
	expect(game.page=="home" and game.book.story_seen("prologue"),"序章可推进并返回中枢")
	game.page="ops"
	game.launch_selected_mission()
	expect(game.sim.mode=="tutorial" and game.sim.max_waves==1 and game.sim.active_ids==[0],"新手试炼是单舰单波战斗")
	simulate_battle(game.sim,3600)
	expect(game.sim.state=="won","单舰试炼可以完成")
	game._process(0.01)
	expect(game.report.get("mode","")=="tutorial" and game.book.data.tutorial_step==2,"试炼结算记录模式并推进教程")
	expect(game.book.inventory_count("weapon_tickets")>=1,"试炼发放专武心愿票")
	game.act("pending_story")
	for _panel in 3:game.act("story_next")
	expect(game.book.story_seen("first_battle"),"首战漫画可阅读并记录")

	expect(game.onboarding_step()=="level","首战后只要求升级战舰")
	game.advance_onboarding()
	expect(game.page=="roster" and game.panel_page=="attributes","升级主线直达唯一需要的页面")
	game.start_guided_panel_action()
	expect(game.onboarding_step()=="relic","升级后自动进入挂载教学")
	game.start_guided_panel_action()
	var equipped=game.builds[0].relics.any(func(relic):return int(relic.get("slot",-1))==0)
	expect(game.page=="wish" and game.onboarding_step()=="weapon","装配后自动进入专武校准")
	game.draw_wishes(1)
	expect(equipped and game.builds[0].level>1 and game.builds[0].signature,"升级、装配挂载和专武抽取均可完成")
	expect(bool(game.book.data.tutorial_flags.get("level",false)) and bool(game.book.data.tutorial_flags.get("relic",false)) and bool(game.book.data.tutorial_flags.get("weapon",false)),"三项养成教学有持久化标记")
	expect(game.owned_ship_ids.size()==2 and game.comic_episode=="rescue","完成养成教学后救援第二艘战舰")
	for _panel in 3:game.act("story_next")
	expect(game.book.data.phase=="strategy" and game.book.story_seen("rescue"),"救援漫画后进入策略期")
	expect(game.patrol_lesson_rank()==0,"策略期第一趟巡航使用最低难度")
	var lesson_fleets=[[0,1],[0,1,2,3],[0,1,2,3,4,5]]
	for rank in 3:
		var lesson=Core.new()
		lesson.setup(game.builds,300+rank,0,lesson_fleets[rank],"patrol",rank)
		var lesson_steps=simulate_battle(lesson)
		expect(lesson.state=="won" and lesson_steps<16000,"第 %d 段巡航教学可胜利，覆盖 %d 艘战舰"%[rank+1,lesson_fleets[rank].size()])

	var before_exp=game.book.inventory_count("character_exp")
	var before_relics=game.bag_relics().size()
	var before_tickets=game.book.inventory_count("character_tickets")
	for clear_index in range(1,4):
		var patrol=Core.new()
		patrol.setup(game.builds,100+clear_index,0,game.formation_ids,"patrol")
		patrol.state="won"
		patrol.wave=1
		game.book.checkpoint(patrol,0,game.builds,"experience")
		var patrol_report=game.book.settle(patrol,0,"experience")
		game.report=patrol_report
		game.unlock_story_ships()
		if clear_index==1:
			game.act("pending_story")
			for _panel in 3:game.act("story_next")
			expect(game.book.story_seen("spectrum"),"首巡航后抗性和编队漫画开放")
	expect(game.book.inventory_count("character_exp")==before_exp+2100,"三次巡航稳定发放升级材料")
	expect(game.book.inventory_count("character_tickets")==before_tickets+3,"巡航提供角色心愿票")
	expect(game.bag_relics().size()>=before_relics+3,"巡航每次提供一件挂载")
	expect(game.owned_ship_ids.size()==Kit.COUNT and game.book.data.hunt_unlocks.has("flagship"),"主线巡航确定性解锁 8 艘战舰和讨伐")
	expect(game.onboarding_step()=="briefing","旗舰解锁后只要求阅读讨伐简报")
	var guided_battle=Core.new()
	var guided_ids=[0,1,2,3,4,5]
	guided_battle.setup(game.builds,61,0,guided_ids,"patrol",game.patrol_lesson_rank())
	for id in guided_ids:guided_battle.members[id].energy=100.0
	game.sim=guided_battle
	expect(game.guided_ultimate_slots()==[0,1],"新手战斗同时最多开放两个终结技操作")
	var guided_width=game.hud_card_width()
	var guided_x=game.hud_card_x(0)+guided_width-63
	expect(game.energy_button(0).position.is_equal_approx(Vector2(guided_x,588)),"能量按钮热区跟随新手 HUD 位置")
	game.act("pending_story")
	for _panel in 3:game.act("story_next")
	expect(game.book.story_seen("flagship") and game.book.data.phase=="proficient","熟练期前播放旗舰讨伐漫画")
	expect(game.onboarding_step()=="complete","旗舰简报读完后开放养成和讨伐循环")
	expect(game.formation_ids.size()==Kit.FORMATION_LIMIT,"主线巡航会自动编满六舰，后续可调整")

	var one_ship=Core.new()
	one_ship.setup(game.builds,4,0,[0],"patrol")
	var six_ships=Core.new()
	six_ships.setup(game.builds,4,0,game.formation_ids,"patrol")
	expect(six_ships.capacity>one_ship.capacity and six_ships.fighter_defense>one_ship.fighter_defense,"编队变化实际改变行星耐久和装甲")
	var off_lane_single=one_ship.spawn(0,5)
	var off_lane_fleet=six_ships.spawn(0,5)
	var single_covered=one_ship.act(0,[off_lane_single])
	var fleet_covered=six_ships.act(5,[off_lane_fleet])
	expect(single_covered and fleet_covered and off_lane_single.hp<off_lane_single.max and off_lane_fleet.hp<off_lane_fleet.max,"单舰与满编舰队均能转向并伤害射程内的侧翼敌人")
	var hunt=Core.new()
	hunt.setup(game.builds,55,0,game.formation_ids,"hunt")
	hunt.operation=2
	expect(hunt.max_waves==3 and hunt.wave_total()==30,"讨伐为三波副本")
	hunt.wave=3
	expect(hunt.wave_total()==66,"讨伐第三波是旗舰波")
	var boss=hunt.spawn(3)
	expect(boss.name=="寂潮收割者" and boss.skills.size()>=2 and is_equal_approx(boss.resist.fire,0.12),"旗舰使用有抗性和主动技能的怪物数据")
	var bounce=Core.new()
	bounce.setup(game.builds,56,0,game.formation_ids,"hunt")
	var lanes=bounce.monster_lanes(1,{"path_type":"bounce","bounce_count":4})
	expect(lanes.size()==4,"弹射路径按 X 次随机生成攻击路径")

	var hunt_items_before=game.bag_relics().size()
	var hunt_exp_before=game.book.inventory_count("relic_exp")
	hunt.state="won"
	game.book.checkpoint(hunt,2,game.builds,"flagship")
	var first_hunt=game.book.settle(hunt,2,"flagship")
	expect(first_hunt.first_clear and game.bag_relics().size()==hunt_items_before+1,"讨伐首通发放五星挂载")
	expect(game.book.inventory_count("relic_exp")==hunt_exp_before+5000,"讨伐首通发放高阶强化材料")
	var replay=Core.new()
	replay.setup(game.builds,57,0,game.formation_ids,"hunt")
	replay.state="won"
	game.book.checkpoint(replay,2,game.builds,"flagship")
	var repeat_result=game.book.settle(replay,2,"flagship")
	expect(not repeat_result.first_clear and game.bag_relics().size()==hunt_items_before+2,"重复讨伐仍有挂载追求奖励")
	var failed=Core.new()
	failed.setup(game.builds,58,0,game.formation_ids,"hunt")
	failed.state="lost"
	failed.wave=2
	game.book.checkpoint(failed,2,game.builds,"flagship")
	var failure=game.book.settle(failed,2,"flagship")
	expect(not failure.win and failure.loss_reason!="" and game.book.data.hunt_records.flagship.attempts>=3,"失败记录包含复盘原因和挑战次数")
	expect(game.onboarding_step()=="complete","首次讨伐失败后仍可进入完整养成与编队界面")
	game.open_comic("rescue","comics")
	game.act("story_skip")
	expect(game.page=="comics" and game.comic_episode=="" and game.book.story_seen("rescue"),"漫画支持跳过并记录章节完成")
	game.act("comic_replay_0")
	expect(game.comic_episode=="prologue","航行漫画档案可重播已读章节")
	game.act("story_skip")

	var legacy_cfg=ConfigFile.new()
	var preserved_relic={"id":"legacy_keep","slot":2,"stars":4,"level":3,"set":1,"main_stat":"hp_pct"}
	var legacy_row={"date":"2025-01-02","op":0,"win":true,"wave":3,"kills":7,"hp":64,"reward":20}
	var legacy_profile={"lab":[2,1,0],"claimed":[true,false,false,false],"history":[legacy_row],"checkpoint":{"op":1,"wave":2},"inventory":{"character_exp":1234,"relics":[preserved_relic]},"wins":2,"open":1,"credits":88}
	legacy_cfg.set_value("station","profile",legacy_profile)
	legacy_cfg.save(legacy_path)
	var migrated=Logbook.new()
	migrated.path=legacy_path
	migrated.load_local()
	expect(not migrated.is_new_profile and migrated.data.unlocked_ships.size()==Kit.COUNT and migrated.data.formation.size()==Kit.FORMATION_LIMIT,"旧档迁移开放舰队并保留六舰编队")
	expect(migrated.data.inventory.character_exp==1234 and migrated.data.inventory.relics[0].id=="legacy_keep" and migrated.data.lab==[2,1,0] and migrated.data.credits==88,"旧档培养材料、遗器、研发等级和物资保留")
	expect(migrated.data.open==1 and migrated.data.wins==2,"旧档已开放进度保留")
	expect(migrated.data.checkpoint.op==1 and migrated.data.checkpoint.wave==2,"旧档行动检查点保留")
	var legacy_build=Kit.defaults()[0].duplicate(true)
	legacy_build.level=42
	legacy_build.signature=true
	legacy_build.soul=2
	var migrated_build=game.normalize_builds([legacy_build])[0]
	expect(migrated_build.level==42 and migrated_build.signature and migrated_build.soul==2 and migrated_build.relics.size()==5,"旧档战舰等级、专武、星魂与遗器保留")
	expect(migrated.data.history[0].date=="2025-01-02","旧档航行记录保留")

	var saved_builds=ConfigFile.new()
	saved_builds.set_value("formation","0",{"schema":1,"level":80})
	saved_builds.save(ProjectSettings.globalize_path(build_path))
	game.book.data.phase="loop"
	game.book.data.unlocked_ships=Array(range(Kit.COUNT))
	game.book.data.formation=Array(range(Kit.FORMATION_LIMIT))
	game.book.data.tutorial_step=99
	game.book.save()
	game.page="settings"
	game.act("clear_save")
	expect(game.confirm=="clear_save" and game.book.data.phase=="loop","清档需要二次确认，取消前不修改进度")
	game.act("close")
	expect(game.confirm=="" and game.book.data.phase=="loop","清档确认框可安全取消")
	game.act("clear_save")
	game.act("accept")
	expect(game.page=="comics" and game.comic_episode=="prologue" and game.book.data.phase=="training","确认清档后从序章重新开始")
	expect(game.owned_ship_ids==[0] and game.formation_ids==[0] and game.builds.all(func(build):return int(build.level)==1),"清档重置舰队、编队和全部战舰等级")
	expect(game.book.data.history.is_empty() and game.book.data.tutorial_step==0 and game.book.data.pending_comic=="prologue","清档重置航行记录、教程进度并持久化序章")
	expect(not FileAccess.file_exists(ProjectSettings.globalize_path(build_path)),"清档删除独立战舰编队存档")

	game.queue_free()
	await process_frame
	for path in [profile_path,profile_path+".tmp",profile_path+".bak",legacy_path,legacy_path+".tmp",legacy_path+".bak",build_path]:
		var absolute=ProjectSettings.globalize_path(path)
		if FileAccess.file_exists(absolute):DirAccess.remove_absolute(absolute)
	print("Flow acceptance complete. failures=",failures)
	quit(1 if failures>0 else 0)
