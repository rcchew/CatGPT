extends CanvasLayer

signal spawn_requested(prompt: String)

@onready var prompt_edit: LineEdit = %PromptEntry
@onready var panel: Panel = $Panel

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()
	
	# Connect signals
	prompt_edit.text_submitted.connect(_on_text_submitted)


func _input(event: InputEvent) -> void:
	if not visible:
		return
	
	if event.is_action_pressed("ui_cancel"):  # Escape key
		_cancel()
		get_viewport().set_input_as_handled()


# Called when Enter is pressed in the LineEdit
func _on_text_submitted(text: String) -> void:
	var clean_text = text.strip_edges()
	
	if clean_text.length() > 0:
		# Valid prompt → spawn
		spawn_requested.emit(clean_text)
		hide()
		get_tree().paused = false
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		# Empty prompt → cancel
		_cancel()


func show_prompt() -> void:
	show()
	prompt_edit.grab_focus()
	prompt_edit.select_all()        # Select all so user can type immediately
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _cancel() -> void:
	hide()
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	prompt_edit.clear()
