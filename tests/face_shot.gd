extends Node
## Faces: neutral, blink, smile, angry, nervous, talking, from a close camera.

func _snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://%s.png" % name)

func _ready() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	main.intro_enabled = false
	add_child(main)
	await get_tree().create_timer(1.0).timeout
	var p: Node3D = main.cafe.players[2]
	print("FACES ", p._faces.size(), " ", p._faces[0][1].keys() if p._faces.size() > 0 else [])
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 28
	cam.global_position = p.to_global(Vector3(0.0, 1.5, 1.1))
	cam.look_at(p.to_global(Vector3(0.0, 1.42, 0.0)), Vector3.UP)
	cam.current = true
	var moods := ["neutral", "smile", "angry", "nervous", "surprised", "sad"]
	for i in moods.size():
		p.express(moods[i], 3.0)
		await get_tree().create_timer(0.8).timeout
		await _snap("face_%d" % i)
	p.talk(3.0)
	for i in 3:
		await get_tree().create_timer(0.23).timeout
		await _snap("face_t%d" % i)
	get_tree().quit()
