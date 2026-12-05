extends Node
const Rules := preload("res://scripts/rules.gd")

func _ready() -> void:
	var fails := 0
	for g in 500:
		var r := Rules.new()
		r.deal(g)
		var steps := 0
		while not r.over and steps < 200:
			var m := r.ai_choice()
			if m.is_empty():
				r.pass_turn()
			else:
				r.play(m[0], m[1])
			steps += 1
		var total: int = r.chain.size()
		for h in r.hands:
			total += h.size()
		if not r.over or total != 28:
			fails += 1
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().create_timer(6.0).timeout
	if main.rules.hands.size() != 4:
		fails += 1
	print("RESULT fails=", fails)
	get_tree().quit(1 if fails > 0 else 0)
