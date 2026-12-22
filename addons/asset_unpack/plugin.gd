@tool
extends EditorPlugin
func _enter_tree() -> void:
	if not FileAccess.file_exists("res://assets.zip"):
		push_warning("assets.zip不存在，模型贴图未解压")
		return
	var md5 := FileAccess.get_md5("res://assets.zip")
	var stamp := "res://.godot/assets_md5.txt"
	if FileAccess.file_exists(stamp) and FileAccess.get_file_as_string(stamp).strip_edges() == md5 and FileAccess.file_exists("res://assets/models/characters/wizard.glb"):
		return
	var zip := ZIPReader.new()
	if zip.open("res://assets.zip") != OK:
		return
	for path in zip.get_files():
		var data := zip.read_file(path)
		var full := "res://" + path
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(full.get_base_dir()))
		var f := FileAccess.open(full, FileAccess.WRITE)
		if f:
			f.store_buffer(data)
	zip.close()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.godot"))
	var sf := FileAccess.open(stamp, FileAccess.WRITE)
	if sf:
		sf.store_string(md5)
	print("模型贴图已自动解压更新")
	get_editor_interface().get_resource_filesystem().scan()
