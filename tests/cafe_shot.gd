extends Node
## Screenshots of the cafe: normal seat view, a wide view, the bar, and a drink being served.

func _snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://%s.png" % name)

func _ready() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	main.intro_enabled = false
	add_child(main)
	await get_tree().create_timer(2.0).timeout
	await _snap("cafe_seat")
	main.cam.global_transform = Transform3D(Basis.IDENTITY, Vector3(-1.9, 2.0, 2.3)).looking_at(Vector3(0.5, 0.9, -1.8))
	await get_tree().create_timer(0.5).timeout
	await _snap("cafe_wide")
	main.cam.global_transform = Transform3D(Basis.IDENTITY, Vector3(0.2, 1.7, -0.6)).looking_at(Vector3(1.4, 1.2, -3.0))
	await get_tree().create_timer(0.5).timeout
	await _snap("cafe_bar")
	main.cam.global_transform = Transform3D(Basis.IDENTITY, Vector3(2.0, 1.9, 2.2)).looking_at(Vector3(-1.2, 0.9, -1.5))
	main.cafe.serve(2, "coffee")
	for i in 6:
		await get_tree().create_timer(1.8).timeout
		await _snap("cafe_serve_%d" % i)
	get_tree().quit()
