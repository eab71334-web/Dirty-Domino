extends Node
func _ready() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	main.intro_enabled = false
	add_child(main)
	await get_tree().create_timer(1.0).timeout
	var q: Node3D = main.cafe.players[1]
	var sk: Skeleton3D = q.skel
	for i in sk.get_bone_count():
		var n := sk.get_bone_name(i)
		if n.begins_with("clavicle") or n.begins_with("shoulder"):
			print("BONE ", n)
	var cl := sk.find_bone("clavicle.L")
	var ua := sk.find_bone("upperarm01.L")
	var inv := q.global_transform.affine_inverse()
	q.set_process(false)
	var rest := sk.get_bone_rest(cl).basis.get_rotation_quaternion()
	var base: Vector3 = inv * (sk.global_transform * sk.get_bone_global_pose(ua).origin)
	for ax in [Vector3.RIGHT, Vector3.UP, Vector3.BACK]:
		sk.set_bone_pose_rotation(cl, rest * Quaternion(ax, 0.15))
		var p: Vector3 = inv * (sk.global_transform * sk.get_bone_global_pose(ua).origin)
		print("AXIS ", ax, " delta ", p - base)
	get_tree().quit()
