extends Node
## The tile carried in the fingers to the felt, then a nervous hand.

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
	var p: Node3D = main.cafe.players[2]
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 40
	cam.global_position = Vector3(0.9, 1.45, -0.35)
	cam.look_at(Vector3(0.0, 0.85, -0.45), Vector3.UP)
	cam.current = true
	if OS.has_environment('RAD'):
		p.tile_radius = float(OS.get_environment('RAD'))
	var r = main.rules
	var mv: Array = r.ai_choice()
	var tries := 0
	while mv.is_empty() and tries < 20:
		main.game_id += 1
		main.new_game() if main.has_method('new_game') else null
		mv = r.ai_choice()
		tries += 1
	main._place(mv[0], mv[1], 2)
	for i in 8:
		await get_tree().create_timer(0.1).timeout
		if not OS.has_environment('WIDE'):
			cam.global_position = p.hand_position() + Vector3(0.28, 0.2, -0.12)
			cam.look_at(p.hand_position(), Vector3.UP)
		await _snap("place_%d" % i)
	await get_tree().create_timer(1.0).timeout
	var q: Node3D = main.cafe.players[1]
	q.fidget(2.0)
	cam.global_position = q.to_global(Vector3(0.0, 1.3, 1.1))
	cam.look_at(q.to_global(Vector3(0.0, 0.9, 0.3)), Vector3.UP)
	for i in 4:
		await get_tree().create_timer(0.25).timeout
		await _snap("fidget_%d" % i)
	get_tree().quit()
