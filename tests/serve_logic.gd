extends Node
func _ready() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	main.intro_enabled = false
	add_child(main)
	await get_tree().create_timer(1.0).timeout
	var cafe = main.cafe
	var w: Node3D = cafe.owner_npc
	print("busy ", w.busy, " pos ", w.global_position)
	var done := [false]
	cafe.delivered.connect(func(s, k): done[0] = true; print("delivered ", s, " cup ", cafe.cups[s].global_position))
	cafe.serve(1, "coffee")
	var t := 0.0
	while t < 60.0 and not done[0]:
		await get_tree().create_timer(0.5).timeout
		t += 0.5
		if int(t) % 5 == 0: print(t, " ", w.global_position, " busy ", w.busy)
	print("RESULT ", done[0], " t=", t)
	get_tree().quit()
