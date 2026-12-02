extends RefCounted

const SKILL_MAX=10
const ACTIONS=[
	[
		{"id":"basic","name":"赤羽速射","short":"普攻","icon":"basic","path_type":"single","description":"自动锁定本舰负责扇区内的目标，以热能弹丸压制并削弱装甲。"},
		{"id":"enhanced","name":"穿甲脉冲","short":"强化攻击","icon":"enhanced","path_type":"split","description":"每三次常规行动蓄能；覆盖负责扇区与相邻两个扇区。"},
		{"id":"passive","name":"破阵协议","short":"被动","icon":"passive","path_type":"inherit","description":"命中已破韧目标时追加削韧；被动沿触发技能覆盖的方向生效。"},
		{"id":"ultimate","name":"赤隼齐射","short":"终结技","icon":"ultimate","path_type":"split","description":"玩家手动释放，在负责方向周围发动重型齐射并大幅削甲。"}
	],
	[
		{"id":"basic","name":"雷网锁定","short":"普攻","icon":"basic","path_type":"split","description":"电磁链路扫过负责扇区与相邻方向，为命中目标施加锁定。"},
		{"id":"enhanced","name":"交叉电弧","short":"强化攻击","icon":"enhanced","path_type":"split","description":"蓄成高压电弧，穿过相邻三个轨道扇区。"},
		{"id":"passive","name":"协同供能","short":"被动","icon":"passive","path_type":"inherit","description":"命中锁定目标时额外回复能量；被动沿触发技能覆盖的扇区生效。"},
		{"id":"ultimate","name":"环域电磁脉冲","short":"终结技","icon":"ultimate","path_type":"all","description":"玩家手动释放，对六个轨道方向发射电磁脉冲并刷新锁定。"}
	],
	[
		{"id":"basic","name":"光矛狙击","short":"普攻","icon":"basic","path_type":"single","description":"聚焦负责扇区内的高耐久目标；锁定目标可被光束传导。"},
		{"id":"enhanced","name":"棱镜折射","short":"强化攻击","icon":"enhanced","path_type":"split","description":"每三次行动蓄成棱镜齐射，折射至相邻轨道扇区。"},
		{"id":"passive","name":"过载校准","short":"被动","icon":"passive","path_type":"inherit","description":"攻击已锁定目标时造成额外伤害；被动沿触发技能覆盖的扇区生效。"},
		{"id":"ultimate","name":"日冕贯穿束","short":"终结技","icon":"ultimate","path_type":"single","description":"玩家手动释放，对负责方向的高威胁目标造成巨额光束伤害并传导。"}
	],
	[
		{"id":"basic","name":"护航火力","short":"普攻","icon":"basic","path_type":"single","description":"压制负责扇区目标，并以自身装甲为行星 X 生成护盾。"},
		{"id":"enhanced","name":"壁垒弹幕","short":"强化攻击","icon":"enhanced","path_type":"split","description":"蓄成护航弹幕，扫过相邻轨道扇区并强化护盾。"},
		{"id":"passive","name":"应急修复协议","short":"被动","icon":"passive","path_type":"inherit","description":"部署护盾时修复行星 X；被动沿支援程序生效。"},
		{"id":"ultimate","name":"星环全域充能","short":"终结技","icon":"ultimate","path_type":"all","description":"玩家手动释放，覆盖六个轨道方向、强化护盾、修复行星并为舰队充能。"}
	],
	[
		{"id":"basic","name":"陨星重炮","short":"普攻","icon":"basic","path_type":"single","description":"以重型热能炮攻击负责扇区目标，持续压低敌方装甲。"},
		{"id":"enhanced","name":"裂阵炮击","short":"强化攻击","icon":"enhanced","path_type":"split","description":"蓄力后轰击相邻扇区，造成范围穿甲冲击。"},
		{"id":"passive","name":"碎甲追猎","short":"被动","icon":"passive","path_type":"inherit","description":"命中破韧目标时追加削韧；效果沿触发技能覆盖的方向生效。"},
		{"id":"ultimate","name":"陨星坠击","short":"终结技","icon":"ultimate","path_type":"split","description":"玩家手动引导重炮，对三个相邻方向发动毁伤齐射。"}
	],
	[
		{"id":"basic","name":"幽影风刃","short":"普攻","icon":"basic","path_type":"split","description":"释放风压刃波扫过相邻轨道扇区，并标记目标。"},
		{"id":"enhanced","name":"相位交错","short":"强化攻击","icon":"enhanced","path_type":"split","description":"蓄成多段相位脉冲，沿相邻扇区穿透。"},
		{"id":"passive","name":"回旋增幅器","short":"被动","icon":"passive","path_type":"inherit","description":"命中标记目标时恢复额外能量；效果沿触发技能覆盖的扇区生效。"},
		{"id":"ultimate","name":"风暴折跃","short":"终结技","icon":"ultimate","path_type":"all","description":"玩家手动释放，对六个轨道方向发动风压脉冲并刷新标记。"}
	],
	[
		{"id":"basic","name":"棱镜护卫","short":"普攻","icon":"basic","path_type":"single","description":"攻击负责方向的目标，并为行星 X 生成少量护盾。"},
		{"id":"enhanced","name":"光幕折返","short":"强化攻击","icon":"enhanced","path_type":"split","description":"向相邻方向展开棱镜光幕，削弱敌方火力并强化护盾。"},
		{"id":"passive","name":"棱卫协议","short":"被动","icon":"passive","path_type":"inherit","description":"护盾吸收攻击时积蓄能量；效果沿触发技能方向生效。"},
		{"id":"ultimate","name":"棱镜穹顶","short":"终结技","icon":"ultimate","path_type":"all","description":"为行星 X 展开环域护盾，并压制全向目标。"}
	],
	[
		{"id":"basic","name":"岚影突刺","short":"普攻","icon":"basic","path_type":"single","description":"对负责方向的目标发起快速电磁突刺。"},
		{"id":"enhanced","name":"相位追猎","short":"强化攻击","icon":"enhanced","path_type":"split","description":"穿越相邻方向，优先攻击带有电磁附着的目标。"},
		{"id":"passive","name":"超载回路","short":"被动","icon":"passive","path_type":"inherit","description":"击中破韧目标时提升后续电磁伤害；随触发技能方向生效。"},
		{"id":"ultimate","name":"岚影坠星","short":"终结技","icon":"ultimate","path_type":"bounce","description":"玩家手动释放，向随机方向弹射五次电磁冲击。"}
	]
]

const STAT_FAMILIES=[
	[
		{"key":"atk_pct","name":"攻击","amount":0.015,"short":"攻","icon":"atk"},
		{"key":"break_efficiency","name":"破韧效率","amount":0.04,"short":"韧","icon":"break_efficiency"},
		{"key":"crit","name":"暴击率","amount":0.01,"short":"暴","icon":"crit"}
	],
	[
		{"key":"spd","name":"速度","amount":2.0,"short":"速","icon":"spd"},
		{"key":"regen","name":"能量恢复效率","amount":0.025,"short":"能","icon":"regen"},
		{"key":"atk_pct","name":"攻击","amount":0.015,"short":"攻","icon":"atk"}
	],
	[
		{"key":"crit","name":"暴击率","amount":0.01,"short":"暴","icon":"crit"},
		{"key":"cdmg","name":"暴击伤害","amount":0.04,"short":"伤","icon":"cdmg"},
		{"key":"atk_pct","name":"攻击","amount":0.015,"short":"攻","icon":"atk"}
	],
	[
		{"key":"hp_pct","name":"生命","amount":0.025,"short":"生","icon":"hp"},
		{"key":"defense_pct","name":"防御","amount":0.025,"short":"防","icon":"defense"},
		{"key":"regen","name":"能量恢复效率","amount":0.025,"short":"能","icon":"regen"}
	],
	[
		{"key":"atk_pct","name":"攻击","amount":0.015,"short":"攻","icon":"atk"},
		{"key":"break_efficiency","name":"破韧效率","amount":0.04,"short":"韧","icon":"break_efficiency"},
		{"key":"crit","name":"暴击率","amount":0.01,"short":"暴","icon":"crit"}
	],
	[
		{"key":"spd","name":"速度","amount":2.0,"short":"速","icon":"spd"},
		{"key":"regen","name":"能量恢复效率","amount":0.025,"short":"能","icon":"regen"},
		{"key":"atk_pct","name":"攻击","amount":0.015,"short":"攻","icon":"atk"}
	],
	[
		{"key":"defense_pct","name":"防御","amount":0.025,"short":"防","icon":"defense"},
		{"key":"hp_pct","name":"生命","amount":0.025,"short":"生","icon":"hp"},
		{"key":"regen","name":"能量恢复效率","amount":0.025,"short":"能","icon":"regen"}
	],
	[
		{"key":"spd","name":"速度","amount":2.0,"short":"速","icon":"spd"},
		{"key":"break_efficiency","name":"破韧效率","amount":0.04,"short":"韧","icon":"break_efficiency"},
		{"key":"crit","name":"暴击率","amount":0.01,"short":"暴","icon":"crit"}
	]
]
const PATH_LABEL={"single":"单向 · 负责轨道扇区","split":"扇形 · 三个相邻扇区","all":"环域 · 六个轨道方向","inherit":"随触发技能扇区","bounce":"弹射 · 随机多次命中"}

const ROOT=Vector2(420,275)
const SKILL_POS=[Vector2(190,140),Vector2(420,80),Vector2(650,140),Vector2(420,490)]
const ATTR_POS=[
	[Vector2(50,220),Vector2(65,305),Vector2(110,390)],
	[Vector2(790,55),Vector2(790,140),Vector2(790,225)],
	[Vector2(790,305),Vector2(745,390),Vector2(670,455)]
]

static func skill_id(actor,index):
	return ACTIONS[actor][index].id

static func skill_rank(build,skill):
	var ranks=build.get("talents",{})
	return clampi(int(ranks.get(skill,1)),1,SKILL_MAX) if ranks is Dictionary else 1

static func rank(build,node_id):
	var item=node_by_id(node_id)
	if item.is_empty():return 0
	var maximum=SKILL_MAX if item.kind=="skill" else (1 if item.kind=="stat" else 0)
	var ranks=build.get("talents",{})
	var base_level=1 if item.kind=="skill" else 0
	return clampi(int(ranks.get(node_id,base_level)),base_level,maximum) if ranks is Dictionary else base_level

static func attribute_level(build,node_id):
	return rank(build,node_id)

static func spent(build):
	var total=0
	var ranks=build.get("talents",{})
	if ranks is Dictionary:
		for id in ranks:
			var item=node_by_id(id)
			if item.is_empty():continue
			var base_level=1 if item.kind=="skill" else 0
			total+=maxi(0,int(ranks[id])-base_level)
	return total

static func upgrade_cost(actor,build,node_id):
	var item=node(actor,node_id)
	if item.is_empty() or item.kind=="root":return 0
	if item.kind=="stat":return 1
	return 1+floori(float(skill_rank(build,node_id))/3.0)

static func nodes(actor):
	var result=[{"id":"root","kind":"root","label":"核心","icon":"root","pos":ROOT,"requires":[]}]
	for skill in 4:
		var action=ACTIONS[actor][skill]
		result.append({"id":action.id,"kind":"skill","label":action.short,"icon":action.icon,"name":action.name,"description":action.description,"path_type":action.path_type,"pos":SKILL_POS[skill],"requires":["root"]})
	for branch in 3:
		var family=STAT_FAMILIES[actor][branch]
		var parent=skill_id(actor,branch)
		for tier in 3:
			var id="stat_%d_%d"%[branch,tier]
			var requires=parent if tier==0 else "stat_%d_%d"%[branch,tier-1]
			result.append({"id":id,"kind":"stat","label":family.short,"icon":family.icon,"name":family.name+" +%d"%(tier+1),"description":"%s +%s"%[family.name,format_amount(family.key,family.amount)],"family":family.key,"amount":family.amount,"pos":ATTR_POS[branch][tier],"requires":[requires]})
	return result

static func format_amount(key,amount):
	return "+%d%%"%roundi(amount*100) if key in ["atk_pct","hp_pct","defense_pct","crit","cdmg","break_efficiency","regen"] else "+%d"%roundi(amount)

static func node(actor,node_id):
	for item in nodes(actor):
		if item.id==node_id:return item
	return {}

static func node_by_id(node_id):
	for actor in 8:
		for item in nodes(actor):
			if item.id==node_id:return item
	return {}

static func can_upgrade(actor,build,node_id):
	var item=node(actor,node_id)
	if item.is_empty() or item.kind=="root":return false
	var level=rank(build,node_id)
	if item.kind=="skill" and level>=SKILL_MAX:return false
	if item.kind=="stat" and level>=1:return false
	for requirement in item.requires:
		if requirement!="root" and rank(build,requirement)<1:return false
	return true

static func upgrade(build,node_id):
	if not build.has("talents") or not build.talents is Dictionary:build.talents={}
	build.talents[node_id]=rank(build,node_id)+1

static func attribute_totals(actor,build):
	var out={"atk_pct":0.0,"break_efficiency":0.0,"crit":0.0,"cdmg":0.0,"spd":0.0,"regen":0.0,"hp_pct":0.0,"defense_pct":0.0}
	for branch in 3:
		var family=STAT_FAMILIES[actor][branch]
		for tier in 3:
			var id="stat_%d_%d"%[branch,tier]
			out[family.key]+=float(family.amount)*attribute_level(build,id)
	return out

static func reset(build):
	build.talents={"basic":1,"enhanced":1,"passive":1,"ultimate":1}
