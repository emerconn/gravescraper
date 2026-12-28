extends RefCounted
# Which version of the game this is: the number in project.godot (`config/version`, which a release raises), and between two releases the short name of the commit
# behind the number (`config/commit`, which build.sh writes into the app), because two such builds may not understand each other. Only the same version plays together.

static func text() -> String:
	var number: String = ProjectSettings.get_setting("application/config/version", "0")
	var commit: String = ProjectSettings.get_setting("application/config/commit", "")
	return number + "+" + commit if commit else number
