extends Node
## A long game's tiles on the table from above, then the confirm buttons.

func _snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://%s.png" % name)

func _ready() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	main.intro_enabled = false
	add_child(main)
	await get_tree().create_timer(1.0).timeout
	main.game_id += 1          # stop the game's own loop, we drive the board by hand
	var r = main.rules
	var placed := 0
	while placed < 20 and not r.over:
		var mv: Array = r.ai_choice()
		if mv.is_empty():
			r.pass_turn()
			continue
		main._place(mv[0], mv[1], r.turn if r.turn != 0 else 2)
		placed += 1
		await get_tree().create_timer(0.35).timeout
	await get_tree().create_timer(1.5).timeout
	main.cam.position = Vector3(0, 1.9, 0.25)
	main.cam.rotation = Vector3(-1.45, 0, 0)
	for c in main.find_children("*", "CanvasLayer", true, false):
		c.visible = false
	await _snap("board_top")
	main.cam.position = main.SEAT_POS
	main.cam.rotation = Vector3(-0.52, 0, 0)
	for c in main.find_children("*", "CanvasLayer", true, false):
		c.visible = true
	main.selected = r.hands[0][0]
	main._show_confirm([1])
	main._show_hand()
	await get_tree().create_timer(0.5).timeout
	await _snap("board_confirm")
	get_tree().quit()
