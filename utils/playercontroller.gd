extends CharacterBody3D

const SPEED = 5.0
const JUMP_VELOCITY = 4.5
@export var push_force: float = 8.0

@onready var gemini: Node = %Gemini
@onready var loading: Label = %LoadingLabel
@onready var builder: AIObjectBuilder = %ObjectBuilder

# Mouse sensitivity
@export var mouse_sensitivity: float = Settings.mouse_sensitivity

@onready var camera: Camera3D = $Camera3D
@onready var arm_container: Node3D = %Arm 
@onready var start_platform: StaticBody3D = %StartPlatform

var settings_menu_instance: Control = null
var pause_menu_instance: Control = null
var pause_menu_scene = preload("res://scenes/pause_menu.tscn")
var closed_menu_cooldown: int = 15
var closed_menu_ticks: int = 0

@onready var prompt_ui_scene = preload("res://scenes/prompt_input.tscn")
var prompt_ui: CanvasLayer = null
@onready var water_overlay: TextureRect = %WaterOverlay

var rotation_x: float = 0.0

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	apply_settings()
	
	Settings.settings_changed.connect(apply_settings)
	
	# Make player less likely to get stuck on objects
	floor_stop_on_slope = false
	floor_block_on_wall = false
	floor_max_angle = deg_to_rad(55)
	
	prompt_ui = prompt_ui_scene.instantiate()
	add_child(prompt_ui)
	prompt_ui.spawn_requested.connect(_on_spawn_requested)
	
	start_platform.position.x = position.x
	start_platform.position.z = position.z
		
func apply_settings() -> void:
	if camera:
		camera.fov = Settings.fov
	mouse_sensitivity = Settings.mouse_sensitivity

func _process(delta) -> void:
	if closed_menu_ticks > 0 and not get_tree().paused:
		closed_menu_ticks -= 1

	var camera_y = position.y + 1
	if camera_y > 0:
		water_overlay.visible = false
		return
		
	water_overlay.visible = true
	var t = clamp(-camera_y
	 * 0.01, 0.5, 0.5)
	print(t)
	water_overlay.modulate.a = t
		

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
	for i in get_slide_collision_count():
		var collision: KinematicCollision3D = get_slide_collision(i)
		if collision.get_collider() is RigidBody3D:
			var rb: RigidBody3D = collision.get_collider()
			rb.apply_central_impulse(-collision.get_normal() * push_force)
	
	if position.y < -10:
		position.y = 10
		velocity.y = -1.0


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		# Horizontal look - rotate the whole body
		rotate_y(deg_to_rad(-event.relative.x * mouse_sensitivity))
		
		# Vertical look - only rotate the camera
		rotation_x -= event.relative.y * mouse_sensitivity
		rotation_x = clamp(rotation_x, -90, 90)
		camera.rotation_degrees.x = rotation_x
		
		# IMPORTANT: Make arms follow camera's vertical rotation
		#if arm_container:
			#arm_container.rotation_degrees.x = rotation_x   # or camera.rotation_degrees.x

	# Handle Escape key
	if event.is_action_pressed("ui_cancel"):
		if loading.visible:
			return
			
		if closed_menu_ticks > 0:
			return
			
		toggle_pause_menu()
	
	# THE LLM API CALL MAGIC
	if event.is_action_pressed("ui_focus_prev"): # Shift + TABif prompt_ui.visible:
		if prompt_ui.visible:
			prompt_ui._cancel()
		else:
			prompt_ui.show_prompt()
		
		get_viewport().set_input_as_handled()
		return

func _on_spawn_requested(prompt: String) -> void:
	print("Spawning object with prompt: ", prompt)
	
	loading.start()
	
	var resp: Dictionary = await gemini.retrieve_from_llm(prompt)
	
	loading.stop()
	
	if not resp["success"]:
		print("Model did not return")
		return
	
	print(resp["data"])
	build_node_from_json_string(resp["data"])
	
func build_node_from_json_string(json_string: String) -> void:
	var json = JSON.new()
	var error = json.parse(json_string)
	
	if error != OK:
		push_error("JSON Parse Error: " + json.get_error_message())
		return
	
	var data: Dictionary = json.data
	
	var new_object: Node = builder.build_from_dict(data)
	if not new_object:
		push_error("Failed to build object from AI data")
		return
	
	if not new_object is Node3D:
		push_error("Generated object is not a Node3D")
		return
	
	# === Improved Positioning + Visibility Fixes ===
	var spawn_distance := 6.7
	var forward_dir := -global_transform.basis.z.normalized()
	
	new_object.global_position = global_position + forward_dir * spawn_distance
	new_object.global_position.y += 12   # Higher spawn to avoid ground
	
	# Match player's horizontal rotation
	new_object.rotation.y = rotation.y
	
	# CRITICAL: Force a visible scale if it's too small
	if new_object.scale.length() < 0.1:
		new_object.scale = Vector3.ONE * 1.0
	
	# Add to scene
	get_tree().current_scene.add_child(new_object)
	new_object.position.x = position.x
	new_object.position.z = position.z
	new_object.position.y = position.y + 20
	new_object.gravity_scale = 3.0
	
	print("AI Object spawned: ", new_object.name, " at ", new_object.global_position)
	
	# Extra debug: Print all MeshInstance3D children
	_debug_print_meshes(new_object)
	apply_outline_to_object(new_object)

func apply_outline_to_object(root_node: Node3D) -> void:
	if not root_node:
		return
	
	# Recursively apply to all MeshInstance3D in the hierarchy
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(root_node, meshes)
	
	for mesh_instance in meshes:
		if mesh_instance.material_override == null:
			# Create a new material if none exists
			var mat = StandardMaterial3D.new()
			mesh_instance.material_override = mat
		
		var base_mat = mesh_instance.material_override as BaseMaterial3D
		
		# Create the outline as Next Pass (this is the cleanest way)
		var outline_mat = ShaderMaterial.new()
		outline_mat.shader = preload("res://shaders/outline_xray.gdshader")
		
		# Optional: make outline color unique per object (e.g. based on type)
		# outline_mat.set_shader_parameter("outline_color", Color(0.0, 1.0, 1.0, 0.9))
		
		base_mat.next_pass = outline_mat
		
func _collect_meshes(node: Node, meshes: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		meshes.append(node)
	for child in node.get_children():
		_collect_meshes(child, meshes)
		
func _debug_print_meshes(node: Node, depth: int = 0) -> void:
	var indent := "  ".repeat(depth)
	if node is MeshInstance3D:
		print(indent + "→ MeshInstance3D: " + node.name)
		if node.mesh:
			print(indent + "   Mesh: " + node.mesh.get_class())
			print(indent + "   Scale: " + str(node.scale))
		else:
			print(indent + "   No mesh assigned!")
		if node.material_override:
			print(indent + "   Material: Yes")
		else:
			print(indent + "   Material: None")
	
	for child in node.get_children():
		_debug_print_meshes(child, depth + 1)
		
func toggle_pause_menu() -> void:
	if pause_menu_instance:
		resume_game()
	else:
		pause_game()


func pause_game() -> void:
	if pause_menu_instance:
		return
	
	pause_menu_instance = pause_menu_scene.instantiate()
	get_tree().root.add_child(pause_menu_instance)
	
	pause_menu_instance.resume_requested.connect(resume_game)
	
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	
	
func resume_game() -> void:
	if pause_menu_instance:
		pause_menu_instance.queue_free()
		pause_menu_instance = null
		
	closed_menu_ticks = closed_menu_cooldown
	
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
