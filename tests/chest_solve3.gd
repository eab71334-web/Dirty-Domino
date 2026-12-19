extends SceneTree
## absolute arm rotations (relative to the bone REST pose) that put the right hand over the heart
var sk: Skeleton3D
func _g(b: int) -> Vector3:
	return sk.global_transform * sk.get_bone_global_pose(b).origin
func _initialize() -> void:
	_run()
func _run() -> void:
	FBPlayer.library()
	var p := FBPlayer.new()
	root.add_child(p)
	p.setup(0, Color.WHITE, Color.BLACK)
	sk = p.model.find_children("*", "Skeleton3D", true, false)[0]
	p.ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	p.ap.play("standing_still")
	p.ap.seek(0.3, true)
	sk.force_update_all_bone_transforms()
	var ua := sk.find_bone("upperarm01.R")
	var la := sk.find_bone("lowerarm01.R")
	var wr := sk.find_bone("wrist.R")
	var hd := sk.find_bone("head")
	var ey := sk.find_bone("eye.L")
	var sp := sk.find_bone("spine03")
	var fwd := _g(ey) - _g(hd)
	fwd.y = 0
	fwd = fwd.normalized()
	var left := _g(sk.find_bone("clavicle.L")) - _g(sk.find_bone("clavicle.R"))
	left.y = 0
	left = left.normalized()
	var k := _g(hd).y / 1.55
	var target := _g(sp) + (fwd * 0.13 + left * 0.06 + Vector3(0, 0.07, 0)) * k
	var rua := sk.get_bone_rest(ua).basis.get_rotation_quaternion()
	var rla := sk.get_bone_rest(la).basis.get_rotation_quaternion()
	var best := 1e9
	var bdesc := ""
	var axes := [Vector3.RIGHT, Vector3.UP, Vector3.BACK]
	for a1 in 3:
		for d1 in range(-120, 121, 15):
			for a2 in [0, 2]:
				for d2 in range(-150, 151, 15):
					var q1 := Quaternion(axes[a1], deg_to_rad(d1))
					var q2 := Quaternion(axes[a2], deg_to_rad(d2))
					sk.set_bone_pose_rotation(ua, rua * q1)
					sk.set_bone_pose_rotation(la, rla * q2)
					sk.force_update_all_bone_transforms()
					var w := _g(wr)
					var d := w.distance_to(target)
					if _g(la).y > w.y + 0.02 or _g(la).distance_to(_g(sp)) < 0.18 * k:
						d += 0.2
					if d < best:
						best = d
						bdesc = "ua %d,%d  la %d,%d  wrist %s" % [a1, d1, a2, d2, w]
	print("BEST3 dist ", best, " ", bdesc, " target ", target)
	quit()
