extends SceneTree

func _initialize() -> void:
	var game = load("res://scripts/main.gd").new()
	var vehicle: FormulaGTVehicle = game.vehicle
	vehicle.reset_at(Vector3(0,0.494,-42),0)
	for tick in range(2400):
		assert(vehicle.step(1.0/240.0,1,0,0,{},false,0,94,game.gear))
		game.speed = vehicle.horizontal_speed()
		game._update_gear()
	print("10s full throttle: gear %d speed %.3f rpm %.1f" % [game.gear,game.speed,game.engine_rpm])
	assert(game.gear == 8 and game.speed > 33)
	var drive = FormulaGTVehicle.Powertrain
	for gear in range(1,9):
		assert(drive.rpm(-10,gear)==1100.0)
		assert(drive.drive_multiplier(0,gear)==1.0)
		var limit: float = (12500.0-1100.0)/(185.0*drive.GEAR_RATIOS[gear-1])
		assert(is_zero_approx(drive.drive_multiplier(limit,gear)))
		if gear < 8:
			var shift: float = (7601.0-1100.0)/(185.0*drive.GEAR_RATIOS[gear-1])
			assert(drive.auto_gear(shift,gear)==gear+1)
			assert(drive.auto_gear(shift,gear+1)==gear+1)
	game.manual_gear_enabled = true
	game.gear = 3
	vehicle.state.linear_velocity_world_mps = Vector3(40,0,0)
	game._update_gear()
	assert(game.gear==3 and game.engine_rpm==1100)
	vehicle.state.linear_velocity_world_mps = Vector3(0,0,-33)
	game._update_gear()
	assert(game.gear==3 and game.engine_rpm>12500)
	assert(vehicle.step(1.0/240.0,1,1,0,{},false,0,94,3))
	assert(vehicle.drive_force_n==0 and vehicle.brake_force_n>0)
	vehicle.reset_at(Vector3.ZERO,0)
	assert(vehicle.contact_count==0 and vehicle.drive_force_n==0 and vehicle.brake_force_n==0)
	game.manual_gear_enabled = false
	game.gear = 8
	for expected in range(7,0,-1):
		game._update_gear()
		assert(game.gear==expected)
	game.free()
	print("Powertrain regression passed")
	quit()
