class_name Inventory
extends Resource

@export var slots: Array[SlotData] = []
@export var hotbar_size: int = 9

signal inventory_updated

func _init(size: int = 27):  # Typical: 27 main + 9 hotbar, but you can link them
	slots.resize(size)
	for i in slots.size():
		slots[i] = SlotData.new()

func add_item(item: ItemData, amount: int = 1) -> bool:
	# Logic to stack or find empty slot (similar to Minecraft)
	for slot in slots:
		if slot.item == item and slot.amount < item.max_stack:
			slot.amount += amount
			inventory_updated.emit()
			return true
	# Find empty slot...
	for slot in slots:
		if slot.item == null:
			slot.item = item
			slot.amount = amount
			inventory_updated.emit()
			return true
	return false  # Inventory full
