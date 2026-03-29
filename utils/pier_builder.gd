extends Node3D
class_name FlatGroundPlacer

@export var chunk_manager: ChunkManager
@export var player: CharacterBody3D

@export_category("Generation Settings")
@export var num_piers: int = 10
@export var search_attempts: int = 800
@export var search_radius: float = 400.0
@export var max_height_deviation: float = 0.35
@export var min_distance_between_piers: float = 18.0
@export var shore_offset: float = 40.0

@export_category("Pier Scene")
@export var pier_scene: PackedScene = preload("res://assets/pier.tscn")
@export var rotational_offset: float = 0.0          # Degrees - fix model orientation
@export var pier_scale: Vector3 = Vector3(4.0, 4.0, 4.0)

var placed_positions: Array[Vector3] = []

func _ready() -> void:
	if not chunk_manager:
		push_error("FlatGroundPlacer: chunk_manager not assigned!")
		return
	if not pier_scene:
		push_error("FlatGroundPlacer: pier_scene is not assigned!")
		return
	
	await get_tree().create_timer(1.0).timeout
	_generate_piers()


func _generate_piers() -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	
	print("FlatGroundPlacer: Generating ", num_piers, " piers...")
	
	for i in num_piers:
		var found := false
		for attempt in search_attempts:
			var angle := rng.randf_range(0.0, TAU)
			var distance := rng.randf_range(0.0, search_radius)
			
			var x := cos(angle) * distance
			var z := sin(angle) * distance
			
			var height := chunk_manager.get_terrain_height(x, z)
			if abs(height) > max_height_deviation:
				continue
			
			var slope := chunk_manager.get_slope_at(x, z)
			if slope > 0.28:
				continue
			
			# Check distance to other piers
			var too_close := false
			for pos in placed_positions:
				if pos.distance_to(Vector3(x, height, z)) < min_distance_between_piers:
					too_close = true
					break
			if too_close:
				continue
			
			_place_pier(Vector3(x, height, z), rng)
			placed_positions.append(Vector3(x, height, z))
			found = true
			break
		
		if not found:
			print("Could not find suitable spot for pier ", i+1)


func _place_pier(world_pos: Vector3, rng: RandomNumberGenerator) -> void:
	var pier_instance: Node3D = pier_scene.instantiate()
	
	# === Downslope + Random Rotation ===
	var grad_x := 0.0
	var grad_z := 0.0
	var step := 1.8
	
	grad_x = (chunk_manager.get_terrain_height(world_pos.x + step, world_pos.z) - 
			  chunk_manager.get_terrain_height(world_pos.x - step, world_pos.z)) / (2.0 * step)
	grad_z = (chunk_manager.get_terrain_height(world_pos.x, world_pos.z + step) - 
			  chunk_manager.get_terrain_height(world_pos.x, world_pos.z - step)) / (2.0 * step)
	
	var downslope_dir := Vector2(grad_x, grad_z).normalized()
	var slope_strength := Vector2(grad_x, grad_z).length()
	
	var random_yaw := rng.randf_range(-25.0, 25.0) + rotational_offset
	var basis := Basis.from_euler(Vector3(0, deg_to_rad(random_yaw), 0))
	
	if downslope_dir.length() > 0.05:
		var tilt_angle = clamp(slope_strength * 14.0, 0.0, 22.0) * deg_to_rad(1.0)
		var tilt_basis := Basis.from_euler(Vector3(
			-downslope_dir.y * tilt_angle,
			0.0,
			downslope_dir.x * tilt_angle
		))
		basis = basis * tilt_basis
	
	# Position
	pier_instance.global_position = world_pos - Vector3(downslope_dir.x, 0, downslope_dir.y) * shore_offset
	
	pier_instance.basis = basis
	pier_instance.scale = pier_scale
	
	get_tree().current_scene.add_child(pier_instance)
	
	print("Pier placed at ", world_pos)


func regenerate() -> void:
	for child in get_children():
		if child.name.begins_with("Pier_") or child is StaticBody3D:
			child.queue_free()
	placed_positions.clear()
	_generate_piers()
