@tool
extends RefCounted

const PARTS := "res://assets/tracks/spa_parts/"
const OUTPUT := "res://assets/tracks/spa_2022.glb"
const TEMP := "res://assets/tracks/.spa-install.tmp"
const SIZE := 161370096
const SHA := "e34248638810b3bd64b794075384e3e07a6d92969f71430524472dd63cd5c0b1"

static func install() -> Error:
	if FileAccess.file_exists(OUTPUT):
		var existing := FileAccess.open(OUTPUT,FileAccess.READ)
		if existing == null or existing.get_length()!=SIZE or FileAccess.get_sha256(OUTPUT)!=SHA:
			push_error("Spa installer: refusing to overwrite a different existing GLB.")
			return ERR_FILE_CORRUPT
		return OK
	var manifest = JSON.parse_string(FileAccess.get_file_as_string(PARTS+"manifest.json"))
	if not manifest is Dictionary or manifest.get("sha256")!=SHA or int(manifest.get("size",0))!=SIZE or not manifest.get("parts") is Array:
		push_error("Spa installer: missing or invalid manifest.")
		return ERR_FILE_CORRUPT
	var output := FileAccess.open(TEMP,FileAccess.WRITE)
	if output == null:
		return FileAccess.get_open_error()
	var parts: Array=manifest.parts
	var result:=OK
	for i in parts.size():
		var row = parts[i]
		var name := "part-%03d.bin" % i
		if not row is Dictionary or row.get("file")!=name:
			result=ERR_FILE_CORRUPT
			break
		var input := FileAccess.open(PARTS+name,FileAccess.READ)
		if input == null or input.get_length()!=int(row.get("size",-1)):
			result=ERR_FILE_CORRUPT
			break
		var data := input.get_buffer(input.get_length())
		var hash := HashingContext.new()
		hash.start(HashingContext.HASH_SHA256)
		hash.update(data)
		if hash.finish().hex_encode()!=String(row.get("sha256","")):
			result=ERR_FILE_CORRUPT
			break
		output.store_buffer(data)
		if output.get_error()!=OK:
			result=output.get_error()
			break
	var installed_size:=output.get_position()
	output.close()
	if result==OK and (installed_size!=SIZE or FileAccess.get_sha256(TEMP)!=SHA):
		result=ERR_FILE_CORRUPT
	if result==OK:
		if FileAccess.file_exists(OUTPUT):
			result=ERR_ALREADY_EXISTS
		else:
			result=DirAccess.rename_absolute(ProjectSettings.globalize_path(TEMP),ProjectSettings.globalize_path(OUTPUT))
	if result!=OK:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEMP))
		push_error("Spa installer: reconstruction failed: "+error_string(result))
	else:
		print("Spa installer: original GLB reconstructed and SHA-256 verified.")
	return result
