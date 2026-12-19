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
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 32
	cam.current = true
	var n := 0
	for pi in [1, 2, 3]:
		var q: Node3D = main.cafe.players[pi]
		var sk: Skeleton3D = q.skel
		var p: Vector3 = sk.global_transform * sk.get_bone_global_pose(sk.find_bone("upperarm01.R")).origin
		cam.global_position = p + q.global_transform.basis * Vector3(0.9, 0.2, 1.1)
		cam.look_at(p + Vector3(0, -0.12, 0), Vector3.UP)
		await get_tree().create_timer(0.3).timeout
		await _snap("sleeve_%d" % n)
		n += 1
	get_tree().quit()
