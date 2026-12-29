extends RefCounted
# Which version of the game this is: the number in project.godot (`config/version`, which a release raises), and between two releases the short name of the commit
# behind the number (`config/commit`, which build.sh writes into the app), because two such builds may not understand each other. Only the same version plays together.

static func text() -> String:
	var number: String = ProjectSettings.get_setting("application/config/version", "0")
	var commit: String = ProjectSettings.get_setting("application/config/commit", "")
	return number + "+" + commit if commit else number

# Whether the game has the page with the things to try (trial_page.gd): always for everybody who works on the game, never in an app from a store. build.sh writes `config/trials`
# into every app that isn't built for the stores (upload.sh).
static func tries() -> bool:
	return not OS.has_feature("template") or ProjectSettings.get_setting("application/config/trials", false)
