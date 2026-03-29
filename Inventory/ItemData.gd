@tool
class_name ItemData
extends Resource

@export var name: String = "Unknown Item"
@export var texture: Texture2D
@export var max_stack: int = 1
@export var is_tool: bool = false
@export_enum("None", "Pickaxe", "Axe", "Shovel", "Sword", "FishingRod") var tool_type: String = "None"

@export var use_cooldown: float = 0.5
