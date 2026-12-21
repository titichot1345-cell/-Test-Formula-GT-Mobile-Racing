extends SceneTree
func _initialize() -> void:
	FormulaGTTrack.set_layout(FormulaGTTrack.SPA)
	assert(FormulaGTTrack.is_spa())
	assert(FormulaGTTrack.lap_length()>6900 and FormulaGTTrack.lap_length()<7100)
	var lowest:=INF
	var highest:=-INF
	for i in range(500):
		var p:=float(i)/500.0
		var point:=FormulaGTTrack.line_point(p)
		var measured:=FormulaGTTrack.progress_at(point)
		assert(absf(fposmod(measured-p+0.5,1.0)-0.5)<0.002)
		assert(FormulaGTTrack.is_road(point))
		assert(absf(FormulaGTTrack.ground_height(point)-point.y)<0.5)
		lowest=minf(lowest,point.y)
		highest=maxf(highest,point.y)
	assert(highest-lowest>90.0)
	var pit:=FormulaGTTrack.line_point(0.0,FormulaGTTrack.pit_service_offset())
	assert(FormulaGTTrack.is_pit_bay(pit))
	assert(FormulaGTTrack.is_pit_speed_zone(pit))
	var vehicle:=FormulaGTVehicle.new()
	var tangent:=FormulaGTTrack.tangent_at(0.0)
	vehicle.reset_at(FormulaGTTrack.line_point(0,0,0.494),atan2(-tangent.x,-tangent.z))
	for i in range(240):
		assert(vehicle.step(1.0/240.0,0.5,0.0,0.0,{}))
	assert(vehicle.contact_count>0)
	assert(vehicle.horizontal_speed()>1.0)
	FormulaGTTrack.set_layout(0)
	print("Spa route regression passed; elevation %.1f m" % (highest-lowest))
	quit()
