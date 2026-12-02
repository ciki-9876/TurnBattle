extends SceneTree

const Core=preload("res://battle.gd")
const Kit=preload("res://squad.gd")
const Space=preload("res://space_layout.gd")
var failures=0

func check(ok,desc):
	if not ok:
		failures+=1
		printerr(desc)

func _initialize():
	var b=Core.new()
	for ship in Kit.COUNT:
		b.setup(Kit.defaults(),23,0,[ship])
		var a=b.members[ship]
		for lane in 6:
			b.enemies.clear()
			b.spawn(1,lane,Space.CENTER+Space.direction(lane)*62)
			var e=b.enemies[0]
			var hp=e.hp
			check(b.act(ship,b.enemies) and e.hp<hp,"近轨索敌失败 %d/%d"%[ship,lane])
			check(a.lock_id==e.id and Vector2.from_angle(a.heading).dot(a.origin.direction_to(Space.CENTER+Space.direction(lane)*62))>.999,"朝向错误")
		b.enemies[0].p=a.origin+Vector2.RIGHT*(Core.ATTACK_RANGE[ship]+1)
		check(not b.act(ship,b.enemies),"射程外仍开火")
	b.setup(Kit.defaults(),31,0,[0,6])
	b.spawn_cd=20
	var actor=b.members[0]
	actor.energy=100
	actor.cd=8
	check(b.request_ultimate(0) and not b.request_ultimate(0),"指令去重")
	b.step(.01)
	check(actor.energy==100 and actor.ult_requested,"无目标时消耗了能量")
	b.spawn(1,3,Space.CENTER+Vector2.LEFT*65)
	b.step(.01)
	check(actor.ults==1 and actor.energy==0 and not actor.ult_requested and actor.cd>7,"终结技未立刻出手或重置了普攻冷却")
	check(actor.origin!=b.members[6].origin,"同防区舰位重合")
	print("全向索敌与终结技验证：",failures," 项失败")
	quit(int(failures>0))
