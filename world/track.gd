extends Node3D

@export var code := "MEL"
var samples: Array
var meta: Dictionary
var car := Node3D.new()
var camera := Camera3D.new()
var info := Label.new()
var s := 0.0
var lateral := 0.0
var speed := 0.0
var clock := 0.0
var last := 0.0
var laps := 0
var pit := false
var queued := false
var off := false
var touched := {}
var loaded := false
var total := 0.0
var hit := false
var steer := 0.0
var guide: Path3D
var pit_path: Path3D

func group(parent, title):
 var child := Node3D.new()
 child.name = title
 parent.add_child(child)
 return child

func point(i:int, q:float=0.0) -> Vector3:
 var a = samples[posmod(i-1,samples.size())]
 var b = samples[posmod(i+1,samples.size())]
 var p = samples[posmod(i,samples.size())]
 var right := Vector3(a[1]-b[1],0,b[0]-a[0]).normalized()
 return Vector3(p[0],p[2]+q*p[4],p[1])+right*q

func along(dist:float,q:float) -> Vector3:
 var u := fposmod(dist,total)*samples.size()/total
 var i := floori(u)
 return point(i,q).lerp(point(i+1,q),u-i)

func route(parent,title):
 var node := Path3D.new()
 node.name=title
 node.curve=Curve3D.new()
 parent.add_child(node)
 return node

func mark(parent,title,i:int):
 var marker := Marker3D.new()
 marker.name=title
 marker.position=point(i)
 parent.add_child(marker)

func _ready():
 meta=JSON.parse_string(FileAccess.get_file_as_string("res://data/"+code+".json"))
 samples=meta.samples
 total=meta.m
 var doc := GLTFDocument.new()
 var state := GLTFState.new()
 var path := "res://models/"+code+".glb"
 var err := doc.append_from_buffer(FileAccess.get_file_as_bytes(path),"res://models/",state)
 if err!=OK:
  push_error("Build circuit GLBs with Blender before driving: "+code)
  set_physics_process(false)
  return
 var visual=doc.generate_scene(state)
 visual.name="TrackVisuals"
 add_child(visual)
 var collisions=group(self,"TrackCollision")
 for obj in visual.find_children("*","MeshInstance3D",true,false):
  var key=String(obj.name).trim_prefix(code+"_")
  if key.begins_with("ROAD") or key.begins_with("WALL") or key.begins_with("KERB") or key in ["PIT","PIT_WALL"]:
   var body := StaticBody3D.new()
   body.name=key
   collisions.add_child(body)
   body.global_transform=obj.global_transform
   var shape := CollisionShape3D.new()
   shape.shape=obj.mesh.create_trimesh_shape()
   shape.shape.backface_collision=true
   body.add_child(shape)
 var nav=group(self,"TrackNavigation")
 guide=route(nav,"MainRacingLine")
 pit_path=route(nav,"PitLanePath")
 var checks=group(nav,"Checkpoints")
 for i in range(samples.size()):
  guide.curve.add_point(point(i,samples[i][7]))
 guide.curve.add_point(point(0,samples[0][7]))
 for i in range(73):
  var k=posmod(int(meta.entry)+i,samples.size())
  pit_path.curve.add_point(point(k,samples[k][6]))
 for i in range(12):mark(checks,"Gate"+str(i),i*samples.size()/12)
 mark(nav,"StartFinish",0)
 mark(nav,"Sector2",samples.size()/3)
 mark(nav,"Sector3",samples.size()*2/3)
 var systems=group(self,"TrackSystems")
 mark(systems,"PitEntry",int(meta.entry))
 mark(systems,"PitExit",int(meta.entry)+72)
 var limits=route(systems,"LeftLimit")
 var right=route(systems,"RightLimit")
 for i in range(samples.size()+1):
  var width=samples[i%samples.size()][3]
  limits.curve.add_point(point(i,-width))
  right.curve.add_point(point(i,width))
 var ground:=MeshInstance3D.new()
 ground.name="TerrainBase"
 ground.mesh=PlaneMesh.new()
 ground.mesh.size=Vector2(7000,7000)
 ground.position.y=-1.25
 paint(ground,"A98C5E" if "desert" in meta.theme or meta.theme=="dunes" else "406546")
 add_child(ground)
 var env:=WorldEnvironment.new()
 env.environment=Environment.new()
 env.environment.background_mode=Environment.BG_COLOR
 var night=meta.theme.ends_with("night")
 env.environment.background_color=Color("111832") if night else Color("91c7ec")
 env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
 env.environment.ambient_light_color=Color("abc9ff") if night else Color.WHITE
 env.environment.ambient_light_energy=0.68
 env.environment.fog_enabled=true
 env.environment.fog_density=0.002
 env.environment.fog_light_color=env.environment.background_color
 add_child(env)
 var sun:=DirectionalLight3D.new()
 sun.rotation_degrees=Vector3(-58,-36,0)
 sun.light_energy=0.78 if night else 1.45
 add_child(sun)
 add_child(car)
 block(car,Vector3(0,.36,0),Vector3(.8,.54,3.65),"ef233c")
 block(car,Vector3(0,.2,-2),Vector3(1.9,.13,.45),"171923")
 block(car,Vector3(0,.79,1.87),Vector3(1.7,.22,.39),"151722")
 block(car,Vector3(0,.74,.13),Vector3(.45,.35,.5),"d7fa51")
 for side in [-1,1]:
  block(car,Vector3(side*.53,.32,.42),Vector3(.55,.36,1.7),"dc183b")
  for z in [-1.48,1.48]:
   var wheel:=MeshInstance3D.new()
   var cyl:=CylinderMesh.new()
   cyl.top_radius=.34
   cyl.bottom_radius=.34
   cyl.height=.36
   wheel.mesh=cyl
   wheel.rotation.z=PI/2
   wheel.position=Vector3(.81*side,.34,z)
   paint(wheel,"141821")
   car.add_child(wheel)
 add_child(camera)
 camera.current=true
 camera.far=800
 camera.fov=68
 hud()
 loaded=true
 move_car(0.)

func paint(node,col):
 var mat:=StandardMaterial3D.new()
 mat.albedo_color=Color(col)
 node.material_override=mat

func block(parent,p,dimensions,col):
 var node:=MeshInstance3D.new()
 node.mesh=BoxMesh.new()
 node.mesh.size=dimensions
 node.position=p
 paint(node,col)
 parent.add_child(node)

func hud():
 var ui:=CanvasLayer.new()
 add_child(ui)
 var menu:=OptionButton.new()
 menu.position=Vector2(15,15)
 menu.custom_minimum_size=Vector2(300,48)
 ui.add_child(menu)
 var records=JSON.parse_string(FileAccess.get_file_as_string("res://data/dossiers.json")).tracks
 for rec in records:
  menu.add_item(rec.id+"   "+rec.city)
  if rec.id==code:menu.select(menu.item_count-1)
 menu.item_selected.connect(func(i):get_tree().change_scene_to_file("res://scenes/"+records[i].id+".tscn"))
 info.position=Vector2(335,22)
 info.add_theme_font_size_override("font_size",21)
 info.add_theme_constant_override("outline_size",6)
 info.add_theme_color_override("font_outline_color",Color.BLACK)
 ui.add_child(info)
 for a in [["LEFT",18],["RIGHT",176],["PIT",566],["BRAKE",958],["GAS",1116]]:
  var button:=Button.new()
  button.text=a[0]
  button.position=Vector2(a[1],584)
  button.size=Vector2(140,105)
  button.focus_mode=Control.FOCUS_NONE
  ui.add_child(button)
  var key=a[0]
  if key=="PIT":button.pressed.connect(func():queued=not queued)
  else:
   button.button_down.connect(func():touched[key]=true)
   button.button_up.connect(func():touched[key]=false)

func _notification(what):
 if what==NOTIFICATION_APPLICATION_FOCUS_OUT:
  touched.clear()
  speed=0

func _unhandled_key_input(e):
 if e.pressed and not e.echo and e.keycode==KEY_P:queued=not queued

func pressed(key,button):
 return Input.is_key_pressed(key) or touched.get(button,false)

func _physics_process(dt):
 var gas=pressed(KEY_UP,"GAS")
 var brake=pressed(KEY_DOWN,"BRAKE")
 steer=float(pressed(KEY_RIGHT,"RIGHT"))-float(pressed(KEY_LEFT,"LEFT"))
 speed=clampf(speed+dt*((14.0 if gas else 0.0)-(32.0 if brake else 0.0)-.8-.0016*speed*speed-(7.0 if off else 0.0)),0,90)
 move_car(dt)

func move_car(dt):
 var u=s*samples.size()/total
 var i=floori(u)%samples.size()
 var zone=posmod(i-int(meta.entry),samples.size())
 if queued and zone<3:
  pit=true
  queued=false
 if zone>=72:pit=false
 if pit:speed=minf(speed,16.66)
 var edge=float(samples[i][3])
 hit=false
 if pit:
  lateral=lerpf(samples[i][6],samples[(i+1)%samples.size()][6],u-floor(u))
 else:
  lateral+=dt*minf(9.,speed*.32)*(steer-clampf(samples[i][5]*speed*speed/80.,-.5,.5))
  var bound=edge+1.75
  if zone>=17 and zone<=55 and lateral*meta.side>0:bound=edge+.59
  if absf(lateral)>bound:
   hit=true
   lateral=clampf(lateral,-bound,bound)
   speed=maxf(0.,speed-22*dt)
 off=not pit and absf(lateral)>edge
 if speed>0 or clock>0:clock+=dt
 s+=speed*dt
 if s>=total:
  s-=total
  laps+=1
  last=clock
  clock=0
 var p=along(s,lateral)+Vector3.UP*(.065 if pit else .035)
 var dir=(along(s+2,lateral)-along(s-2,lateral)).normalized()
 car.position=p
 car.look_at(p+dir)
 camera.position=p-dir*7.3+Vector3.UP*2.8
 camera.look_at(p+dir*10+Vector3.UP*.6)
 info.text="%s   %03d km/h    LAP %d   %.2f s    LAST %.2f    %s  |  PROTOTYPE" % [code,speed*3.6,laps+1,clock,last,"PIT" if pit else "PIT ARMED" if queued else "WALL" if hit else "LIMIT" if off else "S"+str(1+int(3*s/total))]
