extends Node
class_name AIObjectBuilder   # Keep commented until stable

@export var MASS_MULTIPLIER = 8.0
var fallback_mesh := BoxMesh.new()

func _ready() -> void:
	fallback_mesh.size = Vector3(0.5, 0.5, 0.5)


func build_from_dict(data: Dictionary) -> Node:
	if data.is_empty():
		return _create_fallback_rigidbody("EmptyData")
	
	# Force root to be RigidBody3D
	data["node_type"] = "RigidBody3D"
	
	var rigidbody = _create_node(data) as RigidBody3D
	if not rigidbody:
		return _create_fallback_rigidbody(data.get("object_name", "Unknown"))
	
	_apply_properties(rigidbody, data.get("properties", {}))
	
	_build_components(rigidbody, data.get("components", []))
	_build_ai_children(rigidbody, data.get("children", []))
	
	# Auto-calculate mass based on object size (this is the key part)
	_auto_calculate_mass(rigidbody)
	
	return rigidbody

func _auto_calculate_mass(rigidbody: RigidBody3D) -> void:
	if not rigidbody:
		return
	
	var total_volume := 0.0
	
	# Calculate approximate volume from all MeshInstance3D children
	for child in rigidbody.get_children():
		if child is MeshInstance3D and child.mesh:
			var mesh = child.mesh
			# Safe scale - default to Vector3.ONE if scale is null or invalid
			var scale = child.scale if child.scale != null else Vector3.ONE
			
			if mesh is BoxMesh:
				total_volume += mesh.size.x * mesh.size.y * mesh.size.z * scale.x * scale.y * scale.z
			elif mesh is SphereMesh:
				var r = mesh.radius * max(scale.x, scale.y, scale.z)
				total_volume += (4.0 / 3.0) * PI * r * r * r
			elif mesh is CapsuleMesh:
				var r = mesh.radius * scale.x
				var h = mesh.height * scale.y
				total_volume += PI * r * r * h
			else:
				total_volume += scale.x * scale.y * scale.z * 0.8   # fallback
	
	# Light and pushable mass
	var mass = clamp(total_volume * MASS_MULTIPLIER, 0.4, 12.0)
	
	rigidbody.mass = mass
	rigidbody.gravity_scale = 1.0
	rigidbody.linear_damp = 1.8
	rigidbody.angular_damp = 2.5
	
	# Physics material
	var phys_material = PhysicsMaterial.new()
	phys_material.friction = 0.75
	phys_material.bounce = 0.05
	phys_material.rough = true
	rigidbody.physics_material_override = phys_material
	
	print("Spawned: ", rigidbody.name, " | Mass: ", snapped(mass, 0.1))

func _create_node(data: Dictionary) -> Node:
	var node_type = data.get("node_type", "Node3D")
	var node_name = data.get("object_name", "AI_Object")
	
	if ClassDB.class_exists(node_type):
		var node = ClassDB.instantiate(node_type)
		node.name = node_name
		return node
	else:
		var node = Node3D.new()
		node.name = node_name
		return node


# Safe fallback when everything fails
func _create_fallback_object(name: String) -> Node3D:
	var root = CharacterBody3D.new()
	root.name = name + "_Fallback"
	
	var mi = MeshInstance3D.new()
	mi.mesh = fallback_mesh
	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color.WHITE
	mi.material_override = mat
	
	var col = CollisionShape3D.new()
	var box = BoxShape3D.new()
	box.size = Vector3(0.6, 0.6, 0.6)
	col.shape = box
	
	root.add_child(mi)
	root.add_child(col)
	return root

func _create_fallback_rigidbody(name: String) -> RigidBody3D:
	var rb = RigidBody3D.new()
	rb.name = name + "_Fallback"
	rb.mass = 3.0
	rb.linear_damp = 1.5
	rb.angular_damp = 2.0
	
	var phys_mat = PhysicsMaterial.new()
	phys_mat.friction = 0.7
	phys_mat.bounce = 0.1
	rb.physics_material_override = phys_mat
	
	var mi = MeshInstance3D.new()
	mi.mesh = BoxMesh.new()
	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color(0.9, 0.9, 0.9)
	mi.material_override = mat
	
	var col = CollisionShape3D.new()
	var box = BoxShape3D.new()
	box.size = Vector3(0.8, 0.8, 0.8)
	col.shape = box
	
	rb.add_child(mi)
	rb.add_child(col)
	return rb

func _build_components(parent: Node, components: Array) -> void:
	for comp in components:
		if not comp is Dictionary:
			continue
			
		var comp_type = comp.get("type", "")
		if comp_type != "MeshInstance3D":
			continue
			
		var mesh_instance = _create_mesh_instance(comp)
		if mesh_instance:
			_apply_transform_to_node3d(mesh_instance, comp)
			_apply_material(mesh_instance, comp.get("material", {}))
			parent.add_child(mesh_instance)
			
			# AUTO ADD COLLISION - This is the key fix
			_auto_add_collision_for_mesh(parent, mesh_instance)


func _build_ai_children(parent: Node, children: Array) -> void:
	for child_data in children:
		if not child_data is Dictionary:
			continue
			
		var child = _create_node(child_data)
		if not child:
			continue
			
		_apply_properties(child, child_data.get("properties", {}))
		
		var comps = child_data.get("components", [])
		for comp in comps:
			if not comp is Dictionary:
				continue
				
			if child is MeshInstance3D and comp.has("mesh"):
				_set_mesh_on_instance(child, comp.get("mesh"))
				_apply_material(child, comp.get("material", {}))
				_apply_transform_to_node3d(child, comp)
				
				# AUTO ADD COLLISION
				_auto_add_collision_for_mesh(parent, child)   # Note: parent, not child
				
		parent.add_child(child)
		_build_ai_children(child, child_data.get("children", []))


func _set_mesh_on_instance(mi: MeshInstance3D, mesh_value) -> void:
	if mesh_value is String:
		var s = mesh_value.strip_edges().to_lower()
		if s.begins_with("primitive:"):
			var prim = s.split(":")[1]
			match prim:
				"box", "cube":   mi.mesh = BoxMesh.new()
				"sphere":        mi.mesh = SphereMesh.new()
				"cylinder":      mi.mesh = CylinderMesh.new()
				"capsule":       mi.mesh = CapsuleMesh.new()
				_:               mi.mesh = BoxMesh.new()
		else:
			mi.mesh = BoxMesh.new()
	else:
		mi.mesh = BoxMesh.new()


func _apply_material(mi: MeshInstance3D, mat_data) -> void:
	if not mat_data is Dictionary:
		return
	var material = StandardMaterial3D.new()
	if mat_data.has("albedo_color"):
		var c = mat_data.albedo_color
		if c is Array and c.size() >= 3:
			material.albedo_color = Color(c[0], c[1], c[2])
	mi.material_override = material


func _apply_transform_to_node3d(node: Node3D, data: Dictionary) -> void:
	if data.has("position"):
		node.position = _array_to_vector3(data.position)
	if data.has("scale"):
		node.scale = _array_to_vector3(data.scale)
	if data.has("rotation"):
		node.rotation = _array_to_vector3(data.rotation)


func _array_to_vector3(v) -> Vector3:
	if v is Array and v.size() >= 3:
		return Vector3(v[0], v[1], v[2])
	if v is Vector3:
		return v
	return Vector3.ONE   # safer default than Vector3.ZERO

func _apply_properties(node: Node, properties: Dictionary) -> void:
	for key in properties:
		var value = properties[key]
		if value is Array:
			if key in ["position", "scale", "rotation"]:
				value = _array_to_vector3(value)
		if node.has_method("set_" + key):
			node.call("set_" + key, value)
		elif key in node:
			node.set(key, value)


func _create_collision_shape(comp: Dictionary) -> CollisionShape3D:
	var cs = CollisionShape3D.new()
	var shape_data = comp.get("shape", {})
	var capsule = CapsuleShape3D.new()
	capsule.radius = shape_data.get("radius", 0.3)
	capsule.height = shape_data.get("height", 0.8)
	cs.shape = capsule
	return cs


func _create_mesh_instance(comp: Dictionary) -> MeshInstance3D:
	var mi = MeshInstance3D.new()
	if comp.has("mesh"):
		_set_mesh_on_instance(mi, comp.mesh)
	return mi

# Exact fit collision - no extra margin by default
func _auto_add_collision_for_mesh(parent: Node, mesh_instance: MeshInstance3D) -> void:
	if not mesh_instance or not mesh_instance.mesh:
		return
	
	var collision = CollisionShape3D.new()
	collision.name = mesh_instance.name + "_Collision"
	
	# Create collision shape that matches the mesh EXACTLY
	collision.shape = _create_exact_collision_shape(mesh_instance)
	
	# Copy the EXACT transform from the visual mesh
	collision.transform = mesh_instance.transform
	
	parent.add_child(collision)


# Exact matching collision shape
func _create_exact_collision_shape(mesh_instance: MeshInstance3D) -> Shape3D:
	var mesh = mesh_instance.mesh
	var scale = mesh_instance.scale.abs() * 0.5
	
	if mesh is BoxMesh:
		var shape = BoxShape3D.new()
		shape.size = mesh.size * scale
		return shape
		
	elif mesh is SphereMesh:
		var shape = SphereShape3D.new()
		shape.radius = mesh.radius * max(scale.x, scale.y, scale.z)
		return shape
		
	elif mesh is CapsuleMesh:
		var shape = CapsuleShape3D.new()
		shape.radius = mesh.radius * scale.x
		shape.height = mesh.height * scale.y          # Exact height
		return shape
		
	elif mesh is CylinderMesh:
		var shape = CapsuleShape3D.new()   # Godot doesn't have CylinderShape3D, so we approximate
		shape.radius = mesh.bottom_radius * scale.x
		shape.height = mesh.height * scale.y
		return shape
	
	# Fallback for any unknown mesh type
	var shape = BoxShape3D.new()
	shape.size = Vector3(0.5, 0.5, 0.5) * scale
	return shape
	
func _create_collision_shape_from_mesh(mesh_instance: MeshInstance3D) -> Shape3D:
	var mesh = mesh_instance.mesh
	
	if mesh is BoxMesh:
		var shape = BoxShape3D.new()
		shape.size = mesh.size
		return shape
		
	elif mesh is SphereMesh:
		var shape = SphereShape3D.new()
		shape.radius = mesh.radius
		return shape
		
	elif mesh is CapsuleMesh:
		var shape = CapsuleShape3D.new()
		shape.radius = mesh.radius
		shape.height = mesh.height
		return shape
		
	elif mesh is CylinderMesh:
		var shape = CapsuleShape3D.new()  # best approximation
		shape.radius = mesh.bottom_radius
		shape.height = mesh.height
		return shape
	
	# Default fallback
	var shape = BoxShape3D.new()
	shape.size = Vector3(0.5, 0.5, 0.5)
	return shape
