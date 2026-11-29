extends RefCounted

const MonsterData=preload("res://monster_data.gd")

const WEAPONS=[
	{"id":"0","name":"赤羽轨道炮","rank":"五星舰载武装 · 热能炮","owner":"烈隼号·A1","element":"热能","type":"近距散射炮","description":"轨道炮的穿甲弹与热能核心共振。装配后火力由 +2 提升至 +5，并提高热能伤害 8%。","passive":"穿甲弹增幅；热能伤害 +8%"},
	{"id":"1","name":"雷暴线圈炮","rank":"五星舰载武装 · 电磁炮","owner":"鸣雷号·B2","element":"电磁","type":"多目标线圈炮","description":"高频线圈可同时锁定多个目标。装配后火力由 +2 提升至 +5，并提高电磁伤害 8%。","passive":"锁定延长；电磁伤害 +8%"},
	{"id":"2","name":"日冕光矛","rank":"五星舰载武装 · 光束炮","owner":"光矛号·C3","element":"光束","type":"聚焦贯穿炮","description":"以日冕晶体校准的高能光矛，可贯穿装甲并传导锁定。装配后火力由 +2 提升至 +5，光束伤害 +8%。","passive":"锁定目标伤害 +22%；光束伤害 +8%"},
	{"id":"3","name":"磁暴护航阵列","rank":"五星舰载武装 · 风压阵列","owner":"壁垒号·D4","element":"风压","type":"轨道护盾阵列","description":"将风压场转化为行星屏障。装配后火力由 +2 提升至 +5，并提高风压伤害 8%。","passive":"护盾输出 +20%；风压伤害 +8%"},
	{"id":"4","name":"陨星裂解炮","rank":"五星舰载武装 · 重型热能炮","owner":"陨星号·E5","element":"热能","type":"重型破甲炮","description":"为重型炮架打造的裂解弹可破开厚甲。装配后火力由 +2 提升至 +5，热能伤害 +8%。","passive":"穿甲弹增幅至 36%；热能伤害 +8%"},
	{"id":"5","name":"幽影风切刃","rank":"五星舰载武装 · 风压刃轮","owner":"幽影号·F6","element":"风压","type":"相位切割器","description":"相位刃轮在高速突进时切开敌方舰群。装配后火力由 +2 提升至 +5，风压伤害 +8%。","passive":"锁定标记延长 2 秒；风压伤害 +8%"}
]

const RELICS=[
	{"id":"0","name":"先驱远航挂载","rank":"进攻向 · 五部位套组","description":"为高速突击舰设计的轻型战术挂载。两件套强化火力，四件套提升暴击后的收割能力。","two_piece":"火力 +12%","four_piece":"暴击伤害 +25%"},
	{"id":"1","name":"守望者护航挂载","rank":"防御向 · 五部位套组","description":"为行星护航舰队设计的重型战术挂载。两件套强化装甲，四件套提升能量周转。","two_piece":"装甲 +15%","four_piece":"能量效率 +16%"}
]

const PARTS=["舰首","翼载","装甲","引擎","反应堆"]

static func entries(category):
	match category:
		"monsters":
			var records=MonsterData.DEFINITIONS.duplicate(true)
			for item in records:
				item["hp_label"]="%d × 星系倍率"%item.hp_base if int(item.id)==3 else "%d + %d × 波次"%[item.hp_base,item.hp_per_wave]
				item["break_resist_label"]="%d%%"%roundi(float(item.break_resist)*100)
				item["trait"]=str(item.passive.get("description","无被动技能"))
				item["drop"]="撞击或击碎后计入清除，不掉落挂载" if item.get("kind","")=="asteroid" else ("必定掉落挂载" if int(item.id)==3 else "舰艇掉落挂载概率 16%")
				var skill_labels=[]
				for skill in item.skills:
					var kind=str(skill.get("kind","active"))
					var path_name=str(MonsterData.PATH_NAMES.get(skill.get("path_type","single"),"单路"))
					if skill.get("path_type","")=="bounce":path_name+=" %d 次"%int(skill.get("bounce_count",1))
					if kind=="passive":
						skill_labels.append("被动 · %s · 触发：%s"%[skill.get("name","未命名技能"),skill.get("trigger","常驻")])
					else:
						skill_labels.append("主动 · %s · %s · CD %d 秒"%[skill.get("name","未命名技能"),path_name,roundi(float(skill.get("cooldown",0.0)))])
				item["skill_labels"]=skill_labels
			return records
		"weapons":return WEAPONS
		"relics":return RELICS
	return []
