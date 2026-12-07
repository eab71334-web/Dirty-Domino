extends Node
## Whole sip from a front camera, then from the player's own camera.

func _snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://%s.png" % name)

func _ready() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	main.intro_enabled = false
	add_child(main)
	await get_tree().create_timer(1.0).timeout
	var cafe = main.cafe
	var d: Node3D = cafe.make_drink("coffee")
	cafe.add_child(d)
	var c: Vector3 = cafe.CUP_SPOT[0]
	d.position = Vector3(c.x, cafe.TABLE_Y + cafe.RIM_Y, c.z)
	cafe.place_cup(0, d)
	var p: Node3D = cafe.players[0]
	p.visible = true
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 45
	cam.global_position = p.to_global(Vector3(0.05, 1.45, 1.25))
	cam.look_at(p.to_global(Vector3(0.0, 1.0, 0.4)), Vector3.UP)
	cam.current = true
	cafe.sip(0, false)
	for i in 9:
		await get_tree().create_timer(0.5).timeout
		await _snap("seqA_%d" % i)
	await get_tree().create_timer(1.5).timeout
	main.cam.current = true
	cafe.sip(0, false)
	for i in 9:
		await get_tree().create_timer(0.5).timeout
		await _snap("seqB_%d" % i)
	get_tree().quit()
