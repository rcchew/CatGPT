extends Button


var pause_menu_scene = preload("res://pause_menu.tscn")  # Change path if needed
var pause_menu_instance: Control = null

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	pass # Replace with function body.


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass

func _on_button_pressed() -> void:
	if pause_menu_instance:
		pause_menu_instance.queue_free()
		pause_menu_instance = null
	
	# Unpause the game
	get_tree().paused = false
	
	# Capture mouse again
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
