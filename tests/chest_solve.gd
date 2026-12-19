extends SceneTree
## finds arm rotations that put the right hand over the heart (used to author the anthem pose)
func _g(sk: Skeleton3D, b: int) -> Vector3:
	return sk.global_transform * sk.get_bone_global_pose(b).origin

func _initialize() -> void:
	_run()

func _run() -> void:
	FBPlayer.library()
	var p := FBPlayer.new()
	root.add_child(p)
	p.setup(0, Color.WHITE, Color.BLACK)
	var sk: Skeleton3D = p.model.find_children("*", "Skeleton3D", true, false)[0]
	p.ap.play("standing_still")
	p.ap.seek(0.0, true)
	p.ap.advance(0.0)
	var ua := sk.find_bone("upperarm01.R")
	var la := sk.find_bone("lowerarm01.R")
	var wr := sk.find_bone("wrist.R")
	var sp := sk.find_bone("spine03")
	var hd := sk.find_bone("head")
	var ey := sk.find_bone("eye.L")
	var anim := FBPlayer.library().get_animation("standing_still")
	var base_ua := sk.get_bone_pose_rotation(ua)
	var base_la := sk.get_bone_pose_rotation(la)
	for i in anim.get_track_count():
		if anim.track_get_type(i) != Animation.TYPE_ROTATION_3D:
			continue
		var tp := str(anim.track_get_path(i))
		if tp.ends_with(":upperarm01.R"):
			base_ua = anim.track_get_key_value(i, 0)
		elif tp.ends_with(":lowerarm01.R"):
			base_la = anim.track_get_key_value(i, 0)
	# the whole pose at t=0 must come from the animation, not the rest pose
	for i in anim.get_track_count():
		if anim.track_get_type(i) == Animation.TYPE_ROTATION_3D:
			var bn := str(anim.track_get_path(i)).get_slice(":", 1)
			var bi := sk.find_bone(bn)
			if bi >= 0:
				sk.set_bone_pose_rotation(bi, anim.track_get_key_value(i, 0))
	sk.force_update_all_bone_transforms()
	var fwd: Vector3 = _g(sk, ey) - _g(sk, hd)
	fwd.y = 0
	fwd = fwd.normalized()
	var left: Vector3 = _g(sk, sk.find_bone("clavicle.L")) - _g(sk, sk.find_bone("clavicle.R"))
	left.y = 0
	left = left.normalized()
	var k: float = _g(sk, hd).y / 1.55
	var target: Vector3 = _g(sk, sp) + (fwd * 0.13 + left * 0.06 + Vector3(0, 0.07, 0)) * k
	sk.set_bone_pose_rotation(ua, base_ua * Quaternion(Vector3.RIGHT, 1.0))
	sk.force_update_all_bone_transforms()
	print("DBG wrist moved: ", _g(sk, wr), " target ", target)
	var axes := [Vector3.RIGHT, Vector3.UP, Vector3.BACK]
	var best := 1e9
	var bu := Quaternion()
	var bl := Quaternion()
	var bdesc := ""
	for a1 in 3:
		for s1 in [-1.0, 1.0]:
			for d1 in [20, 40, 60, 80, 100]:
				for a2 in 3:
					for s2 in [-1.0, 1.0]:
						for d2 in [60, 90, 120, 140]:
							var q1 := Quaternion(axes[a1], deg_to_rad(d1) * s1)
							var q2 := Quaternion(axes[a2], deg_to_rad(d2) * s2)
							sk.set_bone_pose_rotation(ua, base_ua * q1)
							sk.set_bone_pose_rotation(la, base_la * q2)
							sk.force_update_all_bone_transforms()
							var w := _g(sk, wr)
							var d := w.distance_to(target)
							if _g(sk, la).y > w.y + 0.02:
								d += 0.2
							if d < best:
								best = d
								bu = q1
								bl = q2
								bdesc = "ua axis %d sign %d %d deg | la axis %d sign %d %d deg" % [a1, s1, d1, a2, s2, d2]
	print("BEST dist ", best, " ", bdesc)
	print("Q_UA ", bu, " Q_LA ", bl)
	# cross-check through the real animation player
	p.ap.play("fb_hand_chest")
	await process_frame
	await process_frame
	p.ap.seek(0.0, true)
	await process_frame
	sk.force_update_all_bone_transforms()
	print("CHECK via AP: wrist ", _g(sk, wr), " target ", target, " dist ", _g(sk, wr).distance_to(target))
	p.ap.play("standing_still")
	await process_frame
	await process_frame
	print("CHECK standing wrist ", _g(sk, wr), " (solver base wrist was) ")
	quit()
