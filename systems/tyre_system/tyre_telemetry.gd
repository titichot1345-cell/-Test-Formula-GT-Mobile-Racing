extends RefCounted
class_name TyreTelemetry
static func build_summary(manager: TyreManager)->Dictionary:
 var out={"compound":manager.selected_compound,"wheels":{},"average_grip":0.0,"average_wear":manager.get_average_wear()}
 var g=0.0
 for id in TyreManager.IDS:
  var w=manager.wheels[id]
  out["wheels"][id]={"temperature_c":w["core_temp_c"],"surface_temperature_c":w["surface_temp_c"],"pressure_psi":w["pressure_psi"],"wear_percent":w["wear"],"grip":w["grip"],"age_seconds":w["age_seconds"],"damage":w.duplicate(true)}
  g+=float(w["grip"])
 out["average_grip"]=g/4
 return out
