extends Node
## Close-ups of the hands holding saucer and cup, with different finger bend axes.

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
	cafe.place_cup(0, d)
	var p: Node3D = cafe.players[0]
	p.visible = true
	var held: Vector3 = p.to_global(Vector3(-0.12, 1.0, 0.46))
	d.global_position = held
	var sa: Node3D = d.get_meta("saucer")
	var gt := sa.global_transform
	sa.get_parent().remove_child(sa)
	cafe.add_child(sa)
	sa.global_transform = gt
	sa.global_position = held
	p.hand_hold_l(held + Vector3(0, 0.012, 0), 0.062)
	p.hand_hold(held + Vector3(0, 0.03, 0))
	var cam := Camera3D.new()
	add_child(cam)
	cam.current = true
	cam.fov = 40
	cam.global_position = p.to_global(Vector3(0.12, 1.25, 0.95))
	cam.look_at(held, Vector3.UP)
	# [R roll, R back]
	var tries := [[1.4, 0.05], [0.8, 0.05], [2.0, 0.05], [1.4, 0.08], [0.8, 0.08], [2.0, 0.08]]
	for i in tries.size():
		var t: Array = tries[i]
		p.hold_back = {"R": t[1], "L": 0.05}
		p.roll = {"R": t[0], "L": -1.4}
		p.hand_hold_l(held + Vector3(0, 0.012, 0), 0.062)
		p.hand_hold(d.global_transform * Vector3(0, 0.03, 0), 0.04)
		await get_tree().create_timer(0.9).timeout
		await _snap("hand_%d" % i)
	get_tree().quit()
