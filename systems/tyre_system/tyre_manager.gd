extends RefCounted
class_name TyreManager
const IDS=["FL","FR","RL","RR"]
const PATHS={"C1":"c1","C2":"c2","C3":"c3","C4":"c4","C5":"c5","INTERMEDIATE":"intermediate","FULL WET":"full_wet"}
var compounds: Dictionary={}
var wheels: Dictionary={}
var selected_compound="C3"
var circuit_profile={"abrasion":1.0,"lateral_load":1.0,"traction_demand":1.0,"braking_demand":1.0}
var last_warning=""
func _init():
 for id in PATHS:
  var path="res://data/tyres/"+PATHS[id]+".json"
  if FileAccess.file_exists(path):
   var parsed: Variant=JSON.parse_string(FileAccess.get_file_as_string(path))
   if parsed is Dictionary:
    var valid=true
    for key in ["pressure_target_psi","warmup_rate","optimal_temp_c","wear_rate","temp_max_c","thermal_degradation","mechanical_degradation","temp_min_c","wet_performance","grip"]:
     if not parsed.has(key) or not (parsed[key] is float or parsed[key] is int) or not is_finite(float(parsed[key])): valid=false
    if valid and parsed.has("category"): compounds[id]=parsed
 if not compounds.has(selected_compound) and not compounds.is_empty(): selected_compound=String(compounds.keys()[0])
 for id in IDS: wheels[id]=_fresh()
func _fresh():
 return {"compound":selected_compound,"surface_temp_c":75.0,"core_temp_c":75.0,"pressure_psi":22.0,"wear":0.0,"grip":1.0,"age_seconds":0.0,"thermal_damage":0.0,"mechanical_damage":0.0,"graining":0.0,"blistering":0.0,"flat_spot":0.0,"puncture":false,"structural_damage":false}
func set_compound(name: String)->bool:
 if not compounds.has(name): return false
 selected_compound=name
 for id in IDS:
  wheels[id]["compound"]=name
  wheels[id]["pressure_psi"]=float(compounds[name]["pressure_target_psi"])
 return true
func set_circuit_profile(profile: Dictionary): circuit_profile=profile.duplicate(true)
func reset_wear_for_pit():
 if not compounds.has(selected_compound): return
 for id in IDS:
  var w=_fresh(); w["compound"]=selected_compound; w["pressure_psi"]=float(compounds[selected_compound]["pressure_target_psi"]); wheels[id]=w
func update(dt: float,speed: float,steer: float,throttle: float,brake: float,off_track: bool,weather: WeatherManager,contact_loads: Dictionary={},contact_slips: Dictionary={})->float:
 if not compounds.has(selected_compound) or weather==null or not is_finite(dt) or dt<=0: return 0.0
 if not is_finite(speed) or not is_finite(steer) or not is_finite(throttle) or not is_finite(brake): return 0.0
 speed=maxf(0.0,speed); steer=clampf(steer,-1,1); throttle=clampf(throttle,0,1); brake=clampf(brake,0,1)
 var wet=weather.get_wetness(); var total=0.0; last_warning=""
 for id in IDS:
  var w: Dictionary=wheels[id]; var d: Dictionary=compounds[w["compound"]]
  var front=id=="FL" or id=="FR"; var left=id=="FL" or id=="RL"
  var lateral=absf(steer)*(1.22 if ((steer>0 and not left) or (steer<0 and left)) else 1.0)
  if contact_slips.has(id): lateral=clampf(absf(float(contact_slips[id]))*2.5,0,1.5)
  var load_factor=clampf(float(contact_loads.get(id,1962.0))/1962.0,0.0,2.5)
  var heat=(speed*.006+lateral*5.0+brake*(4.0 if front else 1.5)+throttle*(.35 if front else 1.2))*clampf(load_factor,0.0,1.8)
  var cool=(float(w["surface_temp_c"])-weather.air_temperature_c)*(.018+speed*.0007+weather.wind_speed_mps*.001)
  var surface=clampf(float(w["surface_temp_c"])+(heat-cool)*dt,weather.air_temperature_c,155.0)
  var core=move_toward(float(w["core_temp_c"]),surface,float(d["warmup_rate"])*dt*2.0)
  var pressure=move_toward(float(w["pressure_psi"]),float(d["pressure_target_psi"])*(1+(core-20)*.0034),.035*dt)
  var p_factor=clampf(1-absf(pressure-(float(d["pressure_target_psi"])+.25))*.025,.82,1)
  var t_factor=clampf(1-absf(core-float(d["optimal_temp_c"]))/75,.55,1)
  var slip=lateral*.35+absf(throttle-brake)*.12
  var wear_add=float(d["wear_rate"])*clampf(load_factor,0,2.0)*clampf(speed/5.0,0,1)*(1+slip+(.75 if off_track else 0))*float(circuit_profile.get("abrasion",1))* (1.12 if front else .88)*dt*60
  w["wear"]=clampf(float(w["wear"])+wear_add*(1+maxf(0,surface-float(d["temp_max_c"]))*float(d["thermal_degradation"])),0,100)
  w["thermal_damage"]=clampf(float(w["thermal_damage"])+maxf(0,surface-float(d["temp_max_c"]))*float(d["thermal_degradation"])*dt,0,1)
  w["mechanical_damage"]=clampf(float(w["mechanical_damage"])+slip*float(d["mechanical_degradation"])*dt,0,1)
  if surface>float(d["temp_max_c"])+12: w["blistering"]=clampf(float(w["blistering"])+.0008*dt,0,1)
  if surface<float(d["temp_min_c"]) and lateral>.35: w["graining"]=clampf(float(w["graining"])+.0005*dt,0,1)
  var wet_factor=lerpf(1,float(d["wet_performance"]),wet)
  if d["category"]=="wet": wet_factor=lerpf(.58,1,wet)
  var aquaplane=clampf((weather.water_depth_mm-1.5)/7,0,.55)*(1-float(d["wet_performance"]))*(.42 if d["category"]=="wet" else 1)*clampf(speed/55.0,0.0,1.0)
  var damage=1-float(w["thermal_damage"])*.18-float(w["mechanical_damage"])*.16-float(w["graining"])*.12-float(w["blistering"])*.16-float(w["flat_spot"])*.22
  var grip=float(d["grip"])*t_factor*p_factor*lerpf(1,.62,float(w["wear"])/100)*damage*wet_factor*(1-aquaplane)
  if w["puncture"] or w["structural_damage"]: grip*=.35
  w["surface_temp_c"]=surface; w["core_temp_c"]=core; w["pressure_psi"]=pressure; w["age_seconds"]=float(w["age_seconds"])+dt; w["grip"]=clampf(grip,0.0 if w["puncture"] or w["structural_damage"] else .12,1.15); wheels[id]=w; total+=float(w["grip"])
  if pressure<float(d["pressure_target_psi"])*.88: last_warning=id+" PRESSURE LOW"
  elif float(w["wear"])>75: last_warning=id+" TYRE DEGRADED"
 return total/4
func get_average_wear()->float:
 var v=0.0
 for id in IDS: v+=float(wheels[id]["wear"])
 return v/4
func get_average_temperature()->float:
 var v=0.0
 for id in IDS: v+=float(wheels[id]["core_temp_c"])
 return v/4
