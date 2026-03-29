extends CharacterBody3D

const SPEED = 5.0
const JUMP_VELOCITY = 4.5

# Mouse sensitivity
@export var mouse_sensitivity: float = 0.2

@onready var camera: Camera3D = $Camera3D

# Reference to the pause menu (we'll load it dynamically)
var pause_menu_scene = preload("res://pause_menu.tscn")  # Change path if needed
var pause_menu_instance: Control = null

var rotation_x: float = 0.0

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _process(delta) -> void:
	pass

func _physics_process(delta: float) -> void:
	RenderingServer.global_shader_parameter_set("player_pos", position)
	
	if not is_on_floor():
		velocity += get_gravity() * delta

	if Input.is_action_just_pressed("ui_accept") and is_on_floor():
		velocity.y = JUMP_VELOCITY

	var input_dir := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	var direction := (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()

	if direction:
		velocity.x = direction.x * SPEED
		velocity.z = direction.z * SPEED
	else:
		velocity.x = move_toward(velocity.x, 0, SPEED)
		velocity.z = move_toward(velocity.z, 0, SPEED)

	move_and_slide()


func _input(event: InputEvent) -> void:
	# Mouse looking (only when not paused)
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(deg_to_rad(-event.relative.x * mouse_sensitivity))
		
		rotation_x -= event.relative.y * mouse_sensitivity
		rotation_x = clamp(rotation_x, -90, 90)
		camera.rotation_degrees.x = rotation_x

	# Handle Escape key
	if event.is_action_pressed("ui_cancel"):  # "ui_cancel" is usually Escape
		toggle_pause_menu()


func toggle_pause_menu() -> void:
	if pause_menu_instance:
		# Pause menu is already open → close it
		resume_game()
	else:
		# Open pause menu
		pause_game()


func pause_game() -> void:
	# Instantiate and add the pause menu
	pause_menu_instance = pause_menu_scene.instantiate()
	get_tree().root.add_child(pause_menu_instance)
	
	# Pause the game
	get_tree().paused = true
	
	# Release the mouse so player can click on menu
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func resume_game() -> void:
	if pause_menu_instance:
		pause_menu_instance.queue_free()
		pause_menu_instance = null
	
	# Unpause the game
	get_tree().paused = false
	
	# Capture mouse again
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
