extends RefCounted

const TINT=[Color("#ffc076"),Color("#96daff"),Color("#ffe98a"),Color("#91e9d2"),Color("#ffac59"),Color("#6af4c5"),Color("#b4dbff"),Color("#a9b8ff")]
const WHITE=Color("#fff7df")
const RUBY=Color("#ff4064")
const VENOM=Color("#ca54ee")

static func ray(c,a,b,col,width,alpha):
	c.draw_line(a,b,Color(col,.16*alpha),width*3,true)
	c.draw_line(a,b,Color(col,alpha),width,true)

static func shape(c,center,axis,points,col,scale):
	var out=PackedVector2Array()
	for v in points:out.append(center+(axis*v.x+axis.orthogonal()*v.y)*scale)
	c.draw_colored_polygon(out,col)

static func sparks(c,p,col,t,count,angle=0.0):
	for j in count:
		var d=Vector2.from_angle(angle+j*TAU/count+.15*sin(j*31))
		var dist=(10+posmod(j*17,24))*t
		c.draw_line(p+d*dist,p+d*(dist+7*(1-t)),Color(col,1-t),2,true)

static func attack(c,f,a,p):
	var t=clampf(1-f.life/f.max,0,1)
	var tier=2 if f.k.ends_with("_ult") else (1 if f.k.ends_with("_enhanced") else 0)
	var dir=a.direction_to(p)
	if dir==Vector2.ZERO:dir=Vector2.RIGHT
	var n=dir.orthogonal()
	var col=TINT[f.i]
	var u=minf(1,t/.74)
	var pos=a.lerp(p,u)
	var opacity=clampf((1-t)*5,0,1)
	var color=Color(col,opacity)
	if f.k in ["chain","prism_chain"]:
		var mid=a.lerp(p,.52)+n*12
		ray(c,a,mid,col,2,1-t);ray(c,mid,p,col,2,1-t)
		c.draw_arc(mid,7,0,TAU,4,color,2,true)
		return
	match f.i:
		0:
			if tier==2:
				var wing=[Vector2(18,0),Vector2(5,-4),Vector2(-7,-23),Vector2(-4,-10),Vector2(-14,-16),Vector2(-9,-5),Vector2(-17,0),Vector2(-9,5),Vector2(-14,16),Vector2(-4,10),Vector2(-7,23),Vector2(5,4)]
				shape(c,pos,dir,wing,color,1.1)
				ray(c,pos-dir*7,pos+dir*12,WHITE,2,opacity)
			else:
				for j in (3 if tier==0 else 2):
					var off=n*(j-(1.0 if tier==0 else .5))*(9 if tier==0 else 22)*sin(PI*u)
					var h=pos+off
					ray(c,h-dir*(11+10*tier),h,col,2+tier,opacity)
					shape(c,h,dir,[Vector2(7,0),Vector2(-6,-3),Vector2(-3,0),Vector2(-6,3)],Color(WHITE,opacity),1)
		1:
			var prev=a
			for j in range(1,10):
				var q=j/9.0
				var pt=a.lerp(p,q)+n*sin(q*PI)*sin(j*8.7+floor(t*9))*14
				ray(c,prev,pt,col,2,1-t)
				if tier==1:ray(c,a.lerp(p,(j-1)/9.0)*2-prev,a.lerp(p,q)*2-pt,col,1.6,1-t)
				prev=pt
			if tier==2:
				for j in 2:c.draw_arc(p,10+fmod(t+j*.5,1)*41,0,TAU,32,Color(col,1-t),2,true)
		2:
			ray(c,a,p,col,2+tier*2,1-t)
			c.draw_line(a,p,Color(WHITE,1-t),1.6,true)
			if tier==1:
				for side in [-1,1]:
					var bend=a.lerp(p,.45)+n*14*side
					ray(c,a,bend,col,1,1-t);ray(c,bend,p,col,1,1-t)
			if tier==2:
				for j in 3:
					var aperture=a.lerp(p,.13+j*.10)
					c.draw_arc(aperture,11+j*2,t*4+j,t*4+j+PI*1.7,24,color,2,true)
		3:
			if tier==2:
				for j in 3:
					var phase=TAU*(u+j/3.0)
					var node=pos+Vector2.from_angle(phase)*(9+9*sin(PI*u))
					var next=pos+Vector2.from_angle(phase+TAU/3)*(9+9*sin(PI*u))
					ray(c,node,next,col,1.5,opacity)
					c.draw_circle(node,3,Color(WHITE,opacity),true,-1,true)
			for j in tier+1:
				var off=n*sin(u*PI)*(12+j*9)*(-1 if j%2 else 1)
				var h=pos+off
				c.draw_arc(h,6+tier,PI*u,PI*u+TAU,6,color,2,true)
				ray(c,h-dir*10,h,col,2,opacity)
			if tier==2:c.draw_arc(a,12+25*t,0,TAU,6,Color(col,1-t),3,true)
		4:
			var h=a.lerp(p,u*u)-n*sin(PI*u)*(32 if tier==2 else 8)
			for j in 6:
				var v=maxf(0,u-.024*j)
				var tail=a.lerp(p,v*v)-n*sin(PI*v)*(32 if tier==2 else 8)
				c.draw_circle(tail,(6+tier*2)*(1-j*.13),Color(col,opacity*(1-j*.15)),true,-1,true)
			c.draw_circle(h,3+tier,Color(WHITE,opacity),true,-1,true)
			if tier==1:
				for side in [-1,1]:ray(c,h-dir*17+n*side*9,h+n*side*6,col,3,opacity)
			if tier==2 and u>=1:c.draw_arc(p,12+(t-.74)*150,0,TAU,32,color,3,true)
			if tier==2 and u<1:
				for j in 9:
					var lag=(j+1)*.014
					var v=maxf(0,u-lag)
					var dust=a.lerp(p,v*v)-n*sin(PI*v)*32+n*sin(j*12.9+u*7)*(2+j*.95)
					c.draw_circle(dust,2.3-j*.15,Color(col,.78-j*.06),true,-1,true)
		5:
			for j in tier+1:
				var amplitude=22*(-1 if j%2 else 1)*(1+j*.2)
				var h=pos+n*sin(TAU*u)*amplitude
				var tangent=(p-a+n*TAU*cos(TAU*u)*amplitude).normalized()
				shape(c,h,tangent,[Vector2(-10,-13),Vector2(6,-6),Vector2(10,0),Vector2(5,8),Vector2(-11,15),Vector2(1,0)],color,1+j*.15)
				var v=maxf(0,u-.09)
				ray(c,a.lerp(p,v)+n*sin(TAU*v)*amplitude,h,col,2,opacity*.6)
			if tier==2:
				for j in 3:
					var angle=t*10+j*TAU/3
					c.draw_arc(pos,17+4*u,angle,angle+1.35,10,color,2,true)
		6:
			for j in tier+1:
				var h=pos+n*(j-tier*.5)*15*sin(PI*u)
				shape(c,h,dir,[Vector2(10,0),Vector2(-2,-7),Vector2(-9,0),Vector2(-2,7)],color,1)
				shape(c,h,dir,[Vector2(8,0),Vector2(-2,-5),Vector2(-5,0)],Color(WHITE,opacity),1)
			if tier>0:ray(c,pos-n*(9+8*tier),pos+n*(9+8*tier),col,3,opacity)
			if tier==2:
				for j in 6:
					var axis=Vector2.from_angle(j*TAU/6+u)
					var facet=pos+axis*(14+4*u)
					shape(c,facet,axis,[Vector2(5,0),Vector2(-4,-6),Vector2(-2,5)],Color(col,.65*opacity),1)
		7:
			var bend=a.lerp(p,.55)+n*(24 if tier else 0)
			var h=a.lerp(bend,u*2) if u<.5 else bend.lerp(p,(u-.5)*2)
			var axis=a.direction_to(bend) if u<.5 else bend.direction_to(p)
			for j in tier+1:
				var strike=h-axis*j*12+n*j*3
				ray(c,strike-axis*19-n*6,strike+axis*7+n*2,col,3-j*.6,opacity)
			if tier==2:
				c.draw_arc(bend,8+9*t,PI*.25,PI*2.25,4,Color(col,1-t),2,true)
				var phase=PI*.25+u*PI
				for j in 4:
					var spike=Vector2.from_angle(phase+j*PI*.5)
					shape(c,h,spike,[Vector2(17,0),Vector2(0,-2.5),Vector2(0,2.5)],Color(WHITE,opacity),1)
	if t>=.74:sparks(c,p,col,(t-.74)/.26,4+2*tier,f.i)

static func hostile(c,f,a,p):
	var t=clampf(1-f.life/f.max,0,1)
	var dir=a.direction_to(p)
	var n=dir.orthogonal()
	var h=a.lerp(p,t)
	match str(f.text):
		"call_riftlings":
			for j in 2:c.draw_arc(a,9+22*t,t*5+j*PI,t*5+j*PI+2.2,16,Color(VENOM,1-t),3,true)
		"wind_lash":
			var bend=a.lerp(p,.5)+n*19
			ray(c,a,bend,VENOM,2,1-t);ray(c,bend,p,VENOM,3,1-t)
		"seismic_cleave":
			h=a.lerp(p,t*t)
			shape(c,h,dir,[Vector2(10,0),Vector2(-7,-5),Vector2(-3,0),Vector2(-7,5)],RUBY,1)
			ray(c,h-dir*18,h,VENOM,3,1-t)
		"consuming_tide":
			for j in 3:
				var q=a.lerp(p,clampf(t*1.3-j*.12,0,1))
				c.draw_line(q-n*7-dir*5,q,Color(RUBY,1-t),2,true)
				c.draw_line(q,q+n*7-dir*5,Color(RUBY,1-t),2,true)
		_:
			for j in [-1,1]:
				var q=h+n*j*8*sin(t*PI)
				ray(c,q-dir*9,q,RUBY,3,1-t)
