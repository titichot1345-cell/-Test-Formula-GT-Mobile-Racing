extends Node3D
class_name SpaCircuitBuilder

# Playable Spa-Francorchamps route approximation.
# Hand-authored control points; not survey-grade FIA coordinates.
const TRACK_WIDTH := 13.0
const PIT_WIDTH := 8.0
const DISPLAY_LENGTH_KM := 7.004
const TRACK_POINTS := [
 Vector3(-150,0,112),Vector3(-125,0,112),Vector3(-106,0,105),Vector3(-94,0,88),
 Vector3(-88,0,63),Vector3(-78,0,42),Vector3(-65,0,18),Vector3(-45,0,-10),
 Vector3(-18,0,-38),Vector3(15,0,-58),Vector3(54,0,-72),Vector3(91,0,-83),
 Vector3(118,0,-91),Vector3(133,0,-104),Vector3(136,0,-122),Vector3(125,0,-139),
 Vector3(103,0,-145),Vector3(80,0,-137),Vector3(62,0,-119),Vector3(45,0,-103),
 Vector3(25,0,-92),Vector3(4,0,-83),Vector3(-18,0,-74),Vector3(-38,0,-58),
 Vector3(-54,0,-37),Vector3(-62,0,-12),Vector3(-55,0,13),Vector3(-38,0,34),
 Vector3(-18,0,47),Vector3(2,0,57),Vector3(23,0,69),Vector3(42,0,84),
 Vector3(48,0,102),Vector3(39,0,119),Vector3(20,0,129),Vector3(-3,0,132),
 Vector3(-27,0,129),Vector3(-52,0,125),Vector3(-80,0,120),Vector3(-111,0,115),
 Vector3(-150,0,112)
]
# Independent pit-lane branch from the Bus Stop approach to the La Source exit.
const PIT_POINTS := [
 Vector3(-111,0,115),Vector3(-91,0,106),Vector3(-72,0,98),Vector3(-49,0,91),
 Vector3(-25,0,86),Vector3(2,0,82),Vector3(30,0,80),Vector3(58,0,79),
 Vector3(83,0,81),Vector3(104,0,87),Vector3(122,0,97),Vector3(137,0,108),
 Vector3(145,0,121),Vector3(137,0,133),Vector3(117,0,139),Vector3(90,0,139),
 Vector3(61,0,137),Vector3(33,0,133),Vector3(5,0,128),Vector3(-24,0,123),
 Vector3(-54,0,118),Vector3(-84,0,113),Vector3(-150,0,112)
]
var cumulative: PackedFloat32Array = PackedFloat32Array()
var track_length := 0.0

func _ready() -> void:
 _build_route_mesh(TRACK_POINTS,TRACK_WIDTH,Color(0.105,0.11,0.125),"Spa Racing Surface")
 _build_route_mesh(PIT_POINTS,PIT_WIDTH,Color(0.16,0.16,0.17),"Separate Pit Lane")
 _build_start_finish()
 _build_pit_markings()
 _build_landmark_signs()
 _build_track_lookup()

func _build_track_lookup() -> void:
 cumulative.clear()
 cumulative.append(0.0)
 track_length=0.0
 for i in range(TRACK_POINTS.size()-1):
  track_length+=TRACK_POINTS[i].distance_to(TRACK_POINTS[i+1])
  cumulative.append(track_length)

func get_track_length_world() -> float:
 return track_length

func sample_track(progress: float) -> Dictionary:
 var target:=fposmod(progress,1.0)*track_length
 for i in range(cumulative.size()-1):
  if target<=cumulative[i+1]:
   var span:=maxf(0.001,cumulative[i+1]-cumulative[i])
   var t:float=(target-cumulative[i])/span
   return {"position":TRACK_POINTS[i].lerp(TRACK_POINTS[i+1],t),"tangent":(TRACK_POINTS[i+1]-TRACK_POINTS[i]).normalized()}
 return {"position":TRACK_POINTS[0],"tangent":(TRACK_POINTS[1]-TRACK_POINTS[0]).normalized()}

func distance_to_track(point: Vector3) -> float:
 var best:=INF
 for i in range(TRACK_POINTS.size()-1):
  var a:Vector3=TRACK_POINTS[i]
  var b:Vector3=TRACK_POINTS[i+1]
  var ab:=b-a
  var t:=clampf((point-a).dot(ab)/maxf(0.001,ab.length_squared()),0.0,1.0)
  best=minf(best,point.distance_to(a+ab*t))
 return best

func _build_route_mesh(points: Array,width: float,color: Color,node_name: String) -> void:
 var root:=Node3D.new()
 root.name=node_name
 add_child(root)
 for i in range(points.size()-1):
  var a:Vector3=points[i]
  var b:Vector3=points[i+1]
  var delta:=b-a
  var length:=delta.length()
  if length<0.1:
   continue
  var road:=MeshInstance3D.new()
  var mesh:=BoxMesh.new()
  mesh.size=Vector3(width,0.12,length+0.8)
  road.mesh=mesh
  road.position=(a+b)*0.5+Vector3.UP*0.02
  road.rotation.y=atan2(delta.x,delta.z)
  var material:=StandardMaterial3D.new()
  material.albedo_color=color
  material.roughness=0.94
  road.material_override=material
  root.add_child(road)

func _build_start_finish() -> void:
 var line:=MeshInstance3D.new()
 var mesh:=BoxMesh.new()
 mesh.size=Vector3(TRACK_WIDTH,0.035,0.8)
 line.mesh=mesh
 line.position=Vector3(-150,0.11,112)
 line.rotation.y=PI/2.0
 var mat:=StandardMaterial3D.new()
 mat.albedo_color=Color.WHITE
 line.material_override=mat
 add_child(line)

func _build_pit_markings() -> void:
 for i in range(5):
  var mark:=MeshInstance3D.new()
  var mesh:=BoxMesh.new()
  mesh.size=Vector3(0.35,0.04,4.0)
  mark.mesh=mesh
  mark.position=Vector3(-25.0+float(i)*13.0,0.12,86.0)
  var mat:=StandardMaterial3D.new()
  mat.albedo_color=Color(0.95,0.9,0.1)
  mark.material_override=mat
  add_child(mark)
 var box:=MeshInstance3D.new()
 var box_mesh:=BoxMesh.new()
 box_mesh.size=Vector3(9.0,0.08,5.0)
 box.mesh=box_mesh
 box.position=Vector3(58,0.15,79)
 var box_mat:=StandardMaterial3D.new()
 box_mat.albedo_color=Color(0.95,0.82,0.12)
 box.material_override=box_mat
 add_child(box)

func _build_landmark_signs() -> void:
 var labels: Array = [
  ["LA SOURCE",Vector3(-150,1,112)],["EAU ROUGE",Vector3(-94,1,88)],
  ["RAIDILLON",Vector3(-65,1,18)],["KEMMEL",Vector3(54,1,-72)],
  ["LES COMBES",Vector3(133,1,-104)],["POUHON",Vector3(-54,1,-37)],
  ["BLANCHIMONT",Vector3(48,1,102)],["BUS STOP",Vector3(-111,1,115)],
  ["PIT ENTRY",Vector3(-91,1,106)],["PIT EXIT",Vector3(-150,1,112)]
 ]
 for item in labels:
  var label:=Label3D.new()
  label.text=String(item[0])
  label.position=item[1]
  label.font_size=28
  label.outline_size=6
  label.modulate=Color(1.0,0.95,0.72)
  add_child(label)


func get_pit_lane_length_world() -> float:
	var total := 0.0
	for i in range(PIT_POINTS.size() - 1):
		total += PIT_POINTS[i].distance_to(PIT_POINTS[i + 1])
	return total

func sample_pit(progress: float) -> Dictionary:
	var total := get_pit_lane_length_world()
	var target := clampf(progress, 0.0, 1.0) * total
	for i in range(PIT_POINTS.size() - 1):
		var span := PIT_POINTS[i].distance_to(PIT_POINTS[i + 1])
		if target <= span:
			var t := target / maxf(0.001, span)
			var delta: Vector3 = PIT_POINTS[i + 1] - PIT_POINTS[i]
			return {"position": PIT_POINTS[i].lerp(PIT_POINTS[i + 1], t), "tangent": delta.normalized()}
		target -= span
	var last := PIT_POINTS.size() - 1
	return {"position": PIT_POINTS[last], "tangent": (PIT_POINTS[last] - PIT_POINTS[last - 1]).normalized()}
