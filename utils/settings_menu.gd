extends Control

signal back_requested

@onready var sensitivity_slider: HSlider = %MSSlider     # Give unique names
@onready var fov_slider: HSlider = %FOVSlider

@onready var sensitivity_value: Label = %MSValue     # Give unique names
@onready var fov_value: Label = %FOVValue

@onready var resolution_option: OptionButton = %ResolutionOption
@onready var apply_resolution_button: Button = %ApplyResolutionButton

@onready var back_button: Button = %BackButton

var resolutions: Dictionary = {
	"1920x1080": Vector2i(1920, 1080),
	"1600x900":  Vector2i(1600, 900),
	"1366x768":  Vector2i(1366, 768),
	"1280x720":  Vector2i(1280, 720),
	"1024x600":  Vector2i(1024, 600)
}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	populate_resolution_options()
	
	# Initialize sliders with current values
	sensitivity_slider.value = Settings.mouse_sensitivity
	fov_slider.value = Settings.fov
	sensitivity_value.text = str(Settings.mouse_sensitivity)
	fov_value.text = str(Settings.fov)
	
	_select_current_resolution()
	
	# Connect signals
	sensitivity_slider.value_changed.connect(_on_sensitivity_changed)
	fov_slider.value_changed.connect(_on_fov_changed)
	back_button.pressed.connect(_on_back_button_pressed)
	resolution_option.item_selected.connect(_on_resolution_selected)
	apply_resolution_button.pressed.connect(Settings.apply_resolution)
	
func populate_resolution_options() -> void:
	resolution_option.clear()
	for res_name in resolutions.keys():
		resolution_option.add_item(res_name)


func _select_current_resolution() -> void:
	var current = Settings.resolution
	for i in resolution_option.item_count:
		var res_text = resolution_option.get_item_text(i)
		if resolutions[res_text] == current:
			resolution_option.select(i)
			return

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		emit_signal("back_requested")
		
func _on_resolution_selected(index: int) -> void:
	var selected_text = resolution_option.get_item_text(index)
	Settings.resolution = resolutions[selected_text]
	Settings.save_settings()   # This will call apply_resolution()
	
func _on_sensitivity_changed(value: float) -> void:
	Settings.mouse_sensitivity = value
	Settings.save_settings()
	
	sensitivity_value.text = str(value)

func _on_fov_changed(value: float) -> void:
	Settings.fov = value
	Settings.save_settings()   # This will also emit settings_changed → player updates FOV instantly

	fov_value.text = str(value)

func _on_back_button_pressed() -> void:
	emit_signal("back_requested")
