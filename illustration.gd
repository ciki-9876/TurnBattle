extends Node2D

const INK=Color("#101a2a")
const DARK=Color("#111927")
const PLUM=Color("#26354a")
const FADE=Color("#54677d")
const CREAM=Color("#e3e7d2")
const PAPER=Color("#b8cbd0")
const GOLD=Color("#e5b568")
const MINT=Color("#65c9c6")
const RED=Color("#e47c68")
const BLUE=Color("#9d90cf")
const UNIFORMS=[Color("#e47c68"),Color("#65c9c6"),Color("#e5b568"),Color("#9d90cf"),Color("#c96272"),Color("#65c9c6")]
const ENEMY_TEX=[preload("res://assets/pixel/enemy_scout.png"),preload("res://assets/pixel/enemy_armored.png"),preload("res://assets/pixel/enemy_interceptor.png"),preload("res://assets/pixel/enemy_flagship.png")]
const Space=preload("res://space_layout.gd")
var font:Font
var heavy:Font
var clock=0.0

func art_init():
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	var pixel_font=load("res://assets/fonts/ZLabsRoundPix_16px_M_CN.ttf") as FontFile
	pixel_font.antialiasing=TextServer.FONT_ANTIALIASING_NONE
	pixel_font.subpixel_positioning=TextServer.SUBPIXEL_POSITIONING_DISABLED
	font=pixel_font
	heavy=pixel_font

func label(x,y,s,size,col=CREAM,bold=false):
	var origin=Vector2(roundf(x),roundf(y))
	var readable_size=maxi(size,16)
	draw_string(font,origin,str(s),HORIZONTAL_ALIGNMENT_LEFT,-1,readable_size,col)
	if bold and readable_size>=18:draw_string(heavy,origin+Vector2(1,0),str(s),HORIZONTAL_ALIGNMENT_LEFT,-1,readable_size,col)
func line(a,b,col,width=1.0):draw_line(Vector2(roundf(a.x),roundf(a.y)),Vector2(roundf(b.x),roundf(b.y)),col,maxf(1.0,roundf(width)),false)
func poly(pts,col):
	var snapped=PackedVector2Array()
	for p in pts:snapped.append(Vector2(roundf(p.x),roundf(p.y)))
	draw_colored_polygon(snapped,col)
func rect(x,y,w,h,col):draw_rect(Rect2(roundf(x),roundf(y),maxf(0.0,roundf(w)),maxf(0.0,roundf(h))),col)
func ellipse(p,rx,ry,col):
	var pts:=PackedVector2Array()
	for i in 16:pts.append(Vector2(roundf(p.x+cos(i*TAU/16)*rx),roundf(p.y+sin(i*TAU/16)*ry)))
	draw_colored_polygon(pts,col)
func ring(p,rx,ry,col,width=1.0):
	var pts:=PackedVector2Array()
	for i in 24:pts.append(Vector2(roundf(p.x+cos(i*TAU/24)*rx),roundf(p.y+sin(i*TAU/24)*ry)))
	draw_polyline(pts,col,maxf(1.0,roundf(width)),false)
func pixel_disc(p,radius,col):
	var pts=[]
	for i in 16:pts.append(Vector2(roundf(p.x+cos(i*TAU/16)*radius),roundf(p.y+sin(i*TAU/16)*radius)))
	poly(pts,col)
func pt(v):return v
func planet_screen_pos():return Space.CENTER
func fighter_screen_pos():return planet_screen_pos()
func module_screen_pos(i):return Space.CENTER+Space.direction(i)*Space.SHIP_ORBIT_RADIUS

func stage():
	rect(22,84,824,590,Color("#111927"))
	for i in 60:
		var sx=34+posmod(i*137+int(clock*6.0*(1+i%3)),806)
		var sy=94+posmod(i*83,566)
		var star_color=Color("#74869a",0.32+float(i%4)*0.1)
		rect(sx,sy,2 if i%7 else 3,2 if i%7 else 3,star_color)
	for sector in Space.SECTOR_COUNT:
		var direction=Space.direction(sector)
		var start=Space.spawn_position(direction.angle(),1.0)
		var finish=Space.CENTER+direction*(Space.PLANET_RADIUS+12)
		for dash in 13:
			var a=float(dash)/15.0
			var b=a+0.022
			line(start.lerp(finish,a),start.lerp(finish,b),Color(MINT,0.22),1)
		var ship=Space.CENTER+direction*Space.SHIP_ORBIT_RADIUS
		ring(ship,18,18,Color(FADE,0.34),1)
	ring(Space.CENTER,Space.SHIP_ORBIT_RADIUS,Space.SHIP_ORBIT_RADIUS,Color("#52657a",0.28),1)
	ring(Space.CENTER,Space.SPAWN_RADIUS_X,Space.SPAWN_RADIUS_Y,Color("#43546a",0.52),1)
	for j in 12:
		var dir=Vector2.from_angle(TAU*j/12.0)
		var edge=Space.spawn_position(dir.angle(),1.0)
		var marker=edge.lerp(Space.CENTER,0.045)
		rect(marker.x-2,marker.y-2,4,4,Color(GOLD,0.68))

func person(p,i,action):
	draw_set_transform(p+Vector2(0,roundf(sin(clock*2.4+i*0.8)*0.8-action)),0,Vector2.ONE)
	var coat=UNIFORMS[i]
	rect(-11,-8,4,16,INK)
	rect(-7,-11,15,22,INK)
	rect(8,-8,4,16,INK)
	rect(-9,-7,18,14,coat.darkened(0.24))
	rect(-6,-5,13,10,coat)
	rect(-3,-3,7,6,Color("#e3e7d2"))
	match i:
		0:
			rect(4,-7,4,3,GOLD);rect(7,-10,4,3,GOLD)
			rect(4,4,4,3,GOLD);rect(7,7,4,3,GOLD)
		1:
			rect(-2,-8,4,4,CREAM);rect(2,-4,4,4,CREAM);rect(-2,0,4,4,CREAM);rect(-6,4,4,4,CREAM)
		2:
			rect(-13,-2,26,4,CREAM);rect(9,-4,8,8,GOLD)
		3:
			rect(-13,-12,26,3,BLUE);rect(-13,9,26,3,BLUE);rect(-13,-9,3,18,BLUE);rect(10,-9,3,18,BLUE)
		4:
			rect(-2,-16,4,9,GOLD);rect(-2,7,4,9,GOLD)
		5:
			rect(-9,-5,18,3,MINT.lightened(0.25));rect(-6,1,15,3,MINT.lightened(0.25));rect(-2,7,11,3,MINT.lightened(0.25))
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)

func planet_x(p,hit=0.0):
	ring(p,92,92,Color(MINT,0.23),2)
	pixel_disc(p,82,Color("#28394d"))
	pixel_disc(p,74,Color("#627585"))
	poly([p+Vector2(-63,-13),p+Vector2(-50,-34),p+Vector2(-32,-38),p+Vector2(-19,-29),p+Vector2(-8,-34),p+Vector2(8,-22),p+Vector2(23,-20),p+Vector2(37,-8),p+Vector2(54,-5),p+Vector2(47,8),p+Vector2(30,13),p+Vector2(17,29),p+Vector2(-2,34),p+Vector2(-13,24),p+Vector2(-31,28),p+Vector2(-46,14)],Color("#88918b"))
	poly([p+Vector2(-59,-7),p+Vector2(-43,-22),p+Vector2(-27,-25),p+Vector2(-17,-18),p+Vector2(-5,-25),p+Vector2(6,-17),p+Vector2(25,-14),p+Vector2(35,-4),p+Vector2(50,0),p+Vector2(42,7),p+Vector2(24,10),p+Vector2(11,23),p+Vector2(-2,27),p+Vector2(-15,17),p+Vector2(-29,21),p+Vector2(-42,9)],Color("#a99a7a"))
	pixel_disc(p+Vector2(-39,17),8,Color("#526477"))
	ring(p+Vector2(-39,17),8,6,Color("#c7b38d",0.82),2)
	pixel_disc(p+Vector2(28,-28),7,Color("#526477"))
	ring(p+Vector2(28,-28),7,5,Color("#c7b38d",0.78),2)
	line(p+Vector2(-68,-5),p+Vector2(-52,-3),Color("#c7b38d",0.75),2)
	line(p+Vector2(40,32),p+Vector2(57,27),Color("#c7b38d",0.72),2)
	if hit>0.01:
		ring(p,86,86,Color(RED,clampf(hit*1.6,0.0,0.88)),4)
		pixel_disc(p,76,Color(RED,clampf(hit*0.28,0.0,0.18)))

func battleship(p,i,activity=0.0):
	var direction=Space.direction(i)
	draw_set_transform(p,direction.angle(),Vector2.ONE)
	poly([Vector2(-18,-5),Vector2(-8,-8),Vector2(-1,-13),Vector2(8,-10),Vector2(18,0),Vector2(8,10),Vector2(-1,13),Vector2(-8,8),Vector2(-18,5)],INK)
	poly([Vector2(-14,-4),Vector2(-5,-6),Vector2(3,-8),Vector2(14,0),Vector2(3,8),Vector2(-5,6),Vector2(-14,4)],UNIFORMS[i].darkened(0.15))
	poly([Vector2(-8,-3),Vector2(2,-5),Vector2(11,0),Vector2(2,5),Vector2(-8,3)],UNIFORMS[i])
	rect(-13,-2,7,4,Color("#dce3d3"))
	rect(4,-2,6,4,GOLD)
	if activity>0.35:
		rect(14,-3,10,6,Color(CREAM,clampf(activity,0.0,1.0)))
		ring(Vector2(0,0),22,16,Color(UNIFORMS[i],0.85),2)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)

func fleet_around_planet(activity=[],hit=0.0):
	planet_x(Space.CENTER,hit)
	for i in Space.SECTOR_COUNT:
		var pulse=float(activity[i]) if activity.size()>i else 0.0
		battleship(module_screen_pos(i),i,pulse)

func asteroid_art(p,kind,age,hit,id):
	var scale=1.0 if kind==4 else 0.72
	var radius=23.0*scale
	var facing=(Space.CENTER-p).angle()
	var flicker=0.35+0.18*sin(age*7.0+id)
	if kind==5:
		var trail=Vector2.from_angle(facing+PI)
		for streak in 3:
			var offset=(float(streak)-1.0)*5.0
			var start=p+trail*(radius+8)+trail.orthogonal()*offset
			var end=p+trail*(radius+24+streak*4)+trail.orthogonal()*offset*1.8
			line(start,end,Color(GOLD,flicker*(1.0-streak*0.2)),2.0)
	draw_set_transform(p,facing+age*0.28+id*0.7,Vector2.ONE)
	var rock=Color("#7c766b") if kind==4 else Color("#a76552")
	var outline=Color("#252c39")
	var points=[Vector2(-18,-8)*scale,Vector2(-13,-19)*scale,Vector2(-3,-17)*scale,Vector2(5,-22)*scale,Vector2(16,-15)*scale,Vector2(20,-5)*scale,Vector2(17,8)*scale,Vector2(8,17)*scale,Vector2(-6,19)*scale,Vector2(-16,12)*scale,Vector2(-22,2)*scale]
	var dark_points=PackedVector2Array()
	for point in points:dark_points.append(point*1.18)
	poly(dark_points,outline)
	poly(points,Color(RED,0.88) if hit>0 else rock)
	poly([Vector2(-13,-8)*scale,Vector2(-8,-16)*scale,Vector2(-1,-13)*scale,Vector2(2,-7)*scale,Vector2(-3,-2)*scale,Vector2(-10,-3)*scale],Color("#aaa18b") if kind==4 else Color("#f0bb7a"))
	rect(-2*scale,-1*scale,6*scale,4*scale,outline)
	rect(8*scale,7*scale,4*scale,3*scale,Color("#c4a07a") if kind==4 else GOLD)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)

func thought(p,kind,age,hit,id):
	if kind>=4:
		asteroid_art(p,kind,age,hit,id)
		return
	var dimensions=[Vector2(60,48),Vector2(64,62),Vector2(60,48),Vector2(92,86)]
	var size=dimensions[clampi(kind,0,dimensions.size()-1)]
	var bob=roundf(sin(age*5+id)*1.5)
	var center=p+Vector2(0,-5+bob)
	rect(center.x-size.x*0.22,center.y+size.y*0.24,size.x*0.44,3,Color(INK,0.65))
	var tint=CREAM if hit>0 else Color.WHITE
	draw_set_transform(center,(Space.CENTER-center).angle(),Vector2.ONE)
	draw_texture_rect(ENEMY_TEX[clampi(kind,0,ENEMY_TEX.size()-1)],Rect2(-size*0.5,size),false,tint)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
