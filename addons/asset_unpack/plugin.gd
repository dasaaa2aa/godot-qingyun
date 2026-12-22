@tool
extends EditorPlugin
func _enter_tree() -> void:
	if FileAccess.file_exists("res://assets/models/characters/wizard.glb"):
		return
	var zip := ZIPReader.new()
	if zip.open("res://assets.zip") != OK:
		push_warning("assets.zip不存在，模型贴图未解压")
		return
	for path in zip.get_files():
		var data := zip.read_file(path)
		var full := "res://" + path
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(full.get_base_dir()))
		var f := FileAccess.open(full, FileAccess.WRITE)
		if f:
			f.store_buffer(data)
	zip.close()
	print("模型贴图已自动解压，重新打开项目即可")
	get_editor_interface().get_resource_filesystem().scan()
