extends RefCounted

const ALIASES={
	"atk":"attack","atk_pct":"attack","hp_pct":"hp","defense_pct":"defense","spd":"speed","regen":"energy","element_fire":"fire","element_lightning":"lightning","element_light":"light","element_wind":"wind","break":"break_efficiency"
}

static func snap(p):return Vector2(roundf(p.x),roundf(p.y))

static func line(canvas,a,b,color,width=2.0):
	canvas.draw_line(snap(a),snap(b),color,maxf(1.0,roundf(width)),false)

static func block(canvas,x,y,w,h,color):
	canvas.draw_rect(Rect2(roundf(x),roundf(y),maxf(1.0,roundf(w)),maxf(1.0,roundf(h))),color)

static func path(canvas,points,color,width=2.0):
	var snapped=PackedVector2Array()
	for point in points:snapped.append(snap(point))
	canvas.draw_polyline(snapped,color,maxf(1.0,roundf(width)),false)

static func ring(canvas,center,rx,ry,color,width=1.0):
	var points=[]
	for i in 16:points.append(center+Vector2(cos(TAU*i/16.0)*rx,sin(TAU*i/16.0)*ry))
	path(canvas,points,color,width)

static func icon(canvas,key,center,size,color):
	var name=str(ALIASES.get(key,key))
	var s=float(size)
	var c=center
	if name.begins_with("resist_"):
		var element=name.trim_prefix("resist_")
		path(canvas,[c+Vector2(0,-s),c+Vector2(s*0.78,-s*0.62),c+Vector2(s*0.68,s*0.25),c+Vector2(0,s),c+Vector2(-s*0.68,s*0.25),c+Vector2(-s*0.78,-s*0.62),c+Vector2(0,-s)],color,maxf(1.0,s*0.16))
		icon(canvas,element,c,s*0.38,color)
		return
	match name:
		"hp":
			block(canvas,c.x-s*0.28,c.y-s*0.92,s*0.56,s*1.84,color)
			block(canvas,c.x-s*0.92,c.y-s*0.28,s*1.84,s*0.56,color)
		"attack":
			path(canvas,[c+Vector2(-s*0.65,s*0.8),c+Vector2(-s*0.48,s*0.34),c+Vector2(s*0.55,-s*0.7),c+Vector2(s*0.78,-s*0.82),c+Vector2(s*0.66,-s*0.46),c+Vector2(-s*0.37,s*0.57),c+Vector2(-s*0.65,s*0.8)],color,maxf(1.0,s*0.18))
			path(canvas,[c+Vector2(-s*0.5,s*0.05),c+Vector2(s*0.05,s*0.58)],color,maxf(1.0,s*0.2))
		"defense":
			path(canvas,[c+Vector2(0,-s),c+Vector2(s*0.78,-s*0.58),c+Vector2(s*0.68,s*0.25),c+Vector2(0,s),c+Vector2(-s*0.68,s*0.25),c+Vector2(-s*0.78,-s*0.58),c+Vector2(0,-s)],color,maxf(1.0,s*0.16))
		"speed":
			for j in 3:
				var y=(float(j)-1.0)*s*0.52
				path(canvas,[c+Vector2(-s*0.8,y),c+Vector2(-s*0.18,y),c+Vector2(s*0.26,y-s*0.24)],color,maxf(1.0,s*0.16))
		"crit","ultimate":
			for j in 8:
				var v=Vector2.from_angle(TAU*j/8.0-PI/2)
				line(canvas,c+v*s*0.25,c+v*s*(0.72 if j%2==0 else 0.52),color,maxf(1.0,s*0.13))
			block(canvas,c.x-s*0.16,c.y-s*0.16,s*0.32,s*0.32,color)
		"cdmg":
			path(canvas,[c+Vector2(0,-s),c+Vector2(s*0.7,0),c+Vector2(0,s),c+Vector2(-s*0.7,0),c+Vector2(0,-s)],color,maxf(1.0,s*0.14))
			path(canvas,[c+Vector2(0,-s*0.38),c+Vector2(s*0.28,0),c+Vector2(0,s*0.38),c+Vector2(-s*0.28,0),c+Vector2(0,-s*0.38)],color,maxf(1.0,s*0.12))
		"break_efficiency":
			ring(canvas,c,s*0.82,s*0.82,color,maxf(1.0,s*0.14))
			path(canvas,[c+Vector2(s*0.1,-s*0.67),c+Vector2(-s*0.15,-s*0.12),c+Vector2(s*0.15,s*0.03),c+Vector2(-s*0.08,s*0.62)],color,maxf(1.0,s*0.18))
		"energy","lightning":
			path(canvas,[c+Vector2(s*0.12,-s),c+Vector2(-s*0.42,s*0.02),c+Vector2(-s*0.06,s*0.02),c+Vector2(-s*0.22,s),c+Vector2(s*0.48,-s*0.2),c+Vector2(s*0.08,-s*0.2),c+Vector2(s*0.12,-s)],color,maxf(1.0,s*0.17))
		"fire":
			path(canvas,[c,c+Vector2(-s*0.58,-s*0.15),c+Vector2(-s*0.45,-s*0.68),c+Vector2(-s*0.08,-s*0.36),c+Vector2(s*0.06,-s),c+Vector2(s*0.53,-s*0.39),c+Vector2(s*0.58,s*0.12),c+Vector2(s*0.28,s*0.75),c+Vector2(-s*0.35,s*0.7),c,c],color,maxf(1.0,s*0.16))
		"light":
			block(canvas,c.x-s*0.24,c.y-s*0.24,s*0.48,s*0.48,color)
			for j in 8:
				var v=Vector2.from_angle(TAU*j/8.0)
				line(canvas,c+v*s*0.56,c+v*s*0.92,color,maxf(1.0,s*0.14))
		"wind":
			for j in 3:
				var y=(float(j)-1.0)*s*0.44
				var start=c+Vector2(-s*0.8,y)
				var middle=c+Vector2(-s*0.08,y+(s*0.2 if j%2==0 else -s*0.2))
				var finish=c+Vector2(s*0.8,y)
				path(canvas,[start,middle,finish],color,maxf(1.0,s*0.12))
		"physical","basic":
			path(canvas,[c+Vector2(-s*0.65,s*0.7),c+Vector2(s*0.6,-s*0.65)],color,maxf(1.0,s*0.2))
			line(canvas,c+Vector2(-s*0.22,s*0.15),c+Vector2(s*0.22,s*0.58),color,maxf(1.0,s*0.17))
		"enhanced":
			for j in 3:
				var off=(float(j)-1.0)*s*0.43
				line(canvas,c+Vector2(-s*0.63,off+s*0.4),c+Vector2(s*0.63,off-s*0.4),color,maxf(1.0,s*0.15))
		"passive","root":
			block(canvas,c.x-s*0.17,c.y-s*0.17,s*0.34,s*0.34,color)
			for j in 4:
				var v=Vector2.from_angle(TAU*j/4.0)
				line(canvas,c+v*s*0.35,c+v*s*0.78,color,maxf(1.0,s*0.14))
				block(canvas,c.x+v.x*s*0.8-s*0.1,c.y+v.y*s*0.8-s*0.1,s*0.2,s*0.2,color)
