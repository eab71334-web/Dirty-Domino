extends Node
const Rules := preload("res://scripts/rules.gd")

func _ready() -> void:
	var fails := 0
	for g in 500:
		var r := Rules.new()
		r.out = [false, g % 3 == 0, false, g % 5 == 0]
		r.starter = g % 4
		r.deal(g)
		var has_double := false
		for h in r.hands:
			for t in h:
				if t.x == t.y:
					has_double = true
		if has_double and r.opener.x != r.opener.y:
			fails += 1
		if not r.hands[r.turn].has(r.opener):
			fails += 1
		var steps := 0
		while not r.over and steps < 200:
			if g % 2 == 0 and not r.hands[r.turn].is_empty():
				r.hide_tile(r.turn, r.hands[r.turn].back())
			var m := r.ai_choice()
			if m.is_empty():
				r.pass_turn()
			else:
				r.play(m[0], m[1])
			steps += 1
		var gain := r.award()
		if r.winner >= 0 and (gain < 0 or r.scores[r.winner] != gain or r.starter != r.winner):
			fails += 1
		var total: int = r.chain.size()
		for h in r.hands:
			total += h.size()
		total += 4 - r.sleeve.count(null)
		if not r.over or total != 7 * r.active() or r.out[maxi(r.winner, 0)] and r.winner >= 0:
			fails += 1
	var main = load("res://scenes/main.tscn").instantiate()
	main.intro_enabled = false
	add_child(main)
	await get_tree().create_timer(6.0).timeout
	if main.rules.hands.size() != 4:
		fails += 1
	# accusations and elimination
	for i in 3:
		main.fuse[2] = i
	main.fuse = [0, 0, 2, 0]
	main.cheated = [false, false, true, false]
	await main.accuse(0, 2)
	if not main.rules.out[2] or main.fuse[2] != 3:
		fails += 1
	main.new_game()
	if main.rules.hands[2].size() != 0:
		fails += 1
	var before: int = main.fuse[0]
	main.cheated = [false, false, false, false]
	await main.accuse(0, 1)
	if main.fuse[0] != before + 1:
		fails += 1
	# an interrupted hand move must still give control back
	main.rules.out = [false, false, false, false]
	main.new_game()
	var done := [0]
	var first := func():
		await main.cafe.players[1].slam(Vector3(0, 0.75, 0), func(): pass)
		done[0] += 1
	first.call()
	await get_tree().create_timer(0.1).timeout
	await main.cafe.players[1].slam(Vector3(0, 0.75, 0), func(): pass)
	await get_tree().create_timer(1.0).timeout
	if done[0] != 1:
		fails += 1
	# ordering a drink: the owner walks over and the tea lowers our fuse
	main.rules.out = [false, false, false, false]
	main.new_game()
	main.fuse = [1, 0, 0, 0]
	main._order("tea")
	for i in 450:
		await get_tree().create_timer(0.1).timeout
		if main.cafe.cups.has(0):
			break
	await get_tree().create_timer(0.3).timeout
	if not main.cafe.cups.has(0) or main.fuse[0] != 0:
		fails += 1
	# drinking: one sip leaves two thirds, a long gulp empties the cup
	if main.cafe.cups.has(0):
		var start: Vector3 = main.cafe.cups[0].global_position
		await main.cafe.sip(0, false)
		if main.cafe.sips_left(0) != 2:
			fails += 1
		await main.cafe.sip(0, true)
		if main.cafe.sips_left(0) != 0 or main.cafe.cups[0].get_meta("level") > 0.01:
			fails += 1
		# the empty cup is back on its white saucer, which stayed on the table
		var at: Vector3 = main.cafe.cups[0].global_position
		if at.distance_to(start) > 0.02 or not main.cafe.saucers.has(0) \
				or main.cafe.saucers[0].global_position.distance_to(start) > 0.02:
			fails += 1
	print("RESULT fails=", fails)
	get_tree().quit(1 if fails > 0 else 0)
