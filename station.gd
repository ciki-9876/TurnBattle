extends "res://defense.gd"

const Logbook=preload("res://station_log.gd")
const SCENE_NAMES=["观测站","行动部署","基地研发","委托中心","行动档案","系统设置","行动结算"]
const PAGES=["home","ops","lab","tasks","archive","settings","result"]
const SUB=["COMMAND STATION","OPERATIONS","DEVELOPMENT","CONTRACTS","FIELD RECORDS","PREFERENCES","DEBRIEF"]
const BRIEF=["标准强度。击退六波敌人，消灭首领反刍。","敌人生命 +22%，增援间隔缩短 8%。","敌人生命 +45%，增援间隔缩短 16%。"]
var book=Logbook.new()
var page="home"
var op=0
var buttons=[]
var confirm=""
var note=""
var source="home"
var reserve=[]
var report={}

func _ready():
	super()
	book.load_local()
	muted=book.data.muted
	volume()

func volume():
	for a in players:a.volume_db=linear_to_db(maxf(0.0001,book.data.volume/100.0))

func deploy(resume=false):
	reserve=builds.duplicate(true)
	var cp=book.data.checkpoint
	if resume:
		if cp.is_empty():return
		op=cp.op
		builds=cp.builds.duplicate(true)
	sim.operation=op
	begin()
	rate=book.data.speed
	if resume:
		sim.wave=cp.wave-1
		sim.advance()
		sim.hp=cp.hp
		sim.capacity=cp.cap
		sim.shield=cp.shield
		sim.kills=cp.kills
		sim.upgrades=cp.mods.duplicate()
		sim.rng.state=cp.random
		for i in 4:
			sim.members[i].energy=cp.actors[i][0]
			sim.members[i].dealt=cp.actors[i][1]
			sim.members[i].ults=cp.actors[i][2]
	else:
		sim.capacity+=book.data.lab[0]*16
		sim.hp=sim.capacity
		sim.shield=book.data.lab[2]*10
		for a in sim.members:a.energy=book.data.lab[1]*8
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
		super(dt)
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

func act(id):
	match id:
		"close":confirm=""
		"exit":confirm="exit"
		"back":go("home")
		"ops","lab","tasks","archive","settings":go(id)
		"roster":
			source=page
			page="roster"
			panel=true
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
		_:
			var i=int(id.right(1))
			if id.begins_with("op") and i<=book.data.open:op=i
			if id.begins_with("lab:"):
				note="升级完成，下次新行动生效。" if book.train(i) else "无法升级：补给不足或已达上限。"
			if id.begins_with("claim:"):
				note="已领取 %d 补给。"%Logbook.BOUNTY[i] if book.claim(i) else "尚未完成，或已经领取。"
	buttons.clear()
	queue_redraw()

func _unhandled_input(ev):
	var k=ev.keycode if ev is InputEventKey and ev.pressed and not ev.echo else 0
	var click=ev is InputEventMouseButton and ev.pressed and ev.button_index==MOUSE_BUTTON_LEFT
	var point=ev.position if click else Vector2.ZERO
	if confirm!="":
		if k==KEY_ESCAPE:act("close")
		elif k==KEY_ENTER:act("accept")
		elif click:
			if box(601,406,196,50).has_point(point):act("accept")
			elif box(399,406,183,50).has_point(point):act("close")
		return
	if page=="roster":
		super(ev)
		if not panel:go(source)
		return
	if page=="battle":
		if not panel and (k==KEY_H or (click and box(230,695,202,44).has_point(point))):act("suspend");return
		var old=sim.wave
		var prev=muted
		super(ev)
		if muted!=prev:book.data.muted=muted;book.save()
		if sim.wave!=old:book.checkpoint(sim,op,builds)
		return
	if k==KEY_ESCAPE:
		act("exit" if page=="home" else "back")
		return
	if page=="home":
		if k==KEY_ENTER:act("ops" if book.data.checkpoint.is_empty() else "resume");return
		if k==KEY_C:act("roster");return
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
		draw_rect(r,Color("#302f3d"))
		label(r.position.x+12,r.position.y+r.size.y*0.66,text,15,Color("#aba3ad"))

func _draw():
	buttons.clear()
	if page=="roster":
		rect(0,0,1200,760,DARK)
		build_page()
	elif page=="battle":
		super()
		if not panel:control(box(230,695,202,44),"H    返回观测站","suspend")
	else:
		rect(0,0,1200,760,DARK)
		var i=PAGES.find(page)
		label(39,48,"N / D",22,GOLD,true)
		line(Vector2(111,22),Vector2(111,54),FADE)
		label(130,47,"心夜值班室    /    "+SUB[i],17,PAPER,true)
		label(852,46,"补给   %04d"%book.data.credits,17,GOLD,true)
		label(1030,46,"本地档案   01",15,MINT)
		line(Vector2(38,69),Vector2(1160,69),PLUM,2)
		if page=="home":home_page()
		else:
			label(43,119,"STATION   /   "+SUB[i],14,MINT,true)
			label(41,176,SCENE_NAMES[i],40,CREAM,true)
			control(box(1008,103,150,45),"返回主菜单","back")
			match page:
				"ops":ops_page()
				"lab","tasks":growth_page()
				"archive":archive_page()
				"settings":settings_page()
				"result":result_page()
		line(Vector2(40,704),Vector2(1160,704),PLUM,2)
		label(40,735,book.error if book.error!="" else (note if note!="" else "NIGHT DESK     /     单人防卫行动"),14,RED if book.error!="" else PAPER)
		label(975,735,"本地版本     0.3",14,FADE)
	if confirm!="":modal()

func skyline():
	var r=box(40,100,741,420)
	draw_rect(r,Color("#303346"))
	for j in 10:rect(40,100+j*42,741,42,Color("#303346").lerp(Color("#755765"),j/11.0))
	for j in 52:
		draw_circle(Vector2(50+fmod(j*129.4,711),109+fmod(j*57.61,183)),1 if j%5 else 2,Color(PAPER,0.62))
	var moon=Vector2(646,205)
	for j in 4:draw_circle(moon,61-6*j,Color(GOLD,0.035))
	draw_circle(moon,33,Color("#ffe1a1"))
	for j in 28:
		var x=40+j*26
		var h=35+int(fmod(j*28.7,89))
		rect(x,418-h,26,h,Color("#484353"))
	for j in 17:
		var x=40+j*44
		var h=50+int(fmod(j*31.9,97))
		rect(x,470-h,38,h,Color("#292b3b"))
		for n in 5:
			if (j+n)%3:rect(x+6+(n%2)*14,476-h+int(n/2)*16,6,3,Color(GOLD,0.49))
	rect(40,469,741,51,Color("#21222f"))
	for j in [0,1,2,3]:person(Vector2(558+j*48,477),j,0)
	rect(40,100,741,420,Color(0,0,0,0.04))
	rect(61,125,192,29,INK)
	label(72,145,"FIELD STATION   /   07",13,GOLD,true)
	label(68,231,"夜间观测站",53,CREAM,true)
	label(71,272,"黎明防卫指挥部",23,PAPER)
	label(67,500,"当前编制    /    四人防卫小队",15,MINT,true)

func home_page():
	skyline()
	var cp=book.data.checkpoint
	rect(803,100,355,420,PAPER)
	label(829,141,"DUTY BOARD   /   行动简报",15,PLUM,true)
	label(828,207,"待命" if cp.is_empty() else "行动待恢复",37,INK,true)
	label(829,251,"已开放战区    %d / 3"%(book.data.open+1),18,PLUM)
	label(829,290,"防守成功        %d 次"%book.data.wins,18,PLUM)
	var pending=0
	for i in 4:
		if not book.data.claimed[i] and book.progress(i)>=Logbook.TARGET[i]:pending+=1
	label(829,329,"可领取委托    %d 项"%pending,18,PLUM)
	if cp.is_empty():
		label(829,389,"下一行动：选择战区与编队",16,PLUM)
		control(box(828,419,303,62),"部署行动       ENTER","ops",true)
	else:
		label(829,381,"%s   ·   第 %d 波检查点"%[Logbook.OPS[cp.op],cp.wave],16,PLUM)
		control(box(828,394,303,48),"继续行动       ENTER","resume",true)
		control(box(828,451,303,48),"部署新行动","ops")
	var names=["编队整备","基地研发","委托中心","行动档案","系统设置"]
	var tags=["SQUAD","RESEARCH","CONTRACTS","ARCHIVE","SYSTEM"]
	var ids=["roster","lab","tasks","archive","settings"]
	for j in 5:
		var r=box(40+j*226,545,214,116)
		draw_rect(r,PLUM.lightened(0.08) if r.has_point(get_local_mouse_position()) else PLUM)
		rect(r.position.x,545,214,3,[MINT,GOLD,RED,BLUE,FADE][j])
		label(r.position.x+15,579,"0%d   /   %s"%[j+1,tags[j]],13,MINT)
		label(r.position.x+15,630,names[j],24,CREAM,true)
		buttons.append({"r":r,"id":ids[j]})
	control(box(1023,665,135,32),"退出游戏","exit")

func ops_page():
	for i in 3:
		var r=box(42+i*377,221,360,256)
		draw_rect(r,PAPER if i==op else PLUM)
		var c=INK if i==op else CREAM
		label(r.position.x+20,264,"SECTOR  /  0%d"%(i+1),17,c)
		label(r.position.x+20,319,Logbook.OPS[i],32,c,true)
		label(r.position.x+20,361,["常规防守","强化入侵","高压防守"][i],18,c)
		control(box(r.position.x+18,402,324,50),"已选择" if i==op else ("选择战区" if i<=book.data.open else "通关前一战区解锁"),"op%d"%i,i==op,i<=book.data.open)
	label(44,535,BRIEF[op],20,PAPER)
	label(44,575,"六波自动防守   /   每波起点自动保存   /   通关额外获得 %d 补给"%((op+1)*15),17,MINT)
	control(box(43,616,225,56),"调整编队","roster")
	control(box(918,616,239,56),"出击     ENTER","launch",true)

func growth_page():
	var lab=page=="lab"
	label(43,210,"局外永久升级，只对新行动生效。每项最高三级。" if lab else "委托进度随行动结算更新，每项奖励限领一次。",17,PAPER)
	for j in (3 if lab else 4):
		var y=240+j*103
		rect(42,y,1116,88,PLUM)
		label(61,y+36,("研发  " if lab else "委托  ")+"0%d"%(j+1),16,MINT)
		label(178,y+38,Logbook.LAB[j] if lab else Logbook.CONTRACTS[j],22,CREAM,true)
		label(178,y+68,Logbook.EFFECT[j] if lab else "奖励：%d 补给"%Logbook.BOUNTY[j],15,PAPER)
		if lab:
			var lv=book.data.lab[j]
			label(708,y+49,"等级   %d / 3"%lv,17,GOLD)
			control(box(897,y+19,235,50),"已满级" if lv>=3 else "升级  ·  %d 补给"%book.cost(j),"lab:%d"%j,true,lv<3 and book.data.credits>=book.cost(j))
		else:
			var done=book.data.claimed[j]
			var p=mini(book.progress(j),Logbook.TARGET[j])
			label(705,y+49,"%d / %d"%[p,Logbook.TARGET[j]],18,GOLD)
			control(box(897,y+19,235,50),"已领取" if done else ("领取补给" if p==Logbook.TARGET[j] else "进行中"),"claim:%d"%j,true,not done and p==Logbook.TARGET[j])

func archive_page():
	label(43,217,"总行动 %d     防守成功 %d     累计击杀 %d     /     最近八场"%[book.data.runs,book.data.wins,book.data.kills],18,MINT)
	if book.data.history.is_empty():label(43,322,"还没有战报。完成首次防守后，这里会记录结果。",22,PAPER)
	for i in book.data.history.size():
		var r=book.data.history[i]
		var y=249+i*52
		rect(42,y,1116,47,PLUM)
		label(60,y+30,r.date,16,PAPER)
		label(236,y+30,Logbook.OPS[r.op],18,CREAM,true)
		label(471,y+30,"胜利" if r.win else "失败",17,MINT if r.win else RED)
		label(602,y+30,"第 %d 波     击杀 %d     基地生命 %d"%[r.wave,r.kills,r.hp],16,PAPER)
		label(982,y+30,"+%d 补给"%r.reward,17,GOLD)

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
	label(43,241,"%s     /     %s"%[Logbook.OPS[report.op],"防守成功" if report.win else "防线失守"],30,CREAM,true)
	label(44,289,"第 %d 波    ·    击杀 %d    ·    基地生命 %d    ·    补给 +%d"%[report.wave,report.kills,report.hp,report.reward],20,GOLD)
	for i in 4:
		var y=333+55*i
		label(44,y+25,Kit.NAMES[i],18,PAPER)
		var max_d=maxi(1,report.dmg.max())
		rect(145,y+12,620*report.dmg[i]/float(max_d),12,UNIFORMS[i])
		label(797,y+26,"%d 伤害"%report.dmg[i],17,MINT)
	control(box(44,612,225,54),"查看委托","tasks",true)
	control(box(283,612,225,54),"基地研发","lab")
	control(box(924,612,232,54),"再次部署","ops")

func modal():
	rect(0,0,1200,760,Color(DARK,0.90))
	rect(354,260,492,237,PLUM)
	label(382,319,{"exit":"退出游戏？","replace":"替换已有行动？","suspend":"返回观测站？"}[confirm],29,CREAM,true)
	label(382,364,{"exit":"本机档案仍会保留。","replace":"旧检查点将被新行动覆盖。","suspend":"下次继续时会从当前波次起点重新开始。"}[confirm],16,PAPER)
	btn(box(399,406,183,50),"取消    ESC")
	btn(box(601,406,196,50),"确定    ENTER",true)
