extends SceneTree
## solves the anthem arm pose THROUGH the AnimationPlayer so the numbers match what the game renders
var sk: Skeleton3D
func _g(b: int) -> Vector3:
	return sk.global_transform * sk.get_bone_global_pose(b).origin

func _initialize() -> void:
	_run()

func _run() -> void:
	var lib := FBPlayer.library()
	var p := FBPlayer.new()
	root.add_child(p)
	p.setup(0, Color.WHITE, Color.BLACK)
	sk = p.model.find_children("*", "Skeleton3D", true, false)[0]
	var orig := lib.get_animation("standing_still")
	var wr := sk.find_bone("wrist.R")
	var la := sk.find_bone("lowerarm01.R")
	var hd := sk.find_bone("head")
	var ey := sk.find_bone("eye.L")
	var sp := sk.find_bone("spine03")
	p.ap.play("standing_still")
	await process_frame
	await process_frame
	var fwd := _g(ey) - _g(hd)
	fwd.y = 0
	fwd = fwd.normalized()
	var left := _g(sk.find_bone("clavicle.L")) - _g(sk.find_bone("clavicle.R"))
	left.y = 0
	left = left.normalized()
	var k := _g(hd).y / 1.55
	var target := _g(sp) + (fwd * 0.13 + left * 0.06 + Vector3(0, 0.07, 0)) * k
	var axes := [Vector3.RIGHT, Vector3.UP, Vector3.BACK]
	var best := 1e9
	var bdesc := ""
	var ua_list := []
	for a in 3:
		for d in [-100, -75, -50, -25, 25, 50, 75, 100]:
			ua_list.append([a, d])
	var la_list := []
	for a in [0, 2]:
		for d in [-140, -110, -80, -50, 50, 80, 110, 140]:
			la_list.append([a, d])
	for u in ua_list:
		for l in la_list:
			var a: Animation = orig.duplicate()
			var dl := {"upperarm01.R": Quaternion(axes[u[0]], deg_to_rad(u[1])), "lowerarm01.R": Quaternion(axes[l[0]], deg_to_rad(l[1]))}
			for i in a.get_track_count():
				if a.track_get_type(i) != Animation.TYPE_ROTATION_3D:
					continue
				var tp := str(a.track_get_path(i))
				for b in dl:
					if tp.ends_with(":" + b):
						for kk in a.track_get_key_count(i):
							a.track_set_key_value(i, kk, (a.track_get_key_value(i, kk) as Quaternion) * dl[b])
			if lib.has_animation("tmp"):
				lib.remove_animation("tmp")
			lib.add_animation("tmp", a)
			p.ap.play("tmp")
			await process_frame
			p.ap.seek(0.0, true)
			await process_frame
			var w := _g(wr)
			var d := w.distance_to(target)
			if _g(la).y > w.y + 0.02:
				d += 0.2
			if d < best:
				best = d
				bdesc = "ua axis %d %d deg | la axis %d %d deg  wrist %s" % [u[0], u[1], l[0], l[1], w]
	print("BEST2 dist ", best, " ", bdesc, " target ", target)
	quit()
