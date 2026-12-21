extends RefCounted
class_name FormulaGTTrack

# Three original proving grounds and the optional user-supplied Spa venue.
const RADIUS := 42.0
const HALF_WIDTH := 6.5
const PIT_HALF_WIDTH := 2.0
const PIT_RADIUS := 51.0
const LAYOUT_NAMES := ["GT OVAL","GT DOUBLE BEND","GT TECHNICAL","SPA-FRANCORCHAMPS 2022"]
const SPA := 3
static var spa := FormulaGTSpaRoute.new()
static var layout_index := 0

static func set_layout(index: int) -> void:
	layout_index=posmod(index,LAYOUT_NAMES.size())
	if layout_index==SPA and not spa.load_route(): layout_index=0

static func is_spa() -> bool:
	return layout_index==SPA

static func lap_length() -> float:
	return spa.length_m if is_spa() else TAU*RADIUS

static func lane_at(point: Vector3) -> float:
	return spa.project(point).y if is_spa() else Vector2(point.x,point.z).length()-center_radius(progress_at(point))

static func ground_height(point: Vector3) -> float:
	return spa.project(point).z if is_spa() else 0.0

static func pit_entry_start() -> float:
	return 0.96 if is_spa() else 0.88

static func pit_entry_end() -> float:
	return 0.985 if is_spa() else 0.94

static func pit_exit_end() -> float:
	return 0.055 if is_spa() else 0.12

static func pit_service_offset() -> float:
	return -19.0 if is_spa() else PIT_RADIUS-RADIUS

static func center_radius(progress: float) -> float:
	var p:=fposmod(progress,1.0)
	# Preserve the start/finish and pit ramps while changing the remaining geometry.
	var envelope:=smoothstep(0.12,0.25,p)*(1.0-smoothstep(0.75,0.88,p))
	match layout_index:
		1: return RADIUS+envelope*8.0*cos(TAU*2.0*p)
		2: return RADIUS+envelope*(5.0*sin(TAU*3.0*p)+4.0*cos(TAU*p))
	return RADIUS

static func line_point(progress: float, offset: float=0.0, height: float=0.0) -> Vector3:
	if is_spa(): return spa.point(progress,offset,height)
	return point_at(progress,center_radius(progress)+offset,height)

static func tangent_at(progress: float, offset: float=0.0) -> Vector3:
	return (line_point(progress+0.0001,offset)-line_point(progress-0.0001,offset)).normalized()

static func distance_scale(progress: float, offset: float=0.0) -> float:
	if is_spa(): return spa.length_m
	return maxf(1.0,line_point(progress+0.0001,offset).distance_to(line_point(progress-0.0001,offset))/0.0002)

static func progress_at(point: Vector3) -> float:
	if is_spa(): return spa.project(point).x
	return fposmod(atan2(point.z,point.x)+PI/2.0,TAU)/TAU

static func pit_radius_at(progress: float) -> float:
	var p:=fposmod(progress,1.0)
	if is_spa():
		if p>=0.96 and p<0.985: return RADIUS+lerpf(-2.0,-19.0,(p-0.96)/0.025)
		if p>=0.985 or p<=0.025: return RADIUS-19.0
		if p<=0.055: return RADIUS+lerpf(-19.0,-2.0,(p-0.025)/0.03)
		return -1.0
	if p>=0.88 and p<0.94: return lerpf(RADIUS+2.0,PIT_RADIUS,(p-0.88)/0.06)
	if p>=0.94 or p<=0.06: return PIT_RADIUS
	if p<=0.12: return lerpf(PIT_RADIUS,RADIUS+2.0,(p-0.06)/0.06)
	return -1.0

static func is_pit_lane(point: Vector3) -> bool:
	var r:=pit_radius_at(progress_at(point))
	if is_spa(): return r>0.0 and absf(lane_at(point)-(r-RADIUS))<=PIT_HALF_WIDTH
	return r>0.0 and absf(Vector2(point.x,point.z).length()-r)<=PIT_HALF_WIDTH

# Entry and exit ramps overlap the main racing surface. Only the separated
# portion triggers the limiter, otherwise cars on the main track are slowed.
static func is_pit_speed_zone(point: Vector3) -> bool:
	if is_spa(): return is_pit_lane(point) and absf(lane_at(point))>spa.half_width(progress_at(point))
	return is_pit_lane(point) and Vector2(point.x,point.z).length()-center_radius(progress_at(point))>HALF_WIDTH

static func is_pit_bay(point: Vector3) -> bool:
	var p:=progress_at(point)
	if is_spa(): return is_pit_lane(point) and minf(p,1.0-p)<=0.003 and absf(lane_at(point)-pit_service_offset())<=1.5
	return is_pit_lane(point) and minf(p,1.0-p)<=0.025 and absf(Vector2(point.x,point.z).length()-PIT_RADIUS)<=1.5

static func is_road(point: Vector3) -> bool:
	if is_spa():
		var projection:=spa.project(point)
		return absf(projection.y)<=spa.half_width(projection.x) or is_pit_lane(point)
	return absf(Vector2(point.x,point.z).length()-center_radius(progress_at(point)))<=HALF_WIDTH or is_pit_lane(point)

static func surface_grip(point: Vector3) -> float:
	return 1.0 if is_road(point) else 0.48

static func point_at(progress: float, radius: float, height: float=0.0) -> Vector3:
	var angle:=-PI/2.0+TAU*progress
	return Vector3(cos(angle)*radius,height,sin(angle)*radius)
