# FishingManager.gd (Autoload)
extends Node

var is_fishing: bool = false
var current_player: CharacterBody3D = null
var bobber: Node3D = null
var fishing_line: MeshInstance3D = null   # or use ImmediateMesh / LineMesh for dynamic line

@export var bobber_scene: PackedScene
@export var max_cast_distance: float = 25.0

var fish_timer: Timer

func _ready() -> void:
	fish_timer = Timer.new()
	fish_timer.one_shot = true
	fish_timer.timeout.connect(_on_fish_bite)
	add_child(fish_timer)

func try_start_fishing(player: CharacterBody3D) -> void:
	if not player:
		return
	current_player = player
	
	current_player = player
	if not current_player:
		return
	
	# Get cast direction from camera (common in 3D)
	var camera = current_player.get_viewport().get_camera_3d()
	if not camera:
		return
	
	var from = camera.global_position
	var dir = -camera.global_transform.basis.z  # Forward direction
	
	# Raycast to find where to cast (or simple distance)
	var space_state = current_player.get_world_3d().direct_space_state
	var query = PhysicsRayQueryParameters3D.create(from, from + dir * max_cast_distance)
	var result = space_state.intersect_ray(query)
	
	var cast_pos: Vector3
	if result:
		cast_pos = result.position
	else:
		cast_pos = from + dir * max_cast_distance
	
	# Simple water check (improve later with collision layer or custom data)
	if not is_water(cast_pos):
		print("Cannot fish here - no water!")
		return
	
	is_fishing = true
	
	# Spawn bobber
	if bobber_scene:
		bobber = bobber_scene.instantiate()
		get_tree().current_scene.add_child(bobber)
		bobber.global_position = cast_pos + Vector3(0, 0.5, 0)  # slight height
		bobber.start_bobbing()
	
	# TODO: Create fishing line (see tips below)
	
	fish_timer.wait_time = 3.0 + randf() * 5.0
	fish_timer.start()

func _on_fish_bite() -> void:
	if not is_fishing:
		return
	print("Fish is biting! (Add minigame here)")
	# For now, auto catch after delay
	await get_tree().create_timer(1.2).timeout
	catch_fish()

func catch_fish() -> void:
	print("You caught a fish!")
	# Add to inventory here, e.g.:
	# InventoryManager.add_item(preload("res://resources/fish.tres"), 1)
	reel_in()

func reel_in() -> void:
	is_fishing = false
	if bobber:
		bobber.queue_free()
		bobber = null
	if fishing_line:
		fishing_line.queue_free()
		fishing_line = null
	fish_timer.stop()

func is_water(pos: Vector3) -> bool:
	# Replace with real check (e.g. raycast down + check if hits water collider, or TileMap3D / custom layer)
	return true  # placeholder for testing

# Optional: Call this every frame from player if you want
func _process(delta: float) -> void:
	if is_fishing and current_player and bobber:
		# Update fishing line position here
		pass
