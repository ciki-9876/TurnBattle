extends RefCounted

const Kit=preload("res://squad.gd")
const TOTAL=[18,23,27,30,34,32]
const NIGHTS=["接敌","重甲推进","高速突袭","混合编队","重装集群","首领：反刍"]
const UP=["攻击力 +15%","全队速度 +10","基地恢复 45 HP","全队击破伤害 +35%","每次行动额外回能 6","护盾量 +40%"]
const OFFER=[[0,1,2],[3,4,5],[0,4,2],[3,1,5],[0,4,2]]
var rng=RandomNumberGenerator.new()
var members=[]
var enemies=[]
var events=[]
var upgrades=[0,0,0,0,0,0]
var state="ready"
var wave=0
var hp=0.0
var capacity=0.0
var shield=0.0
var spawned=0
var serial=0
var spawn_cd=0.0
var summon_cd=0.0
var kills=0
var leaks=0
var totals=[]
var operation=0

func setup(loadouts,seed_value):
	rng.seed=seed_value
	members.clear()
	upgrades=[0,0,0,0,0,0]
	capacity=0
	for i in 4:
		var s=Kit.stats(i,loadouts[i])
		capacity+=s.hp
		members.append({"s":s,"build":loadouts[i].duplicate(true),"cd":0.0,"energy":0.0,"last":"待命","flash":0.0,"dealt":0.0,"ults":0})
	hp=capacity
	shield=0
	kills=0
	serial=0
	wave=0
	advance()

func advance():
	wave+=1
	state="fight"
	spawned=0
	spawn_cd=0
	summon_cd=8
	leaks=0
	totals=[0,0,0.0,0.0]
	enemies.clear()
	events.clear()
	for i in 4:members[i].cd=i*0.12

func choose(slot):
	if state!="draft" or slot<0 or slot>=3:return
	var id=OFFER[wave-1][slot]
	upgrades[id]+=1
	if id==2:hp=minf(capacity,hp+45)
	advance()

func spawn(k):
	serial+=1
	var h=roundi([62+wave*9,100+wave*14,47+wave*8,1350][k]*[1.0,1.22,1.45][operation])
	var t=[2,4,2,9][k]
	enemies.append({"p":Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(319,370),"k":k,"id":serial,"hp":float(h),"max":h,"armor":[20,70,12,55][k],"t":t,"tmax":t,"broken":0.0,"mark":0.0,"shred":0.0,"shred_power":0.0,"age":0.0,"bite":0.0,"hit":0.0})

func effect(kind,who,p,text="",origin=null):
	events.append({"k":kind,"i":who,"p":p,"src":origin,"text":text,"life":0.64,"max":0.64})

func gain(i,n):
	members[i].energy=minf(100,members[i].energy+n*members[i].s.regen)

func apply_damage(i,e,raw,can_crit=true):
	var a=members[i]
	var critical=can_crit and rng.randf()<a.s.crit
	var defense=e.armor*(1-e.shred_power if e.shred>0 else 1.0)
	var value=maxi(1,roundi(raw*(1+a.s.cdmg if critical else 1.0)*100/(100+defense)*(1.25 if e.broken>0 else 1.0)))
	a.dealt+=minf(maxf(e.hp,0),value)
	e.hp-=value
	e.hit=0.17
	return ("暴击 " if critical else "")+str(value)

func hit(i,e,mult,cut,kind,origin=null):
	if e.hp<=0:return
	var a=members[i]
	var power=a.s.atk*(1+0.15*upgrades[0])
	var txt=apply_damage(i,e,power*mult)
	effect(kind,i,e.p,txt,origin)
	if e.broken<=0 and cut>0 and e.hp>0:
		e.t-=cut
		if e.t<=0:
			var extra=apply_damage(i,e,power*0.65*(1+a.s.brk+upgrades[3]*0.35),false)
			e.broken=2.8
			totals[0]+=1
			effect("break",i,e.p,"击破 "+extra)
			if members[0].build.soul>=6:gain(2,12)

func act(i,near):
	var a=members[i]
	var b=a.build
	var ult=a.energy>=100
	var candidates=[]
	for e in near:
		if e.hp>0 and e.p.length()<[185,275,265,235][i]:candidates.append(e)
	if candidates.is_empty():return false
	if ult:
		a.energy=0
		a.ults+=1
	var target=candidates[0]
	var title=""
	match i:
		0:
			title="震荡齐射" if ult else "霰弹射击"
			for e in candidates.slice(0,3 if ult else 1):
				e.shred=4+(2 if b.soul>=1 else 0)
				e.shred_power=0.36 if b.signature else 0.20
				e.p+=e.p.normalized()*(7 if e.k==3 else 24)
				hit(i,e,1.65 if ult else 0.88,3 if ult else 2,"bullet")
		1:
			title="群体电击" if ult else "电弧标记"
			for e in candidates.slice(0,(4 if ult else 2)+(1 if b.soul>=1 else 0)):
				e.mark=5.5+(2 if b.signature else 0)
				hit(i,e,1.25 if ult else 0.40,1 if ult else 0,"arc")
			if ult and b.soul>=6:gain(2,25)
		2:
			title="超载激光" if ult else "聚焦激光"
			for e in candidates:
				if e.max>target.max:target=e
			var mult=(3.5 if ult else 1.40)
			if target.mark>0 and b.signature:mult*=1.22
			if target.broken>0 and b.soul>=1:mult*=1.3
			hit(i,target,mult,2 if ult else 1,"laser")
			if target.mark>0:
				var chain=0
				for e in candidates:
					if e==target or e.mark<=0:continue
					hit(i,e,mult*0.55,0,"chain",target.p)
					totals[1]+=1
					chain+=1
					if chain>=(2 if b.soul>=6 else 1):break
		3:
			title="群体充能" if ult else "部署护盾"
			var old=shield
			shield=minf(capacity*0.32,shield+a.s.defense*(0.90 if ult else 0.25)*(1+0.4*upgrades[5])*(1.20 if b.signature else 1.0))
			totals[2]+=shield-old
			if shield-old>=0.5:effect("shield",i,Vector2.ZERO,"护盾 +%d"%roundi(shield-old))
			gain(2,14 if ult else 5)
			if b.soul>=1:gain(0,5)
			if ult:
				for j in [0,1]:gain(j,12)
				if b.soul>=6:hp=minf(capacity,hp+0.25*a.s.defense)
			hit(i,target,1.45 if ult else 0.55,0,"bullet")
	a.last=("终结技 · " if ult else "")+title
	a.flash=1.0
	if not ult:gain(i,22+6*upgrades[4])
	return true

func step(dt):
	if state!="fight":return
	spawn_cd-=dt
	if spawned<TOTAL[wave-1] and spawn_cd<=0:
		var k=1 if wave>=2 and spawned%4==1 else 0
		if wave>=3 and spawned%4==2:k=2
		if wave>=5 and spawned%5==3:k=1
		if wave==6 and spawned==5:k=3
		spawn(k)
		spawned+=1
		spawn_cd=([1.25,1.15,1.02,0.92,0.85,0.85][wave-1]+rng.randf_range(-0.2,0.2))*[1.0,0.92,0.84][operation]
	var summon=false
	for e in enemies:
		e.age+=dt
		e.hit-=dt
		e.mark-=dt
		e.shred-=dt
		if e.broken>0:
			e.broken-=dt
			if e.broken<=0:e.t=e.tmax
		else:e.p=e.p.move_toward(Vector2.ZERO,dt*[18,14,31,12][e.k])
		if e.k==3:
			summon_cd-=dt
			if summon_cd<=0:summon=true;summon_cd=7
	if summon:spawn(2)
	var near=enemies.duplicate()
	near.sort_custom(func(x,y):return x.p.length_squared()<y.p.length_squared())
	for i in [1,0,2,3]:
		var a=members[i]
		a.flash=maxf(0,a.flash-dt*2)
		a.cd-=dt
		if a.cd<=0 and act(i,near):
			a.cd=[1.65,2.55,1.9,3.45][i]*100/(a.s.spd+10*upgrades[1])
	for e in enemies.duplicate():
		if e.hp<=0:
			kills+=1
			enemies.erase(e)
		elif e.p.length()<=28 and e.broken<=0:
			e.bite-=dt
			if e.bite>0:continue
			var raw=[12,18,15,40][e.k]
			var def=0.0
			for a in members:def+=a.s.defense*0.25
			var dmg=raw*100/(100+def)
			var absorbed=minf(shield,dmg)
			shield-=absorbed
			totals[3]+=absorbed
			hp=maxf(0,hp-dmg+absorbed)
			leaks+=1
			if e.k==3:e.bite=2
			else:enemies.erase(e)
			if hp<=0:state="lost";return
	for f in events.duplicate():
		f.life-=dt
		if f.life<=0:events.erase(f)
	if enemies.is_empty() and spawned>=TOTAL[wave-1]:state="won" if wave==6 else "draft"
