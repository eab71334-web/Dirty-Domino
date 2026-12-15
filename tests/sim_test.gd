extends Node
func _ready() -> void:
	var tot := {"goals": 0, "shots": 0, "passes": 0, "fouls": 0, "corners": 0, "saves": 0, "tackles": 0, "yellow": 0, "out": 0, "pen": 0}
	for seed_v in range(1, 7):
		var s := FBSim.new(seed_v)
		var kinds := {}
		s.event.connect(func(k: String, d: Dictionary) -> void: kinds[k] = kinds.get(k, 0) + 1)
		var steps := 0
		while steps < 60 * 330 and not (s.state == "fulltime"):
			s.step(1.0 / 60.0)
			steps += 1
		var maxv := 0.0
		for p in s.pl:
			maxv = maxf(maxv, p.vel.length())
		print("seed ", seed_v, " score ", s.score, " min ", s.minute(), " stats ", s.stats, " maxv ", snapped(maxv, 0.1), " kinds ", kinds)
		for k in ["goal"]:
			tot.goals += s.score[0] + s.score[1]
	print("avg goals ", tot.goals / 6.0)
	get_tree().quit()
