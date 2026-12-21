@tool
extends EditorPlugin

const Installer = preload("res://addons/spa_asset/installer.gd")

func _enter_tree() -> void:
	call_deferred("_install")

func _install() -> void:
	if not is_inside_tree(): return
	var already_installed:=FileAccess.file_exists(Installer.OUTPUT)
	if Installer.install()!=OK or already_installed: return
	var fs:=EditorInterface.get_resource_filesystem()
	while fs.is_scanning():
		await get_tree().process_frame
		if not is_inside_tree(): return
	fs.scan()
