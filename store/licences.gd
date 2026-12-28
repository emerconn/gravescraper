extends SceneTree
# Prints the licences of Godot and of everything inside Godot, for the file that goes along with the apps (upload.sh).

func _initialize() -> void:
	print("LICENCES\nGravescraper is made with the Godot Engine (https://godotengine.org).\n\n", Engine.get_license_text())
	for part: Dictionary in Engine.get_copyright_info():
		print("\n", part.name)
		for piece: Dictionary in part.parts:
			for line: String in piece.copyright:
				print("  (c) ", line)
			print("  Licence: ", piece.license)
	var all := Engine.get_license_info()
	for name: String in all:
		print("\n--- ", name, " ---\n", all[name])
	quit()
