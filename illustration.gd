extends Node2D

const INK=Color("#24202e")
const DARK=Color("#1c1c2a")
const PLUM=Color("#383044")
const FADE=Color("#756779")
const CREAM=Color("#fff0c9")
const PAPER=Color("#e8dabd")
const GOLD=Color("#ffc56f")
const MINT=Color("#a8d7be")
const RED=Color("#fb9381")
const BLUE=Color("#b9ade7")
const C=Vector2(432,378)
const UNIFORMS=[Color("#e79c67"),Color("#74b9ac"),Color("#c9829d"),Color("#9e91c5")]
const STATIONS=[Vector2(-67,-29),Vector2(59,-38),Vector2(-61,45),Vector2(72,38)]
var font:=SystemFont.new()
var heavy:=SystemFont.new()
var papergrain:ImageTexture
var clock=0.0

func art_init():
	font.font_names=PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","sans-serif"])
	heavy.font_names=font.font_names
	heavy.font_weight=750
	var img=Image.create_empty(180,114,false,Image.FORMAT_RGBA8)
	var r=RandomNumberGenerator.new()
	r.seed=191
	for y in 114:
		for x in 180:
			img.set_pixel(x,y,Color(1,0.95,0.85,r.randf_range(0,0.043)) if r.randf()>0.48 else Color(0.08,0.05,0.1,r.randf_range(0,0.065)))
	papergrain=ImageTexture.create_from_image(img)

func label(x,y,s,size,col=CREAM,bold=false):
	draw_string(heavy if bold else font,Vector2(x,y),str(s),HORIZONTAL_ALIGNMENT_LEFT,-1,size,col)
func line(a,b,col,width=1.0): draw_line(a,b,col,width,true)
func poly(pts,col): draw_colored_polygon(PackedVector2Array(pts),col)
func rect(x,y,w,h,col): draw_rect(Rect2(x,y,w,h),col)
func ellipse(p,rx,ry,col):
	var pts:=PackedVector2Array()
	for i in 48: pts.append(p+Vector2(cos(i*TAU/48)*rx,sin(i*TAU/48)*ry))
	draw_colored_polygon(pts,col)
func ring(p,rx,ry,col,width=1.0):
	var pts:=PackedVector2Array()
	for i in 81: pts.append(p+Vector2(cos(i*TAU/80)*rx,sin(i*TAU/80)*ry))
	draw_polyline(pts,col,width,true)
func pt(v):return C+Vector2(v.x,v.y*0.68)

func stage():
	rect(22,84,824,590,Color("#2c293b"))
	for i in 11:
		ellipse(C,394-i*23,248-i*14,Color("#2c293b").lerp(Color("#685048"),float(i)/10))
	for i in 3: ring(C,156+i*88,106+i*60,Color(CREAM,0.065))
	for i in 32:
		var a=TAU*i/32
		line(C+Vector2(cos(a)*328,sin(a)*223),C+Vector2(cos(a)*333,sin(a)*227),Color(CREAM,0.18))
	for i in 120:
		var p=Vector2(36+fmod(i*231.53,796),101+fmod(i*73.81,554))
		line(p,p+Vector2(2+i%5,-1),Color(PAPER,0.10))
	for dir in 4:
		var a=dir*PI/2+PI/4
		var p=C+Vector2(cos(a)*360,sin(a)*252)
		line(p-Vector2(8,0),p+Vector2(8,0),FADE)
		line(p-Vector2(0,5),p+Vector2(0,5),FADE)
	# A low desk drawn in three planes, with cast shadow and paper clutter.
	ellipse(C+Vector2(3,26),115,35,Color(INK,0.45))
	for xx in [-75,69]: rect(C.x+xx,C.y+8,8,26,Color("#4f353c"))
	poly([C+Vector2(-91,-9),C+Vector2(0,-46),C+Vector2(88,-13),C+Vector2(0,25)],Color("#c4976e"))
	poly([C+Vector2(-91,-9),C+Vector2(0,25),C+Vector2(0,35),C+Vector2(-91,0)],Color("#977455"))
	poly([C+Vector2(0,25),C+Vector2(88,-13),C+Vector2(88,-3),C+Vector2(0,35)],Color("#77574d"))
	poly([C+Vector2(-61,-4),C+Vector2(-39,-12),C+Vector2(-15,-4),C+Vector2(-38,5)],PAPER)
	for i in 3: line(C+Vector2(-49+i*4,-4+i),C+Vector2(-39+i*4,-7+i),FADE)
	ellipse(C+Vector2(47,-6),6,3,INK)
	rect(C.x+41,C.y-15,12,9,MINT)
	ellipse(C+Vector2(47,-15),6,2.5,INK)

func lamp():
	ellipse(C+Vector2(0,-1),18,6,Color("#6d5048"))
	ellipse(C+Vector2(-1,-4),16,5,GOLD)
	line(C+Vector2(-1,-5),C+Vector2(-12,-35),INK,5)
	line(C+Vector2(-12,-35),C+Vector2(5,-50),GOLD,4)
	poly([C+Vector2(0,-52),C+Vector2(12,-55),C+Vector2(24,-37),C+Vector2(-5,-33)],Color("#efae69"))
	ellipse(C+Vector2(9,-35),15,3,CREAM)
	draw_circle(C+Vector2(9,-33),3,Color.WHITE)

func person(p,i,action):
	draw_set_transform(p,0,Vector2.ONE)
	ellipse(Vector2(0,2),16,5,Color(INK,0.5))
	var bob=-abs(sin(clock*2+i))*1.4-action*3
	draw_set_transform(p+Vector2(0,bob),0,Vector2.ONE)
	var coat=UNIFORMS[i]
	var face=[Color("#deb190"),Color("#d49a80"),Color("#f1c3a1"),Color("#ce997c")][i]
	rect(-9,-10,6,11,INK)
	rect(3,-10,6,11,INK)
	poly([Vector2(-9,-25),Vector2(8,-25),Vector2(13,-7),Vector2(-13,-7)],coat)
	line(Vector2(-2,-23),Vector2(-1,-9),Color(INK,0.48),2)
	ellipse(Vector2(0,-31),10,11,face)
	ellipse(Vector2(-1,-36),10,6,INK)
	rect(-8,-34,4,7,INK)
	draw_circle(Vector2(4,-30),1.4,INK)
	match i:
		0:
			poly([Vector2(-12,-35),Vector2(-8,-44),Vector2(7,-44),Vector2(11,-36)],coat)
			line(Vector2(-11,-36),Vector2(14,-36),INK,3)
			rect(4,-19,19,6,INK)
			rect(15,-19,10,2,GOLD)
			rect(9,-14,4,4,INK)
		1:
			draw_arc(Vector2(0,-32),11,PI,TAU,18,MINT,3,true)
			rect(-12,-34,5,9,MINT)
			line(Vector2(-10,-27),Vector2(1,-24),INK,2)
			rect(5,-18,14,6,INK)
			line(Vector2(16,-18),Vector2(23,-22),MINT,2)
			line(Vector2(16,-15),Vector2(24,-17),MINT,2)
		2:
			draw_circle(Vector2(-8,-41),6,INK)
			ring(Vector2(4,-31),4,3,PLUM,1.5)
			rect(0,-23,27,8,INK)
			rect(9,-22,15,3,RED)
			rect(25,-25,4,11,CREAM)
		3:
			ellipse(Vector2(0,-38),11,5,coat)
			rect(-6,-39,11,4,GOLD)
			rect(7,-24,11,13,INK)
			ring(Vector2(13,-18),4,4,BLUE,2)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)

func thought(p,kind,age,hit,id):
	var k=[1.0,1.16,1.31,2.0][kind]
	draw_set_transform(p,0,Vector2(k,k))
	ellipse(Vector2.ZERO,13,4,Color(INK,0.48))
	var tilt=sin(age*3+id)*0.10
	draw_set_transform(p+Vector2(0,-10*k+sin(age*4+id)*2),tilt,Vector2(k,k))
	var tint=[BLUE,MINT,RED,GOLD][kind] if hit<=0 else CREAM
	match kind:
		0:
			poly([Vector2(-12,-8),Vector2(7,-11),Vector2(12,6),Vector2(5,5),Vector2(0,12),Vector2(-1,6),Vector2(-10,8)],tint)
			label(-4,4,"?",13,INK,true)
		1:
			for j in 3:
				rect(-12+j*2,-10-j*2,18,20,INK)
				rect(-11+j*2,-9-j*2,16,18,tint)
			line(Vector2(-4,-5),Vector2(7,-6),INK,2)
			line(Vector2(-3,-1),Vector2(4,-2),INK)
		2:
			draw_circle(Vector2.ZERO,11,tint)
			ring(Vector2.ZERO,8,8,INK,1.5)
			line(Vector2(0,-5),Vector2(0,0),INK,2)
			line(Vector2.ZERO,Vector2(5,2),INK,2)
			ellipse(Vector2(-8,-10),5,3,tint)
			ellipse(Vector2(8,-10),5,3,tint)
		3:
			for j in 4: draw_arc(Vector2(sin(j)*2,cos(j)*2),13+j*1.2,age+j*1.7,age+j*1.7+5.1,32,tint,1.6,true)
			ellipse(Vector2.ZERO,9,5,CREAM)
			ellipse(Vector2.ZERO,2,4,INK)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
