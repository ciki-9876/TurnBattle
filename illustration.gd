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
const HOSTILES=preload("res://assets/voyage/hostiles.png")
const Space=preload("res://space_layout.gd")
const Kit=preload("res://squad.gd")
const HAVEN=preload("res://assets/voyage/haven.png")
const RIFT=preload("res://assets/voyage/rift.jpg")
const FLEET=preload("res://assets/voyage/fleet.png")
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
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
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
	return Space.berth(sector,slot,same.size())

func stage():
	var r=Rect2(18,82,1164,462)
	draw_texture_rect(RIFT,r,false,Color(0.78,0.87,0.93))
	draw_rect(r,Color("#41616c"),false,1)
	for j in 27:
		var x=40+j*43
		rect(x,534,1,7 if j%5==0 else 3,FADE)
	label(35,521,"ORBITAL TELEMETRY   /   LIVE",12,MINT)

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
	draw_texture_rect(HAVEN,Rect2(p-Vector2.ONE*104*s,Vector2.ONE*208*s),false)
	if hit>0.01:
		ring(p,86*s,86*s,Color(RED,clampf(hit*1.6,0.0,0.88)),2.5)
		pixel_disc(p,76*s,Color(RED,clampf(hit*0.28,0.0,0.18)))

func battleship(p,i,activity=0.0,portrait_scale=1.0,heading=null):
	set_object_transform(p,Space.direction(Kit.sector(i)).angle() if heading==null else heading,portrait_scale)
	var thrust=5+sin(clock*13+i)*1.4+activity*5
	for y in [-6,6]:
		poly([Vector2(-18,y-2),Vector2(-18-thrust,y),Vector2(-18,y+2)],Color("#7cdeeb",0.85))
	draw_texture_rect_region(FLEET,Rect2(-30,-22.5,60,45),Rect2((i%4)*256,int(i/4)*192,256,192))
	if activity>0.35:
		draw_circle(Vector2(23,0),3,Color(CREAM,clampf(activity,0.0,1.0)),true,-1,true)
	reset_draw_transform()

func fleet_around_planet(activity=[],hit=0.0,planet_scale=1.0):
	planet_x(Space.CENTER,hit,planet_scale)
	for i in Space.SECTOR_COUNT:
		var pulse=float(activity[i]) if activity.size()>i else 0.0
		battleship(module_screen_pos(i),i,pulse)

func fleet_with_modules(ship_ids,activity=[],hit=0.0,planet_scale=1.0,actors=[]):
	planet_x(Space.CENTER,hit,planet_scale)
	for ship_id in ship_ids:
		var id=int(ship_id)
		var pulse=float(activity[id]) if activity.size()>id else 0.0
		battleship(module_screen_pos(id,ship_ids),id,pulse,1.0,actors[id].heading if actors.size()>id else null)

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
	var size=Vector2(1,.875)*[56,70,58,112,62,43][kind]
	var facing=(Space.CENTER-p).angle()
	set_object_transform(p,facing)
	if kind!=4:
		var half=size.x*.22
		var reach=half*(1.3+.25*sin(age*19+id))*(1.8 if kind in [2,5] else 1.0)
		var plume=Color("#ed456c") if kind!=2 else Color("#ba58ed")
		for offset in [-.13,.13]:
			var base=Vector2(-half,size.y*offset)
			draw_colored_polygon(PackedVector2Array([base+Vector2(0,-3),base+Vector2(-reach,0),base+Vector2(0,3)]),Color(plume,.72))
	if kind>=4:set_object_transform(p,facing+age*.45+id)
	var tex_region=Rect2(kind%3*256,int(kind/3)*224,256,224)
	draw_texture_rect_region(HOSTILES,Rect2(-size*.5,size),tex_region,Color(1.65,1.3,1.3) if hit>0 else Color.WHITE)
	reset_draw_transform()
