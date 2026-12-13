extends Node
func _snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://%s.png" % name)
func _ready() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	main.intro_enabled = false
	add_child(main)
	await get_tree().create_timer(1.0).timeout
	for c in main.find_children("*", "CanvasLayer", true, false):
		c.visible = false
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 70
	var views := [[Vector3(0.5, 1.6, 2.3), Vector3(0, 1.2, -3.2)], [Vector3(-1.6, 1.6, 0.8), Vector3(2.4, 1.3, -0.8)], [Vector3(1.8, 1.7, 1.8), Vector3(-2.4, 1.0, -2.0)], [Vector3(-1.2, 1.5, 0.9), Vector3(2.3, 1.6, 0.3)], [Vector3(1.2, 1.6, 0.8), Vector3(-2.3, 1.5, 0.3)], [Vector3(0.2, 1.5, -0.9), Vector3(-1.0, 0.7, -3.0)], [Vector3(0.0, 1.5, -0.8), Vector3(1.4, 1.1, -2.1)]]
	for i in views.size():
		cam.current = true
		cam.global_position = views[i][0]
		cam.look_at(views[i][1], Vector3.UP)
		await get_tree().create_timer(0.3).timeout
		await _snap("room_%d" % i)
	get_tree().quit()
