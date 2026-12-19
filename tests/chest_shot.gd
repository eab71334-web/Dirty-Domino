extends Node
func _ready() -> void:
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.2, 0.3, 0.2)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.9, 0.9, 0.95)
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.8, 0.4, 0)
	add_child(sun)
	for i in 3:
		var p := FBPlayer.new()
		add_child(p)
		p.setup(i, Color.WHITE if i != 1 else Color(0.85, 0.1, 0.1), Color.BLACK)
		p.position = Vector3((i - 1) * 1.6, 0, 0)
		p.rotation.y = float(OS.get_environment('YAW')) if OS.has_environment('YAW') else 0.0
		p.ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		p.play(OS.get_environment("CLIP") if OS.has_environment("CLIP") else "fb_hand_chest", 1.0, 0.0, true)
		p.ap.seek(0.3, true)
		if OS.has_environment("LEGS"):
			p.chest_mod.straight.append_array(OS.get_environment("LEGS").split(","))
		if OS.has_environment("DELTAS"):
			for it in OS.get_environment("DELTAS").split(";", false):
				var f := it.split(":")
				var ax := Vector3.RIGHT if f[1] == "X" else (Vector3.UP if f[1] == "Y" else Vector3.BACK)
				p.chest_mod.deltas[f[0]] = Quaternion(ax, deg_to_rad(float(f[2])))
	await get_tree().process_frame
	for ch in get_children():
		if ch is FBPlayer:
			var sk: Skeleton3D = ch.model.find_children('*', 'Skeleton3D', true, false)[0]
			var wb := sk.find_bone('wrist.R')
			print('WRIST ', ch.ap.current_animation, ' ', sk.global_transform * sk.get_bone_global_pose(wb).origin, ' rot ', ch.rotation.y)
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 35
	cam.position = Vector3(-0.4, 2.3, 7.5)
	cam.look_at(Vector3(-0.4, 2.1, 2.4), Vector3.UP)
	cam.current = true
	await get_tree().create_timer(0.8).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://chest_%s.png" % (OS.get_environment("TAG") if OS.has_environment("TAG") else "x"))
	get_tree().quit()
