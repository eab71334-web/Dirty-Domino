extends Node
func _ready() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	main.intro_enabled = false
	add_child(main)
	await get_tree().create_timer(1.0).timeout
	var w = main.cafe.owner_npc
	var id = w.skel.find_bone("root")
	print("rest root ", w.skel.get_bone_rest(id).origin, " pose ", w.skel.get_bone_pose_position(id))
	var a = w._mc.get_animation("walk_normal")
	var ti = a.find_track(NodePath("Skeleton3D:root"), Animation.TYPE_POSITION_3D)
	print("track ", ti, " keys ", a.track_get_key_count(ti), " k0 ", a.track_get_key_value(ti, 0), " k50 ", a.track_get_key_value(ti, 50))
	main.cafe.serve(1, "coffee")
	for i in 30:
		await get_tree().create_timer(0.1).timeout
		var out := ""
		for sd in ["L", "R"]:
			var wr: Vector3 = w.skel.global_transform * w.skel.get_bone_global_pose(w.skel.find_bone("wrist." + sd)).origin
			out += " %s dist=%.3f" % [sd, wr.distance_to(w._tray_pt(sd))]
		print("t", i, out, " spd ", snappedf(w._spd, 0.01))
	print("during walk pose ", w.skel.get_bone_pose_position(id), " model pos ", w.model.position, " spd ", w._spd)
	print("RESULT done")
	get_tree().quit()
