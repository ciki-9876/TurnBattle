extends RefCounted

const SECTOR_COUNT=6
const CENTER=Vector2(600,315)
const PLANET_RADIUS=74.0
const CONTACT_RADIUS=46.0
const SHIP_ORBIT_RADIUS=139.0
const SPAWN_RADIUS_X=520.0
const SPAWN_RADIUS_Y=290.0

static func direction(sector):
	return Vector2.RIGHT.rotated(TAU*posmod(int(sector),SECTOR_COUNT)/float(SECTOR_COUNT))

static func berth(sector,slot,count):
	var axis=direction(sector)
	return CENTER+axis*SHIP_ORBIT_RADIUS+axis.orthogonal()*(slot-(count-1)*0.5)*27.0

static func sector_of(point):
	var vector:Vector2=point-CENTER
	var angle=fposmod(vector.angle(),TAU)
	return posmod(roundi(angle/TAU*SECTOR_COUNT),SECTOR_COUNT)

static func spawn_position(angle,scale=0.94):
	var direction_vector=Vector2.from_angle(angle)
	var radius=1.0/sqrt(pow(direction_vector.x/SPAWN_RADIUS_X,2)+pow(direction_vector.y/SPAWN_RADIUS_Y,2))
	return CENTER+direction_vector*radius*scale

static func surface_point(sector):
	return CENTER+direction(sector)*(CONTACT_RADIUS+8.0)
