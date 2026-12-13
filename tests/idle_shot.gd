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
	var q: Node3D = main.cafe.owner_npc
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 40
	var states := []
	for i in states.size():
		q._idle_cur = []
		q._idle_i = q.IDLE_ORDER.find(states[i][0])
		q._idle_t = states[i][1]
		q._idle_dur = 99.0
		for k in 8:
			q._idle_t = states[i][1]
			await get_tree().create_timer(0.1).timeout
		cam.current = true
		cam.global_position = q.to_global(Vector3(0.0, 1.45, 1.8))
		cam.look_at(q.to_global(Vector3(0.0, 1.15, 0.0)), Vector3.UP)
		await get_tree().create_timer(0.1).timeout
		await _snap("idle_%d" % i)
	main.cafe.serve(1, "coffee")
	var end := Vector3(1.09, 0, -0.6)
	for i in 8:
		await get_tree().create_timer(0.5).timeout
		cam.current = true
		var wp: Vector3 = q.model.global_position
		var bs: Basis = q.model.global_transform.basis.orthonormalized()
		cam.global_position = wp + bs.x * 2.4 + bs.z * 0.6 + Vector3(0, 1.2, 0)
		cam.look_at(wp + Vector3(0, 0.95, 0), Vector3.UP)
		await _snap("walk_%d" % i)
	get_tree().quit()
