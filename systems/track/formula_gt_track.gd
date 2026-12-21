extends RefCounted
class_name FormulaGTTrack

# Original circular proving ground, not a real F1 venue.
const RADIUS := 42.0
const HALF_WIDTH := 6.5
const PIT_HALF_WIDTH := 2.0
const PIT_RADIUS := 51.0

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

static func is_pit_bay(point: Vector3) -> bool:
	var p:=progress_at(point)
	return is_pit_lane(point) and minf(p,1.0-p)<=0.025 and absf(Vector2(point.x,point.z).length()-PIT_RADIUS)<=1.5

static func is_road(point: Vector3) -> bool:
	return absf(Vector2(point.x,point.z).length()-RADIUS)<=HALF_WIDTH or is_pit_lane(point)

static func surface_grip(point: Vector3) -> float:
	return 1.0 if is_road(point) else 0.48

static func point_at(progress: float, radius: float, height: float=0.0) -> Vector3:
	var angle:=-PI/2.0+TAU*progress
	return Vector3(cos(angle)*radius,height,sin(angle)*radius)
