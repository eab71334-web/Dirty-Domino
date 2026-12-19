extends Node
## Seated player from the front with the lean off / on, to check the torso and shoulders.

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
	var q: Node3D = main.cafe.players[1]
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 45
	cam.global_position = q.to_global(Vector3(0.9, 1.5, 1.7))
	cam.look_at(q.to_global(Vector3(0.0, 1.1, 0.2)), Vector3.UP)
	cam.current = true
	var cases := [[0.0, 0.0], [1.0, 0.0], [1.0, 0.2], [1.0, -0.2]]
	for i in cases.size():
		q._lean_to = cases[i][0]
		q._lean = cases[i][0]
		q._lean_yaw = cases[i][1]
		await get_tree().create_timer(0.4).timeout
		await _snap("lean_%d" % i)
	get_tree().quit()
