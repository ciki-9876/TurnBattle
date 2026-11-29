extends "res://illustration.gd"

const Core=preload("res://battle.gd")
const Kit=preload("res://squad.gd")
var sim=Core.new()
var builds=Kit.defaults()
var panel=false
var selected=0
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
		for i in 4:
			var b=cfg.get_value("formation",str(i),{})
			if not b is Dictionary:continue
			if typeof(b.get("signature"))==TYPE_BOOL:builds[i].signature=b.signature
			if typeof(b.get("soul"))==TYPE_INT:builds[i].soul=clampi(b.soul,0,6)
			var g=b.get("gear",[])
			if g is Array and g.size()==5:
				for j in 5:builds[i].gear[j]=1 if g[j]==1 else 0
	for i in 4:
		var a=AudioStreamPlayer.new()
		add_child(a)
		players.append(a)
		var w=AudioStreamWAV.new()
		var data=PackedByteArray()
		for j in 2300:
			var t=j/2300.0
			data.append(roundi(30*pow(1-t,2)*sin(j*[0.061,0.15,0.19,0.10][i]*(1-0.35*t))) & 255)
		w.format=AudioStreamWAV.FORMAT_8_BITS
		w.mix_rate=22050
		w.data=data
		sounds.append(w)

func save_builds():
	var cfg=ConfigFile.new()
	for i in 4:cfg.set_value("formation",str(i),builds[i])
	message="已保存至本机" if cfg.save("user://formation-v2.cfg")==OK else "本次已应用，保存失败"

func begin():
	sim.setup(builds,randi())
	rate=1
	freeze=false
	panel=false

func _process(dt):
	clock+=dt
	if sim.state=="fight" and not panel and not freeze:
		var old=[]
		for a in sim.members:old.append(a.flash)
		for j in rate:sim.step(minf(dt,0.065))
		if not muted:
			for i in 4:
				if sim.members[i].flash>old[i]:
					players[cursor].stream=sounds[i]
					players[cursor].play()
					cursor=(cursor+1)%4
	queue_redraw()

func terminal():return sim.state in ["ready","won","lost"]
func box(x,y,w,h):return Rect2(x,y,w,h)
func card(i):return box(84+351*i,340,332,122)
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
		if key in [KEY_ESCAPE,KEY_C] or (click and box(1012,34,150,42).has_point(p)):panel=false;return
		for i in 4:
			if key==KEY_1+i or (click and box(36,130+i*77,195,62).has_point(p)):selected=i;return
		if click and terminal():
			var b=builds[selected]
			if box(249,332,409,46).has_point(p):b.signature=not b.signature;save_builds()
			for j in 5:
				if box(249,410+j*44,409,39).has_point(p):
					b.gear[j]=1-b.gear[j];save_builds()
			if box(706,366,48,40).has_point(p):b.soul=maxi(0,b.soul-1);save_builds()
			if box(1082,366,48,40).has_point(p):b.soul=mini(6,b.soul+1);save_builds()
		return
	if key==KEY_C or (click and box(28,695,185,44).has_point(p)):
		panel=true;message="";return
	if sim.state!="draft" and click and box(864,240,309,328).has_point(p):
		selected=clampi(int((p.y-240)/82),0,3);panel=true;return
	if click and box(1030,695,140,44).has_point(p):muted=not muted
	if terminal():
		if key==KEY_ENTER or (click and box(53,586,228,54).has_point(p)):begin()
	elif sim.state=="draft":
		for i in 3:
			if key==KEY_1+i or (click and card(i).has_point(p)):sim.choose(i);return
	elif sim.state=="fight":
		if key in [KEY_SPACE,KEY_ESCAPE] or (click and box(875,695,140,44).has_point(p)):freeze=not freeze
		if key==KEY_F or (click and box(719,695,140,44).has_point(p)):rate=3-rate

func _draw():
	rect(0,0,1200,760,DARK)
	if panel:
		build_page()
		return
	label(28,53,"心夜值班室",30,CREAM,true)
	label(219,51,"NIGHT DESK   /   基地防卫",16,GOLD)
	label(968,48,"基地防卫    /    03",17,PAPER)
	stage()
	for i in [0,1]:person(C+STATIONS[i],i,0 if terminal() else sim.members[i].flash)
	lamp()
	for i in [2,3]:person(C+STATIONS[i],i,0 if terminal() else sim.members[i].flash)
	if terminal():
		label(51,134,"OPERATION   /   黎明防线",16,GOLD)
		label(51,201,{"ready":"守住基地，直到天亮。","won":"防守成功","lost":"基地失守"}[sim.state],43,CREAM,true)
		label(53,244,"四人自动攻击。战前配置角色，波间选择强化。" if sim.state=="ready" else "第 %d 波   /   击杀 %d   /   剩余基地生命 %d"%[sim.wave,sim.kills,ceili(sim.hp)],19,PAPER)
		btn(box(53,586,228,54),"开始防守    ENTER",true)
		for i in 3:thought(Vector2(243+i*175,500+i%2*24),i,clock,0,i)
	else:
		label(45,123,"WAVE  %02d / 06"%sim.wave,17,GOLD,true)
		label(45,157,Core.NIGHTS[sim.wave-1],23)
		for e in sim.enemies:
			var p=pt(e.p)
			thought(p,e.k,e.age,e.hit,e.id)
			if e.mark>0:ring(p,15,6,MINT,1.6)
			if e.shred>0:label(p.x+14,p.y-9,"↓防",11,GOLD)
			rect(p.x-14,p.y+7,28,3,INK)
			rect(p.x-14,p.y+7,28*clampf(e.hp/e.max,0,1),3,RED)
			rect(p.x-14,p.y+12,28*clampf(float(e.t)/e.tmax,0,1),2,CREAM)
		for f in sim.events:draw_fx(f)
		label(43,649,"绿环：标记    /    白条：韧性    /    韧性清零：眩晕并受到更多伤害",14,PAPER)
	sidebar()
	btn(box(28,695,185,44),"C    角色 / 配装")
	btn(box(719,695,140,44),"F    速度 ×%d"%rate)
	btn(box(875,695,140,44),"空格    继续" if freeze else "空格    暂停")
	btn(box(1030,695,140,44),"M    声音"+("关" if muted else "开"))
	if freeze and sim.state=="fight":
		rect(22,84,824,590,Color(DARK,0.83))
		label(301,361,"战斗已暂停",38)
		label(312,409,"按空格继续防守",20,GOLD)
	if sim.state=="draft":draft_page()

func draw_fx(f):
	var p=pt(f.p)-Vector2(0,12)
	var a=C+STATIONS[f.i]-Vector2(0,20) if f.src==null else pt(f.src)-Vector2(0,12)
	var r=clampf(f.life/f.max,0,1)
	var col=UNIFORMS[f.i]
	if f.k in ["laser","chain"]:
		line(a,p,Color(col,r*0.6),5*r+1)
		line(a,p,Color(CREAM,r),1.5)
	elif f.k=="bullet":
		var tip=a.lerp(p,minf(1,(1-r)*6))
		line(tip,tip-(p-a).normalized()*10,Color(GOLD,r),3)
	elif f.k=="arc":line(a,a.lerp(p,0.5)+Vector2(0,8),Color(MINT,r),2);line(a.lerp(p,0.5)+Vector2(0,8),p,Color(MINT,r),2)
	elif f.k=="shield":ring(C,86,45,Color(BLUE,r),3)
	label(p.x-12,p.y-14-(1-r)*22-(16 if f.k=="break" else 0),f.text,14,Color(GOLD if f.k=="break" or f.text.begins_with("暴击") else CREAM,r),true)

func sidebar():
	rect(861,84,312,590,PAPER)
	label(887,125,"防卫小队",26,INK,true)
	label(887,177,"基地生命   %d / %d"%[ceili(sim.hp),ceili(sim.capacity)] if sim.wave else "基地生命   /   待部署",17,PLUM)
	if sim.wave:
		rect(887,189,255,5,FADE)
		rect(887,189,255*sim.hp/sim.capacity,5,MINT.darkened(0.3))
	label(887,222,"护盾   %d"%ceili(sim.shield),15,PLUM)
	for i in 4:
		var y=250+i*82
		person(Vector2(907,y+36),i,0)
		label(939,y+6,Kit.NAMES[i]+"   "+Kit.ROLE[i],17,INK,true)
		label(939,y+32,Kit.WEAPON[i] if sim.wave==0 else sim.members[i].last,14,PLUM)
		rect(938,y+44,195,3,FADE)
		if sim.wave:rect(938,y+44,195*sim.members[i].energy/100,3,Color("#478c83"))
	label(886,615,"点击队员查看属性与装备",16,PLUM)
	label(886,649,"全队击杀   %03d"%sim.kills,17,INK,true)

func draft_page():
	rect(0,81,1200,595,Color(DARK,0.97))
	label(83,168,"AFTER ACTION   /   战斗报告",17,GOLD)
	label(81,237,"第 %d 波防守成功"%sim.wave,38,CREAM,true)
	label(84,286,"击破 %d 次    激光传导 %d 次    护盾吸收 %d    基地受袭 %d 次"%[sim.totals[0],sim.totals[1],roundi(sim.totals[3]),sim.leaks],18,MINT)
	for j in 3:
		var r=card(j)
		draw_rect(r,CREAM if r.has_point(get_local_mouse_position()) else PAPER)
		label(r.position.x+18,379,"0%d    /    全队强化"%(j+1),15,PLUM)
		label(r.position.x+18,430,Core.UP[Core.OFFER[sim.wave-1][j]],22,INK,true)
	label(84,531,"按 1 / 2 / 3 或点击强化，进入下一波。",19,PAPER)
	label(84,591,"下波敌情    /    "+Core.NIGHTS[sim.wave],16,GOLD)

func build_page():
	var i=selected
	var b=builds[i]
	var s=Kit.stats(i,b)
	label(35,63,"编队整备",32,CREAM,true)
	label(205,60,"LOADOUT   /   "+("自由试装，变更自动保存" if terminal() else "作战中，仅查看"),16,MINT)
	btn(box(1012,34,150,42),"返回    ESC")
	for j in 4:
		btn(box(36,130+j*77,195,62),"%02d   %s"%[j+1,Kit.NAMES[j]],j==i)
	label(250,127,Kit.NAMES[i]+"     "+Kit.ROLE[i],27,CREAM,true)
	label(250,171,Kit.SKILL[i],18,PAPER)
	label(250,204,Kit.ULT[i],18,GOLD)
	line(Vector2(249,232),Vector2(1130,232),FADE)
	label(249,267,"专武  /  WEAPON",17,MINT,true)
	label(249,306,Kit.PASSIVE[i] if b.signature else "制式武器：无专属被动",16,PAPER)
	btn(box(249,332,409,46),(Kit.WEAPON[i]+"  ·  攻击 +5" if b.signature else "制式武器  ·  攻击 +2")+("    ⇄" if terminal() else ""))
	label(249,401,"遗器  /  五件装备，点击部位切换套系",15,MINT,true)
	for j in 5:
		var n=b.gear[j]
		var k=Kit.KEYS[n][j]
		btn(box(249,410+j*44,409,39),"%s      %s      %s +%s"%[Kit.SLOT[j],Kit.SET[n],Kit.STAT[k],Kit.number(k,Kit.VAL[n][j])])
	var na=b.gear.count(0)
	label(249,658,"突击 %d/5：2件 攻击+12%%，4件 暴伤+25%%"%na,15,GOLD if na>=2 else FADE)
	label(249,685,"壁垒 %d/5：2件 防御+15%%，4件 回能+16%%"%(5-na),15,GOLD if 5-na>=2 else FADE)
	label(707,266,"最终属性   /   战前面板",17,MINT,true)
	var keys=["hp","atk","defense","spd","crit","cdmg","brk","regen"]
	for j in 8:
		var k=keys[j]
		label(706+(j%4)*114,299+floori(j/4.0)*29,Kit.STAT[k].replace("能量恢复效率","回能效率")+" "+Kit.number(k,s[k]),14,PAPER)
	btn(box(706,366,48,40),"－")
	btn(box(1082,366,48,40),"＋")
	label(783,394,"星魂    E%d / E6"%b.soul,22,GOLD,true)
	var souls=Kit.soul_lines(i)
	for j in 6:label(707,443+34*j,"E%d   %s"%[j+1,souls[j]],15,MINT if b.soul>j else PAPER)
	label(707,682,message if message!="" else "生命合计为基地生命；防御均值抵减基地所受伤害。",15,MINT)
