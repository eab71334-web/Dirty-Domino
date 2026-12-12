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
	cam.fov = 38
	await get_tree().create_timer(30.0).timeout
	var shots := [[1, 0.9], [2, 0.8], [3, 0.9]]
	for sh in shots:
		var p: Node3D = main.cafe.players[sh[0]]
		p.visible = true
		await get_tree().create_timer(0.3).timeout
	for sh in shots:
		var p: Node3D = main.cafe.players[sh[0]]
		cam.current = true
		cam.global_position = p.to_global(Vector3(0.0, 1.35, 1.25))
		cam.look_at(p.to_global(Vector3(0.0, 1.2, 0.0)), Vector3.UP)
		await get_tree().create_timer(0.2).timeout
		await _snap("person_%d" % sh[0])
	var q: Node3D = main.cafe.owner_npc
	cam.global_position = q.to_global(Vector3(0.0, 1.5, 1.5))
	cam.look_at(q.to_global(Vector3(0.0, 1.3, 0.0)), Vector3.UP)
	await get_tree().create_timer(0.2).timeout
	await _snap("person_owner")
	get_tree().quit()
