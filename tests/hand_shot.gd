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
	p.hand_hold_l(held)
	p.hand_hold(held + Vector3(0, 0.03, 0))
	var cam := Camera3D.new()
	add_child(cam)
	cam.current = true
	cam.fov = 40
	cam.global_position = p.to_global(Vector3(0.1, 1.25, 1.05))
	cam.look_at(held, Vector3.UP)
	# [R back, R lift, R side, L back, L lift, L side, L curl]
	var tries := [[0.075, 0.01, 0.0, 0.07, 0.02, 0.0, 0.6],
		[0.09, 0.0, 0.0, 0.09, 0.03, 0.0, 0.5],
		[0.06, 0.02, 0.0, 0.05, 0.04, 0.0, 0.8],
		[0.075, 0.0, 0.03, 0.07, 0.02, 0.04, 0.6],
		[0.075, 0.0, -0.03, 0.07, 0.01, -0.04, 0.6],
		[0.05, 0.03, 0.0, 0.04, 0.05, 0.0, 1.0]]
	for i in tries.size():
		var t: Array = tries[i]
		p.hold_back = {"R": t[0], "L": t[3]}
		p.hold_lift = {"R": t[1], "L": t[4]}
		p.hold_side = {"R": t[2], "L": t[5]}
		p.curl = {"R": 1.0, "L": t[6]}
		p.hand_hold_l(held)
		p.hand_hold(held + Vector3(0, 0.03, 0))
		await get_tree().create_timer(0.9).timeout
		await _snap("hand_%d" % i)
	get_tree().quit()
