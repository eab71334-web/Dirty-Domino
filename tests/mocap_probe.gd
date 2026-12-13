extends Node
func _ready() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	main.intro_enabled = false
	add_child(main)
	await get_tree().create_timer(1.0).timeout
	var w = main.cafe.owner_npc
	print("mc ", w._mc != null, " t0=", w._mc_t0, " len=", w._mc_len, " dist=", w._mc_dist)
	print("skel path ", w.model.get_path_to(w.skel))
	var id = w.skel.find_bone("upperleg01.L")
	var h0 = w.skel.get_bone_pose_rotation(id)
	main.cafe.serve(1, "coffee")
	await get_tree().create_timer(1.5).timeout
	var h1 = w.skel.get_bone_pose_rotation(id)
	print("leg moved ", h0.dot(h1) < 0.9999)
	print("RESULT done")
	get_tree().quit()
