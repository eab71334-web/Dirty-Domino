extends Node
func _ready() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	main.intro_enabled = false
	add_child(main)
	# auto-play the human seat so the table has tiles
	for i in 60:
		await get_tree().create_timer(0.25).timeout
		var r = main.rules
		if r.turn == 0 and not r.over and r.can_play(0) and r.chain.size() < 14 and not main.busy:
			var m = r.ai_choice()
			main._human_play(m[0], m[1])
	# capture the top view in the middle of a human move
	for i in 80:
		var r = main.rules
		if r.turn == 0 and not r.over and r.can_play(0) and not main.busy:
			var m = r.ai_choice()
			main._human_play(m[0], m[1])
			await get_tree().create_timer(0.9).timeout
			break
		await get_tree().create_timer(0.25).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://shot.png")
	await get_tree().create_timer(1.2).timeout
	for i in 50:
		if not main.busy:
			break
		await get_tree().create_timer(0.2).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://seat.png")
	main.fuse = [0, 0, 2, 0]
	main.new_game()
	await get_tree().create_timer(1.0).timeout
	for i in 100:
		if not main.judging and not main.rules.over:
			break
		await get_tree().create_timer(0.2).timeout
	main.cheated[2] = true
	main.accuse(1, 2)
	for i in 100:
		if main.fuse[2] >= 3:
			break
		await get_tree().create_timer(0.2).timeout
	await get_tree().create_timer(1.75).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://boom.png")
	get_tree().quit()
