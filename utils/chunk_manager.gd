extends Node3D
class_name ChunkManager

# ========================= CONFIG =========================
@export var chunk_size: float = 64.0
@export var load_radius: int = 5
@export var max_chunks: int = 40

@export var grass_per_chunk: int = 5000
@export var min_grass_per_chunk: int = 800

@export var grass_mesh: Mesh
@export var height_noise: NoiseTexture2D

@export var player: CharacterBody3D

# Tilt settings
@export_group("Grass Tilt Randomness")
@export var tilt_enabled: bool = true
@export var max_tilt_angle: float = 25.0
@export var tilt_randomness: float = 0.7

# Water & slope settings
@export var water_level: float = 0.0
@export var max_grass_slope: float = 1.0
@export var water_material: ShaderMaterial

var water: MeshInstance3D

var loaded_chunks: Dictionary = {}      # Vector2i -> Node3D
var pending_tasks: Dictionary = {}      # Vector2i -> task_id

var update_timer: float = 0.0

# Noise cache
var _noise_image: Image = null
var _noise_width: int = 0
var _noise_height: int = 0

func _ready() -> void:
	_create_water_plane()
	_load_noise_image()

func _load_noise_image() -> void:
	if not height_noise:
		return
	_noise_image = height_noise.get_image()
	if _noise_image:
		_noise_width = _noise_image.get_width()
		_noise_height = _noise_image.get_height()
	else:
		await height_noise.changed
		_noise_image = height_noise.get_image()
		if _noise_image:
			_noise_width = _noise_image.get_width()
			_noise_height = _noise_image.get_height()

func _physics_process(delta: float) -> void:
	update_timer += delta
	if update_timer >= 0.5:
		update_timer = 0.0
		_update_visible_chunks()

func _update_visible_chunks() -> void:
	if not player or not grass_mesh:
		return
	
	var player_chunk_x := int(floor(player.global_position.x / chunk_size))
	var player_chunk_z := int(floor(player.global_position.z / chunk_size))
	
	var new_active := {}
	var chunk_list: Array[Dictionary] = []
	
	for dx in range(-load_radius, load_radius + 1):
		for dz in range(-load_radius, load_radius + 1):
			var cx := player_chunk_x + dx
			var cz := player_chunk_z + dz
			var key := Vector2i(cx, cz)
			var dist := Vector2(dx, dz).length()
			
			new_active[key] = true
			
			if key in loaded_chunks or key in pending_tasks:
				continue
			
			chunk_list.append({
				"key": key,
				"dist": dist,
				"grass_count": _get_grass_count_for_distance(dist)
			})
	
	# Prioritize closest chunks first
	chunk_list.sort_custom(func(a, b): return a.dist < b.dist)
	
	for entry in chunk_list:
		var key: Vector2i = entry.key
		var grass_count: int = entry.grass_count
		
		var task_id := WorkerThreadPool.add_task(_thread_create_chunk.bind(key, grass_count))
		pending_tasks[key] = task_id
	
	# Cleanup old chunks
	for key in loaded_chunks.keys():
		if key not in new_active:
			loaded_chunks[key].queue_free()
			loaded_chunks.erase(key)
	
	_check_completed_chunks()

func _check_completed_chunks() -> void:
	var finished := []
	for key in pending_tasks.keys():
		var task_id: int = pending_tasks[key]
		if WorkerThreadPool.is_task_completed(task_id):
			WorkerThreadPool.wait_for_task_completion(task_id)
			finished.append(key)
	
	for key in finished:
		pending_tasks.erase(key)

# ====================== BACKGROUND TASK ======================
func _thread_create_chunk(key: Vector2i, grass_count: int) -> void:
	var chunk_x := key.x
	var chunk_z := key.y
	var world_pos := Vector3(chunk_x * chunk_size, 0, chunk_z * chunk_size)
	
	var terrain_mesh := _create_terrain_mesh(world_pos)
	var collision_mesh := _create_collision_mesh(world_pos)
	var grass_transforms := _generate_grass_transforms(world_pos, grass_count)
	
	call_deferred("_create_chunk_on_main", key, world_pos, terrain_mesh, collision_mesh, grass_transforms)

# ====================== MAIN THREAD CHUNK CREATION ======================
func _create_chunk_on_main(key: Vector2i, world_pos: Vector3, terrain_mesh: ArrayMesh, collision_mesh: ArrayMesh, grass_transforms: Array[Transform3D]) -> void:
	var chunk := Node3D.new()
	chunk.name = "Chunk_%d_%d" % [key.x, key.y]
	chunk.position = world_pos
	
	# Terrain visual
	var terrain := MeshInstance3D.new()
	terrain.name = "Terrain"
	terrain.mesh = terrain_mesh
	var terrain_mat := StandardMaterial3D.new()
	terrain_mat.albedo_color = Color(0.18, 0.50, 0.16)
	terrain_mat.roughness = 0.9
	terrain.material_override = terrain_mat
	terrain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	chunk.add_child(terrain)
	
	# Collision
	var static_body := StaticBody3D.new()
	static_body.name = "TerrainBody"
	chunk.add_child(static_body)
	
	var collision_shape := CollisionShape3D.new()
	collision_shape.name = "TerrainCollision"
	collision_shape.shape = collision_mesh.create_trimesh_shape()
	static_body.add_child(collision_shape)
	
	# Grass
	var grass_mm := MultiMeshInstance3D.new()
	grass_mm.name = "Grass"
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = grass_mesh
	mm.instance_count = grass_transforms.size()
	for i in grass_transforms.size():
		mm.set_instance_transform(i, grass_transforms[i])
	
	grass_mm.multimesh = mm
	grass_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	chunk.add_child(grass_mm)
	
	add_child(chunk)
	loaded_chunks[key] = chunk
	
	if key in pending_tasks:
		pending_tasks.erase(key)

# ====================== CLEAN SHUTDOWN ======================
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_PREDELETE:
		_wait_for_all_tasks()

func _wait_for_all_tasks() -> void:
	print("ChunkManager: Waiting for pending chunk tasks before quit...")
	for key in pending_tasks.keys():
		var task_id: int = pending_tasks[key]
		if WorkerThreadPool.is_task_completed(task_id):
			WorkerThreadPool.wait_for_task_completion(task_id)
		else:
			# Force wait even if still running (blocks briefly but prevents freeze/hang)
			WorkerThreadPool.wait_for_task_completion(task_id)
	pending_tasks.clear()
	print("ChunkManager: All tasks cleaned up.")
# ====================== HELPERS ======================
func _get_grass_count_for_distance(dist_from_player: float) -> int:
	if dist_from_player <= 1.0:
		return grass_per_chunk
	
	var t := (dist_from_player - 1.0) / (load_radius - 1.0)
	t = clamp(t, 0.0, 1.0)
	return int(lerp(float(grass_per_chunk), float(min_grass_per_chunk), t * t * t))

func _create_terrain_mesh(world_pos: Vector3) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	
	var resolution := 12
	var step := chunk_size / float(resolution)
	
	for z in resolution + 1:
		for x in resolution + 1:
			var local_x := x * step - chunk_size * 0.5
			var local_z := z * step - chunk_size * 0.5
			var world_x := world_pos.x + local_x
			var world_z := world_pos.z + local_z
			
			var height := _get_terrain_height(world_x, world_z)
			var local_y := height - world_pos.y
			
			vertices.append(Vector3(local_x, local_y, local_z))
			uvs.append(Vector2(float(x) / resolution, float(z) / resolution))
	
	for z in resolution:
		for x in resolution:
			var i0 := z * (resolution + 1) + x
			var i1 := i0 + 1
			var i2 := i0 + (resolution + 1)
			var i3 := i2 + 1
			indices.append(i0); indices.append(i1); indices.append(i2)
			indices.append(i1); indices.append(i3); indices.append(i2)
	
	for i in vertices.size():
		normals.append(Vector3.UP)
	
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

func _create_collision_mesh(world_pos: Vector3) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	
	var vertices := PackedVector3Array()
	var indices := PackedInt32Array()
	
	var resolution := 8
	var step := chunk_size / float(resolution)
	
	for z in resolution + 1:
		for x in resolution + 1:
			var local_x := x * step - chunk_size * 0.5
			var local_z := z * step - chunk_size * 0.5
			var world_x := world_pos.x + local_x
			var world_z := world_pos.z + local_z
			
			var height := _get_terrain_height(world_x, world_z)
			var local_y := height - world_pos.y
			
			vertices.append(Vector3(local_x, local_y, local_z))
	
	for z in resolution:
		for x in resolution:
			var i0 := z * (resolution + 1) + x
			var i1 := i0 + 1
			var i2 := i0 + (resolution + 1)
			var i3 := i2 + 1
			indices.append(i0); indices.append(i1); indices.append(i2)
			indices.append(i1); indices.append(i3); indices.append(i2)
	
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_INDEX] = indices
	
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

func _generate_grass_transforms(world_pos: Vector3, grass_count: int) -> Array[Transform3D]:
	var transforms: Array[Transform3D] = []
	
	for i in grass_count:
		var local_x := randf_range(-chunk_size/2, chunk_size/2)
		var local_z := randf_range(-chunk_size/2, chunk_size/2)
		
		var world_x := world_pos.x + local_x
		var world_z := world_pos.z + local_z
		
		var height := _get_terrain_height(world_x, world_z)
		var slope := _get_slope_at(world_x, world_z)
		
		if height < water_level or slope > max_grass_slope:
			continue
		
		var pos := Vector3(local_x, height - world_pos.y - 0.02, local_z)
		
		var yaw := randf_range(0.0, TAU)
		var final_basis := Basis.from_euler(Vector3(0, yaw, 0))
		
		if tilt_enabled:
			var tilt_dir := Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)).normalized()
			var bias_dir := Vector2(0.2, 0.1).normalized()
			var mixed_dir := tilt_dir.lerp(bias_dir, 1.0 - tilt_randomness).normalized()
			
			var tilt_angle := randf_range(0.0, max_tilt_angle) * deg_to_rad(1.0)
			var tilt_basis := Basis.from_euler(Vector3(
				mixed_dir.y * tilt_angle,
				0.0,
				-mixed_dir.x * tilt_angle
			))
			final_basis = final_basis * tilt_basis
		
		var scale_factor := randf_range(0.75, 1.45)
		var transform := Transform3D(final_basis, pos)
		transform = transform.scaled_local(Vector3(scale_factor, scale_factor, scale_factor))
		transforms.append(transform)
	
	return transforms

func _get_terrain_height(world_x: float, world_z: float) -> float:
	if not _noise_image or _noise_width == 0:
		var t = 0.85 + sin((world_x - 15) * 0.03) * 2.0 + cos((world_z - 15) * 0.04) * 1.6
		if t < 0:
			t *= 3
		return t
	
	var scale := 0.0005
	var uv_x := fmod(world_x * scale, 1.0)
	var uv_z := fmod(world_z * scale, 1.0)
	if uv_x < 0.0: uv_x += 1.0
	if uv_z < 0.0: uv_z += 1.0
	
	var px := int(uv_x * float(_noise_width)) % _noise_width
	var py := int(uv_z * float(_noise_height)) % _noise_height
	
	var pixel: Color = _noise_image.get_pixel(px, py)
	return lerp(-5.0, 12.0, pixel.r)

func _get_slope_at(world_x: float, world_z: float) -> float:
	var h := _get_terrain_height(world_x, world_z)
	var step := 0.25
	
	var hx := _get_terrain_height(world_x + step, world_z)
	var hz := _get_terrain_height(world_x, world_z + step)
	var h_diag := _get_terrain_height(world_x + step, world_z + step)
	
	var dx = abs(hx - h)
	var dz = abs(hz - h)
	var d_diag = abs(h_diag - h)
	
	return maxf(maxf(dx, dz), d_diag) / step

func _create_water_plane() -> void:
	water = MeshInstance3D.new()
	water.name = "Water"
	var plane_mesh := PlaneMesh.new()
	plane_mesh.size = Vector2(chunk_size * 16, chunk_size * 16)
	water.mesh = plane_mesh
	
	if water_material:
		water.material_override = water_material
		water.sorting_offset = 1.0
	
	water.position.y = water_level - 0.02
	add_child(water)

# Public helpers for other scripts
func get_terrain_height(world_x: float, world_z: float) -> float:
	return _get_terrain_height(world_x, world_z)

func get_slope_at(world_x: float, world_z: float) -> float:
	return _get_slope_at(world_x, world_z)
