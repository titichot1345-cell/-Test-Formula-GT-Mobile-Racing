extends RefCounted
class_name FormulaGTSpaRoute
# The route samples are derived from the supplied model's road markings.
const ROUTE_PATH := "res://data/circuits/spa_route.json"
const MODEL_PATH := "res://assets/tracks/spa_2022.glb"
const CELL := 32.0
var points := PackedVector3Array()
var widths := PackedFloat32Array()
var buckets: Dictionary = {}
var length_m := 0.0

func load_route() -> bool:
	if not points.is_empty(): return true
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(ROUTE_PATH))
	if not parsed is Dictionary or not parsed.has("points"): return false
	length_m = float(parsed.length)
	for row in parsed.points:
		points.append(Vector3(float(row[0]),float(row[1]),float(row[2])))
		widths.append(float(row[3]))
	for i in points.size():
		var a := cell(points[i])
		var b := cell(points[(i+1)%points.size()])
		for x in range(mini(a.x,b.x),maxi(a.x,b.x)+1):
			for z in range(mini(a.y,b.y),maxi(a.y,b.y)+1):
				var key := Vector2i(x,z)
				if not buckets.has(key): buckets[key]=[]
				buckets[key].append(i)
	return points.size()>10 and length_m>100.0

func cell(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x/CELL),floori(p.z/CELL))

func base(p: float) -> Vector3:
	var s := fposmod(p,1.0)*points.size()
	var i := floori(s)
	return points[i].lerp(points[(i+1)%points.size()],s-i)

func tangent(p: float) -> Vector3:
	return (base(p+0.0004)-base(p-0.0004)).normalized()

func point(p: float, offset: float, height: float) -> Vector3:
	var side := tangent(p).cross(Vector3.UP).normalized()
	return base(p)+side*offset+Vector3.UP*height

func project(p: Vector3) -> Vector3:
	# x=normalized lap progress, y=signed lateral offset, z=road height.
	var key := cell(p)
	var candidates: Array = []
	for x in range(-1,2):
		for z in range(-1,2):
			candidates.append_array(buckets.get(key+Vector2i(x,z),[]))
	if candidates.is_empty():
		candidates=range(points.size())
	var best := INF
	var result := Vector3.ZERO
	var flat := Vector2(p.x,p.z)
	for i in candidates:
		var a: Vector3=points[i]
		var b: Vector3=points[(i+1)%points.size()]
		var start:=Vector2(a.x,a.z)
		var edge:=Vector2(b.x-a.x,b.z-a.z)
		var f:=clampf((flat-start).dot(edge)/maxf(0.001,edge.length_squared()),0,1)
		var dist:=flat-(start+edge*f)
		var score:=dist.length_squared()
		if score<best:
			best=score
			var side:=Vector2(-edge.y,edge.x).normalized()
			result=Vector3(fposmod((i+f)/points.size(),1.0),dist.dot(side),lerpf(a.y,b.y,f))
	return result

func half_width(p: float) -> float:
	return widths[mini(points.size()-1,floori(fposmod(p,1.0)*points.size()))]
