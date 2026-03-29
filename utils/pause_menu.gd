extends Control
class_name PauseMenu

signal resume_requested

@onready var resume_button: Button = %ResumeButton
@onready var settings_button: Button = %SettingsButton
@onready var quit_button: Button = %QuitButton

var settings_scene = preload("res://scenes/settings_menu.tscn")
var settings_instance: Control = null

func _ready() -> void:
	# Make sure the pause menu still processes input even when the game is paused
	process_mode = Node.PROCESS_MODE_ALWAYS
	
	resume_button.pressed.connect(_on_resume_button_pressed)
	settings_button.pressed.connect(_on_settings_button_pressed)
	quit_button.pressed.connect(_on_quit_button_pressed)
	
func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		emit_signal("resume_requested")
func _on_resume_button_pressed() -> void:
	emit_signal("resume_requested")

func _on_settings_button_pressed() -> void:
	if settings_instance: return

	# Hide pause menu while settings is open
	visible = false

	# Instantiate and add settings menu
	settings_instance = settings_scene.instantiate()
	get_tree().root.add_child(settings_instance)

	# Connect back button from settings (if it has a signal)
	if settings_instance.has_signal("back_requested"):
		settings_instance.back_requested.connect(_on_settings_closed)


func _on_settings_closed() -> void:
	if settings_instance:
		settings_instance.queue_free()
		settings_instance = null

	visible = true
	
func _on_quit_button_pressed() -> void:
	get_tree().quit()
