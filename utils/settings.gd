extends Node

# Global settings
var mouse_sensitivity: float = 0.1
var fov: float = 90.0
var resolution: Vector2i = Vector2i(1920, 1080)
var window_mode: int = DisplayServer.WINDOW_MODE_WINDOWED

const SETTINGS_FILE = "user://settings.cfg"

signal settings_changed

func _ready() -> void:
	load_settings()


func save_settings() -> void:
	var config = ConfigFile.new()
	config.set_value("controls", "mouse_sensitivity", mouse_sensitivity)
	config.set_value("graphics", "fov", fov)
	config.set_value("graphics", "resolution", resolution)
	config.set_value("graphics", "window_mode", window_mode)
	
	var err = config.save(SETTINGS_FILE)
	if err != OK:
		push_error("Failed to save settings")
	else:
		settings_changed.emit()

func load_settings() -> void:
	var config = ConfigFile.new()
	var err = config.load(SETTINGS_FILE)
	
	if err == OK:
		mouse_sensitivity = config.get_value("controls", "mouse_sensitivity", 0.2)
		fov = config.get_value("graphics", "fov", 75.0)
		resolution = config.get_value("graphics", "resolution", Vector2i(1920, 1080))
		window_mode = config.get_value("graphics", "window_mode", DisplayServer.WINDOW_MODE_WINDOWED)
		
	apply_resolution()
	settings_changed.emit()
	
func apply_resolution() -> void:
	var window = get_window()
	
	# Set window mode (Windowed / Fullscreen)
	DisplayServer.window_set_mode(window_mode)
	
	# Set resolution (only applies properly in Windowed mode)
	if window_mode == DisplayServer.WINDOW_MODE_WINDOWED:
		window.size = resolution
		var screen_size = DisplayServer.screen_get_size()
		window.position = (screen_size - resolution) / 2
