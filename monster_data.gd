extends RefCounted

# Data-only monster definitions. Battle execution reads the same records shown by the codex.
const DEFINITIONS=[
	{
		"id":0,"kind":"ship","name":"游荡者侦察艇","rank":"敌对舰艇 · 均衡型","description":"来自未知恒星系的轻型侦察艇。它会选择最短的径向轨道逼近行星 X，并在接触前发动热能散射。",
		"hp_base":62,"hp_per_wave":9,"armor":20,"speed":18,"attack":12,"toughness":2,"break_resist":0.05,
		"resistances":{"physical":0.05,"fire":0.0,"lightning":0.05,"light":0.0,"wind":0.0},
		"passive":{"id":"shard_echo","name":"残片反冲","trigger":"on_death","description":"被击毁时向随机轨道弹出一枚碎片。","path_type":"bounce","bounce_count":1,"effects":[{"type":"damage","multiplier":0.65,"damage_type":"physical"}]},
		"skills":[{"id":"ember_scatter","name":"热压散射","kind":"active","cooldown":7.0,"range":205.0,"path_type":"bounce","bounce_count":2,"description":"向两个随机方向发射热能弹，干扰对应轨道上的战舰。","effects":[{"type":"damage","multiplier":0.72,"damage_type":"fire"},{"type":"slow","duration":1.4,"amount":0.18}]}]
	},
	{
		"id":1,"kind":"ship","name":"磁壳袭掠艇","rank":"敌对舰艇 · 重装型","description":"外壳覆有磁性矿物的袭掠舰。推进速度较慢，但擅长承受炮火并以震荡武器横扫相邻方向。",
		"hp_base":100,"hp_per_wave":14,"armor":70,"speed":14,"attack":18,"toughness":4,"break_resist":0.22,
		"resistances":{"physical":0.20,"fire":0.05,"lightning":0.0,"light":0.10,"wind":0.05},
		"passive":{"id":"cast_shell","name":"自适应装甲","trigger":"always","damage_taken_mult":0.86,"description":"装甲韧性未被击破时，受到的伤害降低 14%。"},
		"skills":[{"id":"seismic_cleave","name":"震荡鱼雷","kind":"active","cooldown":9.0,"range":155.0,"path_type":"split","description":"沿所在方向和相邻方向发射冲击鱼雷。","effects":[{"type":"damage","multiplier":1.15,"damage_type":"physical"},{"type":"slow","duration":2.0,"amount":0.28}]}]
	},
	{
		"id":2,"kind":"ship","name":"裂隙猎杀艇","rank":"敌对舰艇 · 高速型","description":"利用短距空间折叠快速穿行的猎杀艇。它会高速切入行星 X 的近轨，并抽取临近战舰的能量。",
		"hp_base":47,"hp_per_wave":8,"armor":12,"speed":31,"attack":15,"toughness":2,"break_resist":0.08,
		"resistances":{"physical":0.0,"fire":0.0,"lightning":0.0,"light":0.0,"wind":0.16},
		"passive":{"id":"fracture_momentum","name":"裂隙推进器","trigger":"always","move_speed_mult":1.12,"description":"推进器超频，航速提高 12%。"},
		"skills":[{"id":"wind_lash","name":"轨道切入","kind":"active","cooldown":6.5,"range":260.0,"path_type":"single","description":"沿当前接近方向切入，以风压冲击并抽取对应战舰的能量。","effects":[{"type":"damage","multiplier":1.35,"damage_type":"wind"},{"type":"energy_drain","amount":10}]}]
	},
	{
		"id":3,"kind":"ship","name":"寂潮收割者","rank":"敌对旗舰 · 重装召援型","description":"在恒星系间追猎迁徙行星的巨型收割舰。它以环域炮火封锁多方向，并投放猎杀艇持续追击。",
		"hp_base":1350,"hp_per_wave":0,"armor":55,"speed":12,"attack":40,"toughness":9,"break_resist":0.58,
		"resistances":{"physical":0.25,"fire":0.12,"lightning":0.05,"light":0.10,"wind":0.12},
		"passive":{"id":"consume_remains","name":"残骸再铸","trigger":"on_summon","heal_on_summon":55.0,"description":"每次放出猎杀艇后回收残骸，恢复 55 点耐久。"},
		"skills":[
			{"id":"consuming_tide","name":"轨道齐射","kind":"active","cooldown":11.0,"range":250.0,"path_type":"all","description":"向六个轨道方向发动环域炮击，并干扰各方向的战舰。","effects":[{"type":"damage","multiplier":0.56,"damage_type":"physical"},{"type":"slow","duration":2.2,"amount":0.24}]},
			{"id":"call_riftlings","name":"猎杀艇投放","kind":"active","cooldown":14.0,"range":285.0,"path_type":"bounce","bounce_count":2,"description":"向两个随机方向投放裂隙猎杀艇。","effects":[{"type":"spawn","monster_id":2}]}
		]
	},
	{
		"id":4,"kind":"asteroid","name":"漂砾小行星","rank":"自然天体 · 高密度","description":"没有智能与主动技能的矿质天体。行星 X 的引力会改变它的轨迹；被战舰击碎可避免撞击。",
		"hp_base":76,"hp_per_wave":8,"armor":28,"speed":38,"attack":29,"toughness":3,"break_resist":0.15,"radius":24.0,"gravity":64.0,
		"resistances":{"physical":0.10,"fire":0.0,"lightning":0.0,"light":0.0,"wind":0.0},"passive":{},"skills":[]
	},
	{
		"id":5,"kind":"asteroid","name":"炽尾陨石","rank":"自然天体 · 高速碎块","description":"受引力牵引并高速翻滚的炽热陨石。它没有智能与主动技能，靠近行星后若不被击碎便会造成强烈碰撞。",
		"hp_base":43,"hp_per_wave":5,"armor":8,"speed":55,"attack":39,"toughness":1,"break_resist":0.0,"radius":15.0,"gravity":92.0,
		"resistances":{"physical":0.0,"fire":-0.12,"lightning":0.0,"light":0.0,"wind":0.0},"passive":{},"skills":[]
	}
]

const PATH_NAMES={"single":"单向扇区","split":"相邻三向","all":"环域六向","bounce":"随机弹射"}

static func definition(monster_id):
	return DEFINITIONS[clampi(int(monster_id),0,DEFINITIONS.size()-1)]
