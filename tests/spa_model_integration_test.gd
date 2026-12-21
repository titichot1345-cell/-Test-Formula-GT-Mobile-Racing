extends SceneTree
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	if not ResourceLoader.exists(FormulaGTSpaRoute.MODEL_PATH):
		print("Spa model integration skipped: user asset not installed")
		quit()
		return
	var game=load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	assert(FormulaGTTrack.is_spa())
	assert(game.has_node("Spa2022"))
	assert(game.ai_cars.size()==3)
	assert(FormulaGTTrack.is_road(game.car.position))
	assert(absf(game.car.position.y-FormulaGTTrack.ground_height(game.car.position)-0.48)<0.1)
	game.race_manager.start_race()
	game.throttle_input=1.0
	for i in range(120):
		game._physics_process(1.0/60.0)
	assert(game.speed>1.0)
	assert(FormulaGTTrack.is_road(game.car.position))
	print("Spa model integration passed; player speed %.1f m/s" % game.speed)
	game.free()
	FormulaGTTrack.set_layout(0)
	quit()
