extends Node
func _ready() -> void:
	var tv := TVMatch.new()
	add_child(tv)
	var v := TVMatch3D.new()
	add_child(v)
	v.build(tv)
	var ph := -1
	for f in 3600:
		tv._process(0.05)
		v._process(0.05)
		var p := v._phase() if v.ceremony else 9
		if p != ph:
			ph = p
			print("frame ", f, " phase ", p, " title '", tv.cer_title, "' state ", tv.m.state, " t ", snappedf(tv.m.t, 0.1))
	print("RESULT ceremony_done=", not v.ceremony, " score ", tv.m.score, " t ", snappedf(tv.m.t, 0.1))
	get_tree().quit()
