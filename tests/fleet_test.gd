extends SceneTree
const Fleet = preload("res://vehicles/fleet.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	assert(Fleet.grid(["PLAYER","PLAYER","AI_2","AI_3"])==Fleet.ENTRIES.keys())
	root.set_meta("gt_track",0)
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	var cars := {"PLAYER":game.car}
	for ai in game.ai_cars:
		cars[ai.driver_id] = ai
		assert(ai.trim == Fleet.ENTRIES[ai.driver_id].trim)
		assert(ai.team_name == Fleet.ENTRIES[ai.driver_id].team)
	assert(cars.size()==4)
	game.race_manager.start_race()
	game.throttle_input = 1.0
	for i in range(30):
		game._physics_process(1.0/60.0)
	var keys := []
	for id in Fleet.ENTRIES:
		var entry: Dictionary = Fleet.ENTRIES[id]
		assert(not keys.has(entry.key))
		keys.append(entry.key)
		var visual: Node3D = cars[id].get_node("FleetVisual")
		var body: ArrayMesh = visual.get_node("Body").mesh
		assert(body.get_surface_count()==1 and body.get_faces().size()>100)
		assert((body.surface_get_material(0) as StandardMaterial3D).vertex_color_use_as_albedo)
		var triangles: int = body.get_faces().size()/3 + visual.get_node("RearFlap/Blade").mesh.get_faces().size()/3
		for corner in FormulaGTVehicle.WHEEL_IDS:
			var pivot: Node3D = visual.get_node(corner)
			assert(not pivot.basis.is_equal_approx(Basis.IDENTITY))
			var wheel: ArrayMesh = pivot.get_node("Wheel").mesh
			assert(wheel.get_faces().size()>100)
			triangles += wheel.get_faces().size()/3
		print("%s %d triangles, moving wheels" % [id,triangles])
	game.player_pose.present(0,0.2,true)
	assert(game.car.get_node("FleetVisual/FL").basis.z != game.car.get_node("FleetVisual/RL").basis.z)
	assert(game.car.get_node("FleetVisual/RearFlap").rotation.x < 0)
	game.free()
	print("Fleet integration passed")
	quit()
