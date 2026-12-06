extends Node
## Close-up of the three drinks on the table.

func _ready() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	main.intro_enabled = false
	add_child(main)
	await get_tree().create_timer(1.5).timeout
	var kinds := ["tea", "coffee", "juice"]
	for i in 3:
		var d: Node3D = main.cafe.make_drink(kinds[i])
		main.cafe.add_child(d)
		d.position = Vector3(-0.15 + i * 0.15, 0.75, 0.55)
	main.cam.global_transform = Transform3D(Basis.IDENTITY, Vector3(0.0, 0.98, 0.86)).looking_at(Vector3(0.0, 0.79, 0.55))
	main.cam.fov = 40
	await get_tree().create_timer(3.0).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://drinks_close.png")
	main.cam.global_transform = Transform3D(Basis.IDENTITY, Vector3(0.0, 1.43, 1.02)).looking_at(Vector3(0.0, 0.75, 0.55))
	main.cam.fov = 60
	await get_tree().create_timer(0.5).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://drinks_seat.png")
	get_tree().quit()
