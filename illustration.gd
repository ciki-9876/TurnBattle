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
const UNIFORMS=[Color("#e47c68"),Color("#65c9c6"),Color("#e5b568"),Color("#9d90cf"),Color("#c96272"),Color("#65c9c6"),Color("#78a9e8"),Color("#d28ad4")]
const ENEMY_TEX=[preload("res://assets/pixel/enemy_scout.png"),preload("res://assets/pixel/enemy_armored.png"),preload("res://assets/pixel/enemy_interceptor.png"),preload("res://assets/pixel/enemy_flagship.png")]
const Space=preload("res://space_layout.gd")
const Kit=preload("res://squad.gd")
var font:Font
var heavy:Font
var clock=0.0
var world_zoom=1.0

func reset_draw_transform():
	if is_equal_approx(world_zoom,1.0):draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	else:draw_set_transform(Space.CENTER*(1.0-world_zoom),0,Vector2.ONE*world_zoom)

func set_object_transform(position,rotation=0.0,scale=1.0):
	var screen_position=Space.CENTER+(position-Space.CENTER)*world_zoom
	draw_set_transform(screen_position,rotation,Vector2.ONE*scale*world_zoom)

func art_init():
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	var system_font=SystemFont.new()
	system_font.font_names=PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","微软雅黑"])
	system_font.antialiasing=TextServer.FONT_ANTIALIASING_GRAY
	system_font.subpixel_positioning=TextServer.SUBPIXEL_POSITIONING_AUTO
	font=system_font
	var bold_font=SystemFont.new()
	bold_font.font_names=system_font.font_names
	bold_font.font_weight=700
	bold_font.antialiasing=TextServer.FONT_ANTIALIASING_GRAY
	bold_font.subpixel_positioning=TextServer.SUBPIXEL_POSITIONING_AUTO
	heavy=bold_font

func label(x,y,s,size,col=CREAM,bold=false):
	var origin=Vector2(roundf(x),roundf(y))
	var readable_size=maxi(size,12)
	draw_string(heavy if bold and readable_size>=18 else font,origin,str(s),HORIZONTAL_ALIGNMENT_LEFT,-1,readable_size,col)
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
func module_screen_pos(i,active_ids=[]):
	var ids=active_ids if not active_ids.is_empty() else Array(range(Kit.COUNT))
	var sector=Kit.sector(i)
	var same=[]
	for ship_id in ids:
		if Kit.sector(int(ship_id))==sector:same.append(int(ship_id))
	var slot=same.find(i)
	var lateral=(float(slot)-float(maxi(0,same.size()-1))*0.5)*27.0
	var direction=Space.direction(sector)
	return Space.CENTER+direction*Space.SHIP_ORBIT_RADIUS+direction.orthogonal()*lateral

func stage():
	rect(18,82,1164,462,Color("#111927"))
	for i in 60:
		var sx=28+posmod(i*137+int(clock*6.0*(1+i%3)),1140)
		var sy=90+posmod(i*83,440)
		var star_color=Color("#74869a",0.32+float(i%4)*0.1)
		rect(sx,sy,2 if i%7 else 3,2 if i%7 else 3,star_color)

func orbit_guides():
	for sector in Space.SECTOR_COUNT:
		var direction=Space.direction(sector)
		var start=Space.spawn_position(direction.angle(),1.0)
		var finish=Space.CENTER+direction*(Space.CONTACT_RADIUS+10)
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
	set_object_transform(p+Vector2(0,roundf(sin(clock*2.4+i*0.8)*0.8-action)))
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
	reset_draw_transform()

func planet_x(p,hit=0.0,art_scale=1.0):
	var s=art_scale
	ring(p,92*s,92*s,Color(MINT,0.28),2)
	pixel_disc(p,82*s,Color("#28394d"))
	pixel_disc(p,74*s,Color("#627585"))
	poly([p+Vector2(-63,-13)*s,p+Vector2(-50,-34)*s,p+Vector2(-32,-38)*s,p+Vector2(-19,-29)*s,p+Vector2(-8,-34)*s,p+Vector2(8,-22)*s,p+Vector2(23,-20)*s,p+Vector2(37,-8)*s,p+Vector2(54,-5)*s,p+Vector2(47,8)*s,p+Vector2(30,13)*s,p+Vector2(17,29)*s,p+Vector2(-2,34)*s,p+Vector2(-13,24)*s,p+Vector2(-31,28)*s,p+Vector2(-46,14)*s],Color("#88918b"))
	poly([p+Vector2(-59,-7)*s,p+Vector2(-43,-22)*s,p+Vector2(-27,-25)*s,p+Vector2(-17,-18)*s,p+Vector2(-5,-25)*s,p+Vector2(6,-17)*s,p+Vector2(25,-14)*s,p+Vector2(35,-4)*s,p+Vector2(50,0)*s,p+Vector2(42,7)*s,p+Vector2(24,10)*s,p+Vector2(11,23)*s,p+Vector2(-2,27)*s,p+Vector2(-15,17)*s,p+Vector2(-29,21)*s,p+Vector2(-42,9)*s],Color("#a99a7a"))
	pixel_disc(p+Vector2(-39,17)*s,8*s,Color("#526477"))
	ring(p+Vector2(-39,17)*s,8*s,6*s,Color("#c7b38d",0.82),1.5)
	pixel_disc(p+Vector2(28,-28)*s,7*s,Color("#526477"))
	ring(p+Vector2(28,-28)*s,7*s,5*s,Color("#c7b38d",0.78),1.5)
	line(p+Vector2(-68,-5)*s,p+Vector2(-52,-3)*s,Color("#c7b38d",0.75),1.5)
	line(p+Vector2(40,32)*s,p+Vector2(57,27)*s,Color("#c7b38d",0.72),1.5)
	if hit>0.01:
		ring(p,86*s,86*s,Color(RED,clampf(hit*1.6,0.0,0.88)),2.5)
		pixel_disc(p,76*s,Color(RED,clampf(hit*0.28,0.0,0.18)))

func battleship(p,i,activity=0.0):
	var direction=Space.direction(Kit.sector(i))
	set_object_transform(p,direction.angle())
	poly([Vector2(-18,-5),Vector2(-8,-8),Vector2(-1,-13),Vector2(8,-10),Vector2(18,0),Vector2(8,10),Vector2(-1,13),Vector2(-8,8),Vector2(-18,5)],INK)
	poly([Vector2(-14,-4),Vector2(-5,-6),Vector2(3,-8),Vector2(14,0),Vector2(3,8),Vector2(-5,6),Vector2(-14,4)],UNIFORMS[i].darkened(0.15))
	poly([Vector2(-8,-3),Vector2(2,-5),Vector2(11,0),Vector2(2,5),Vector2(-8,3)],UNIFORMS[i])
	rect(-13,-2,7,4,Color("#dce3d3"))
	rect(4,-2,6,4,GOLD)
	if activity>0.35:
		rect(14,-3,10,6,Color(CREAM,clampf(activity,0.0,1.0)))
		ring(Vector2(0,0),22,16,Color(UNIFORMS[i],0.85),2)
	reset_draw_transform()

func fleet_around_planet(activity=[],hit=0.0,planet_scale=1.0):
	planet_x(Space.CENTER,hit,planet_scale)
	for i in Space.SECTOR_COUNT:
		var pulse=float(activity[i]) if activity.size()>i else 0.0
		battleship(module_screen_pos(i),i,pulse)

func fleet_with_modules(ship_ids,activity=[],hit=0.0,planet_scale=1.0):
	planet_x(Space.CENTER,hit,planet_scale)
	for ship_id in ship_ids:
		var id=int(ship_id)
		var pulse=float(activity[id]) if activity.size()>id else 0.0
		battleship(module_screen_pos(id,ship_ids),id,pulse)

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
	set_object_transform(p,facing+age*0.28+id*0.7)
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
	reset_draw_transform()

func thought(p,kind,age,hit,id):
	if kind>=4:
		asteroid_art(p,kind,age,hit,id)
		return
	var dimensions=[Vector2(72,58),Vector2(78,74),Vector2(72,58),Vector2(108,100)]
	var size=dimensions[clampi(kind,0,dimensions.size()-1)]
	var bob=roundf(sin(age*5+id)*1.5)
	var center=p+Vector2(0,-5+bob)
	rect(center.x-size.x*0.22,center.y+size.y*0.24,size.x*0.44,3,Color(INK,0.65))
	var tint=CREAM if hit>0 else Color.WHITE
	set_object_transform(center,(Space.CENTER-center).angle())
	draw_texture_rect(ENEMY_TEX[clampi(kind,0,ENEMY_TEX.size()-1)],Rect2(-size*0.5,size),false,tint)
	reset_draw_transform()
