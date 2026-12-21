extends SceneTree

func _initialize() -> void:
	var loader := preload("res://systems/track/spa_glb.gd")
	var path := ProjectSettings.globalize_path(FormulaGTSpaRoute.MODEL_PATH)
	if not FileAccess.file_exists(path):
		print("Spa GLB runtime test skipped: run tools/install_spa_asset.py")
		quit()
		return
	var scene := loader.load_full(path)
	assert(scene != null)
	var meshes := scene.find_children("*","MeshInstance3D",true,false)
	assert(meshes.size()==101)
	var triangles := 0
	for mesh in meshes:
		for index in mesh.mesh.get_surface_count():
			var arrays: Array = mesh.mesh.surface_get_arrays(index)
			triangles += arrays[Mesh.ARRAY_INDEX].size()/3
	assert(triangles==1188763)
	print("Full Spa runtime import passed: %d meshes, %d triangles" % [meshes.size(),triangles])
	scene.free()
	quit()
