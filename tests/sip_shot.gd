extends Node
## Cups on the wooden rim for all four seats, then us taking a sip.

func _snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://%s.png" % name)

func _ready() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	main.intro_enabled = false
	add_child(main)
	await get_tree().create_timer(1.0).timeout
	var kinds := ["tea", "coffee", "juice", "tea"]
	for seat in 4:
		var d: Node3D = main.cafe.make_drink(kinds[seat])
		main.cafe.add_child(d)
		var c: Vector3 = main.cafe.CUP_SPOT[seat]
		d.position = Vector3(c.x, main.cafe.TABLE_Y + main.cafe.RIM_Y, c.z)
		main.cafe.place_cup(seat, d)
	await get_tree().create_timer(1.0).timeout
	await _snap("sip_0")
	main.cafe.sip(0, false)
	main.cafe.sip(3, false)
	for i in 6:
		await get_tree().create_timer(0.55).timeout
		await _snap("sip_%d" % (i + 1))
	get_tree().quit()
