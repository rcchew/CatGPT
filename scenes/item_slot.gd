extends Panel

@onready var icon: TextureRect = $TextureRect
@onready var amount_label: Label = $Label

func _ready() -> void:
	# Force a reasonable minimum size in case it's not set in the scene
	if custom_minimum_size.x < 32:
		custom_minimum_size = Vector2(64, 64)
	
	if icon:
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED

func set_item(item: ItemData) -> void:
	if not icon:
		return
	
	if item and item.texture:
		icon.texture = item.texture
		tooltip_text = item.name
	else:
		icon.texture = null
		tooltip_text = ""
	
	if amount_label:
		amount_label.text = ""

func set_selected(is_selected: bool) -> void:
	modulate = Color(1.4, 1.4, 0.7) if is_selected else Color.WHITE
