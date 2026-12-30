@tool
extends EditorPlugin
# Puts the shaders that the Windows app has prepared in the check of the same code (test/windows.ps1) into the next Windows app. The engine looks there when the
# player's own folder has none. build.sh turns this on when the folder SHADERS is there.

class Shaders extends EditorExportPlugin:
	func _get_name() -> String:
		return "Finished shaders"

	func _export_begin(features: PackedStringArray, _debug: bool, _path: String, _flags: int) -> void:
		if "windows" not in features:
			return
		var from := OS.get_environment("SHADERS")
		var many := 0
		for shader in DirAccess.get_directories_at(from):
			for version in DirAccess.get_directories_at(from.path_join(shader)):
				for file in DirAccess.get_files_at(from.path_join(shader).path_join(version)):
					var at := shader.path_join(version).path_join(file)
					add_file("res://.godot/shader_cache/" + at, FileAccess.get_file_as_bytes(from.path_join(at)), false)
					many += 1
		print("%d finished shaders are inside the Windows app" % many)

var shaders := Shaders.new()

func _enter_tree() -> void:
	add_export_plugin(shaders)

func _exit_tree() -> void:
	remove_export_plugin(shaders)
