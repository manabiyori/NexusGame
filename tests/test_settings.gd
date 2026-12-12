extends TestCase

const PATH := "user://test_settings.cfg"

func after_each() -> void:
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))

func test_quality_defaults_to_auto_then_persists() -> void:
	assert_eq(Settings.load_quality(PATH, "Intel(R) HD Graphics 620"), Quality.Level.LOW)
	Settings.save_quality(PATH, Quality.Level.HIGH)
	assert_eq(Settings.load_quality(PATH, "Intel(R) HD Graphics 620"), Quality.Level.HIGH)
