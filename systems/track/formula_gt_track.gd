extends RefCounted
class_name FormulaGTTrack

# Original circular proving ground, not a real F1 venue.
const RADIUS := 42.0
const HALF_WIDTH := 6.5
const PIT_HALF_WIDTH := 2.0
const PIT_RADIUS := 51.0
const LAYOUT_NAMES := ["GT OVAL","GT DOUBLE BEND","GT TECHNICAL"]
static var layout_index := 0

static func set_layout(index: int) -> void:
	layout_index=posmod(index,LAYOUT_NAMES.size())

static func center_radius(progress: float) -> float:
	var p:=fposmod(progress,1.0)
	# Preserve the start/finish and pit ramps while changing the remaining geometry.
	var envelope:=smoothstep(0.12,0.25,p)*(1.0-smoothstep(0.75,0.88,p))
	match layout_index:
		1: return RADIUS+envelope*8.0*cos(TAU*2.0*p)
		2: return RADIUS+envelope*(5.0*sin(TAU*3.0*p)+4.0*cos(TAU*p))
	return RADIUS

static func line_point(progress: float, offset: float=0.0, height: float=0.0) -> Vector3:
	return point_at(progress,center_radius(progress)+offset,height)

static func tangent_at(progress: float, offset: float=0.0) -> Vector3:
	return (line_point(progress+0.0001,offset)-line_point(progress-0.0001,offset)).normalized()

static func distance_scale(progress: float, offset: float=0.0) -> float:
	return maxf(1.0,line_point(progress+0.0001,offset).distance_to(line_point(progress-0.0001,offset))/0.0002)

static func progress_at(point: Vector3) -> float:
	return fposmod(atan2(point.z,point.x)+PI/2.0,TAU)/TAU

static func pit_radius_at(progress: float) -> float:
	var p:=fposmod(progress,1.0)
	if p>=0.88 and p<0.94: return lerpf(RADIUS+2.0,PIT_RADIUS,(p-0.88)/0.06)
	if p>=0.94 or p<=0.06: return PIT_RADIUS
	if p<=0.12: return lerpf(PIT_RADIUS,RADIUS+2.0,(p-0.06)/0.06)
	return -1.0

static func is_pit_lane(point: Vector3) -> bool:
	var r:=pit_radius_at(progress_at(point))
	return r>0.0 and absf(Vector2(point.x,point.z).length()-r)<=PIT_HALF_WIDTH

# Entry and exit ramps overlap the main racing surface. Only the separated
# portion triggers the limiter, otherwise cars on the main track are slowed.
static func is_pit_speed_zone(point: Vector3) -> bool:
	return is_pit_lane(point) and Vector2(point.x,point.z).length()-center_radius(progress_at(point))>HALF_WIDTH

static func is_pit_bay(point: Vector3) -> bool:
	var p:=progress_at(point)
	return is_pit_lane(point) and minf(p,1.0-p)<=0.025 and absf(Vector2(point.x,point.z).length()-PIT_RADIUS)<=1.5

static func is_road(point: Vector3) -> bool:
	return absf(Vector2(point.x,point.z).length()-center_radius(progress_at(point)))<=HALF_WIDTH or is_pit_lane(point)

static func surface_grip(point: Vector3) -> float:
	return 1.0 if is_road(point) else 0.48

static func point_at(progress: float, radius: float, height: float=0.0) -> Vector3:
	var angle:=-PI/2.0+TAU*progress
	return Vector3(cos(angle)*radius,height,sin(angle)*radius)
