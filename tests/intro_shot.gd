extends Node
## Screenshots of the entrance cinematic, one every 1.6 s.

func _ready() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	for i in 14:
		await get_tree().create_timer(1.6).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://intro_%02d.png" % i)
		if main.intro_done and i > 6:
			break
	get_tree().quit()
