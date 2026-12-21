extends SceneTree
func _initialize():
 check.call_deferred()
func check():
 var count:=0
 var hits:=0
 for rec in JSON.parse_string(FileAccess.get_file_as_string("res://data/dossiers.json")).tracks:
  var t=load("res://scenes/"+rec.id+".tscn").instantiate()
  root.add_child(t)
  t.set_physics_process(false)
  await physics_frame
  await physics_frame
  assert(t.loaded)
  assert(t.guide.curve.point_count==t.samples.size()+1)
  assert(t.pit_path.curve.point_count==73)
  assert(t.get_node("TrackCollision").get_child_count()>=8)
  var space=t.get_world_3d().direct_space_state
  for j in range(12):
   var p=t.along(t.total*j/12.0+.25,0.)
   var ray=PhysicsRayQueryParameters3D.create(p+Vector3.UP,p-Vector3.UP)
   ray.hit_back_faces=true
   assert(not space.intersect_ray(ray).is_empty(),rec.id)
   hits+=1
  t.s=fposmod(t.total*int(t.meta.entry)/t.samples.size()+0.3,t.total)
  t.queued=true
  t.speed=50
  t.move_car(1./60)
  assert(t.pit and t.speed<=16.66)
  for k in range(1200):t.move_car(1./60)
  assert(not t.pit)
  t.s=t.total-.1
  t.speed=30
  t.laps=0
  t.move_car(1./60)
  assert(t.laps==1 and t.car.position.is_finite())
  t.s=0.
  t.laps=0
  t.speed=45.
  t.lateral=0.
  t.pit=false
  for step in range(10000):
   t.speed=45.
   t.move_car(1./60)
   assert(t.car.position.is_finite() and t.camera.position.is_finite())
   if t.laps==1:break
  assert(t.laps==1)
  print("PASS ",rec.id," bodies=",t.get_node("TrackCollision").get_child_count())
  count+=1
  t.free()
 print("COMPLETE ",count," circuits ",hits," road probes")
 quit(0 if count==24 else 1)
