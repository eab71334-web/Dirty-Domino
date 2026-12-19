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
	cam.current = true
	# [eye, target, fov]
	var shots := [
		[Vector3(0.3, 1.7, 0.6), Vector3(1.0, 2.2, -3.0), 55.0],
		[Vector3(0.2, 1.8, -0.4), Vector3(2.3, 1.7, -2.6), 50.0],
		[Vector3(-0.6, 1.7, -0.4), Vector3(-2.3, 1.7, -0.3), 45.0],
		[Vector3(-0.5, 1.6, -1.4), Vector3(-2.3, 1.6, -2.6), 45.0],
		[Vector3(0.9, 1.6, 0.0), Vector3(0.0, 1.9, -3.3), 45.0],
	]
	var n := 0
	for s in shots:
		cam.global_position = s[0]
		cam.look_at(s[1], Vector3.UP)
		cam.fov = s[2]
		await get_tree().create_timer(0.4).timeout
		await _snap("room_%d" % n)
		n += 1
	get_tree().quit()
