extends Node
## The waiter walks up with the tray in both hands, then sets the saucer and cup down.

func _snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://%s.png" % name)

func _ready() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	main.intro_enabled = false
	add_child(main)
	await get_tree().create_timer(1.0).timeout
	main.game_id += 1
	for c in main.find_children("*", "CanvasLayer", true, false):
		c.visible = false
	var w: Node3D = main.cafe.owner_npc
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 45
	cam.current = true
	main.cafe.serve(1, "coffee")
	var end := Vector3(1.09, 0, -0.6)
	var t := 0.0
	while t < 40.0 and w.model.global_position.distance_to(end) > 1.3:
		await get_tree().create_timer(0.1).timeout
		t += 0.1
	var n := 0
	for i in 16:
		cam.current = true
		cam.global_position = Vector3(1.9, 1.5, -0.1)
		cam.look_at(Vector3(0.95, 1.0, -0.45), Vector3.UP)
		await _snap("serve_%02d" % i)
		await get_tree().create_timer(0.4).timeout
	get_tree().quit()
