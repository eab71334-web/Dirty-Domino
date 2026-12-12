extends Node

func _snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://%s.png" % name)

func _ready() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	main.intro_enabled = false
	add_child(main)
	await get_tree().create_timer(1.5).timeout
	main.game_id += 1
	for c in main.find_children("*", "CanvasLayer", true, false):
		c.visible = false
	main.cam.position = Vector3(0, 1.75, 0.55)
	main.cam.rotation = Vector3(-1.15, 0, 0)
	await get_tree().create_timer(0.4).timeout
	await _snap("felt_top")
	main.cam.position = main.SEAT_POS
	main.cam.rotation = Vector3(-0.52, 0, 0)
	await get_tree().create_timer(0.3).timeout
	await _snap("felt_seat")
	get_tree().quit()
