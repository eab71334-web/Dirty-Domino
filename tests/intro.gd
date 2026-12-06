extends Node
## Plays the entrance cinematic headless and checks everyone ends up seated.

func _ready() -> void:
	var fails := 0
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	var steps := 0
	for i in 400:
		await get_tree().create_timer(0.1).timeout
		if main.intro_done:
			break
	if not main.intro_done:
		print("intro did not finish")
		fails += 1
	for p in [1, 2, 3]:
		var who = main.cafe.players[p]
		if not who.seated or not who.visible:
			print("player %d not seated" % p)
			fails += 1
	await get_tree().create_timer(2.0).timeout
	if main.rules.hands.size() != 4 or main.busy and main.rules.turn == 0 and main.rules.can_play(0):
		print("game did not start")
		fails += 1
	main.queue_free()
	await get_tree().process_frame
	# skipping must give the same end state
	var m2 = load("res://scenes/main.tscn").instantiate()
	add_child(m2)
	await get_tree().create_timer(3.0).timeout
	m2._skip_intro()
	await get_tree().create_timer(1.0).timeout
	for p in [1, 2, 3]:
		if not m2.cafe.players[p].seated or not m2.cafe.players[p].visible:
			print("skip: player %d not seated" % p)
			fails += 1
	if not m2.intro_done or m2.busy and m2.rules.turn == 0 and m2.rules.can_play(0):
		print("skip: game did not start")
		fails += 1
	print("RESULT fails=%d" % fails)
	get_tree().quit()
