extends RefCounted

const NAMES=["陆砾","弦青","祁曜","白塔"]
const ROLE=["前卫 · 物理","支援 · 雷电","主攻 · 光束","防护 · 工程"]
const SKILL=["霰弹：攻击 88%，削韧 2、击退并降低防御。","电弧：攻击 40%，标记最近的两个目标。","激光：攻击 140%，优先重敌；标记间传导 55%。","机枪：攻击 55%；按自身防御生成护盾，为祁曜回能 5。"]
const ULT=["震荡齐射：最多 3 个目标，攻击 165%，削韧 3。","群体电击：最多 4 个目标，攻击 125%，标记并削韧。","超载激光：攻击 350%，削韧 2，保留传导。","群体充能：强化护盾及子弹，为三名队友恢复能量。"]
const WEAPON=["断层霰弹枪","双频电弧枪","日冕激光炮","堡垒发生器"]
const PASSIVE=["破甲由 20% 提升至 36%","标记持续时间由 5.5 秒延至 7.5 秒","攻击标记目标时伤害提高 22%","生成的护盾量提高 20%"]
const E1=["破甲持续时间 +2 秒","标记目标数 +1","攻击击破目标时伤害 +30%","部署护盾时也为陆砾回能 5"]
const E6=["全队每次击破为祁曜回能 12","终结技额外为祁曜回能 25","激光可传导至第二个标记目标","终结技按自身防御的 25% 修复基地"]
const SLOT=["头部","手部","躯干","足部","核心"]
const SET=["突击","壁垒"]
const STAT={"hp":"生命","atk":"攻击","defense":"防御","spd":"速度","crit":"暴击率","cdmg":"暴击伤害","brk":"击破特攻","regen":"能量恢复效率"}
const KEYS=[["hp","atk","crit","spd","brk"],["hp","defense","defense","spd","regen"]]
const VAL=[[5,4,0.065,5,0.20],[12,4,6,3,0.12]]
const BASE=[[52,20,22,100,0.10,0.50,0.25,1.0],[34,16,12,111,0.10,0.50,0.05,1.12],[35,27,10,96,0.22,0.65,0.10,1.0],[48,15,25,98,0.05,0.5,0.0,1.1]]

static func defaults():
	var out=[]
	for i in 4:out.append({"signature":true,"soul":0,"gear":[1,1,1,1,1] if i==3 else [0,0,0,0,0]})
	return out

static func stats(i,b):
	var s={}
	var order=["hp","atk","defense","spd","crit","cdmg","brk","regen"]
	for j in 8:s[order[j]]=float(BASE[i][j])
	s.atk+=5 if b.signature else 2
	for j in 5:s[KEYS[b.gear[j]][j]]+=VAL[b.gear[j]][j]
	var n=b.gear.count(0)
	if n>=2:s.atk*=1.12
	if n>=4:s.cdmg+=0.25
	if 5-n>=2:s.defense*=1.15
	if 5-n>=4:s.regen+=0.16
	if b.soul>=2:s.spd+=8
	if b.soul>=3:s.atk*=1.15
	if b.soul>=4:s.regen+=0.20
	if b.soul>=5:s.defense*=1.2;s.brk+=0.30
	return s

static func soul_lines(i):
	return [E1[i],"速度 +8","攻击 +15%","能量恢复效率 +20%","防御 +20%，击破特攻 +30%",E6[i]]

static func number(k,v):
	return "%d%%"%roundi(v*100) if k in ["crit","cdmg","brk","regen"] else str(roundi(v))
