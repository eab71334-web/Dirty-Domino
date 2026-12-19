extends Node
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
	cam.fov = 38
	cam.global_position = q.to_global(Vector3(0.5, 1.7, 1.6))
	cam.look_at(q.to_global(Vector3(0.0, 1.35, 0.2)), Vector3.UP)
	cam.current = true
	var kinds := ["laugh", "groan", "nod"]
	for k in kinds:
		q.react(k, 2.0)
		await get_tree().create_timer(0.5).timeout
		await _snap("react_%s_a" % k)
		await get_tree().create_timer(0.25).timeout
		await _snap("react_%s_b" % k)
		await get_tree().create_timer(1.5).timeout
	get_tree().quit()
