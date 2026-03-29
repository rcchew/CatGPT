extends Label

var running := false

func start():
	running = true
	visible = true
	animate()

func stop():
	running = false
	visible = false


func animate() -> void:
	while running:
		text = "·  "
		await get_tree().create_timer(0.3).timeout
		
		if not running: break
		text = "·· "
		await get_tree().create_timer(0.3).timeout
		
		if not running: break
		text = "···"
		await get_tree().create_timer(0.3).timeout
