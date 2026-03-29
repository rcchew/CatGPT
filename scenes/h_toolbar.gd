extends HBoxContainer

const ITEM_SLOT_SCENE: PackedScene = preload("res://scenes/item_slot.tscn")

var tools: Array[ItemData] = []
var selected_index: int = 0

# Export as NodePath (you assign the player in the editor)
@export var player_path: NodePath = NodePath()

# We'll store the actual player reference here
var player: CharacterBody3D = null

# Safe reference to FishingManager
var fishing_manager: Node = null

func _ready() -> void:
	for child in get_children():
		child.queue_free()
	
	fishing_manager = get_node_or_null("/root/FishingManager")
	if not fishing_manager:
		push_warning("FishingManager autoload not found!")
	
	# Get the actual player node once
	if not player_path.is_empty():
		player = get_node_or_null(player_path) as CharacterBody3D
		if not player:
			push_warning("Player not found at path: " + str(player_path))
	
	# Add fishing rod
	var fishing_rod = preload("res://resources/fishing_rod.tres") as ItemData
	if fishing_rod:
		tools.append(fishing_rod)
	
	refresh_hotbar()

func refresh_hotbar() -> void:
	for child in get_children():
		child.queue_free()
	
	for i in tools.size():
		var slot = ITEM_SLOT_SCENE.instantiate()
		add_child(slot)
		
		await get_tree().process_frame
		
		if slot.has_method("set_item"):
			slot.set_item(tools[i])
		
		if slot.has_method("set_selected"):
			slot.set_selected(i == selected_index)

# Use item logic
func _input(event: InputEvent) -> void:
	if tools.is_empty():
		return
	
	if Input.is_action_just_pressed("use_item"):
		var current_tool = tools[selected_index]
		if current_tool.tool_type == "FishingRod" and fishing_manager and player:
			fishing_manager.try_start_fishing(player)   # Pass the actual Node3D, not get_node()
