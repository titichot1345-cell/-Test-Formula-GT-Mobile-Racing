extends RefCounted

# The web shell verifies the complete original GLB before mounting it in MEMFS.
const WEB_PATH := "/tmp/spa_2022.glb"
const BYTES := 161370096
const MESH_COUNT := 101

static func load_full(path: String) -> Node3D:
	var file := FileAccess.open(path, FileAccess.READ)
	if not file or file.get_length() != BYTES or file.get_buffer(4).get_string_from_ascii() != "glTF":
		push_error("Invalid Spa GLB header or size")
		return null
	file.close()
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	state.handle_binary_image = GLTFState.HANDLE_BINARY_EMBED_AS_UNCOMPRESSED
	var err := document.append_from_file(path, state)
	if err != OK or state.get_meshes().size() != MESH_COUNT:
		push_error("Spa GLB import failed: %s" % error_string(err))
		return null
	var scene := document.generate_scene(state) as Node3D
	if scene: scene.name = "Spa2022"
	return scene
