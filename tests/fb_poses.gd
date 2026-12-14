extends Node
## contact sheet: every football clip frozen at a chosen moment, so poses can be checked by eye
const CLIPS := ["run", "fb_kick_r", "fb_pass_l", "fb_volley", "fb_trap", "fb_header", "fb_slide_tackle", "fb_fall",
	"fb_gk_ready", "fb_gk_dive_l", "fb_gk_catch", "fb_gk_throw", "fb_throw_in", "fb_cheer", "fb_fist_pump", "fb_arms_wide",
	"fb_disappointed", "fb_hands_on_hips", "fb_clap", "fb_shout_instruct", "fb_stretch_side", "fb_high_knees", "fb_lunge_stretch", "fb_side_shuffle"]
const FRAC := {"fb_kick_r": 0.4, "fb_pass_l": 0.5, "fb_volley": 0.5, "fb_trap": 0.33, "fb_header": 0.55, "fb_slide_tackle": 0.55, "fb_fall": 0.4, "fb_gk_dive_l": 0.5, "fb_gk_catch": 0.6, "fb_gk_throw": 0.6, "fb_throw_in": 0.45}
func _snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://%s.png" % name)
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
	var cols := [Color(0.1, 0.8, 0.25), Color(0.9, 0.12, 0.1)]
	var per := 8
	for i in CLIPS.size():
		var p := FBPlayer.new()
		add_child(p)
		p.setup(i, cols[i % 2], Color.WHITE if i % 2 == 0 else Color(0.06, 0.06, 0.08), 1.0, cols[i % 2])
		p.position = Vector3((i % per - (per - 1) / 2.0) * 1.7, 0, -(i / per) * 9.0)
		p.rotation.y = 0.5
		p.ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		p.ap.play(CLIPS[i])
		var a := p.ap.get_animation(CLIPS[i])
		p.ap.seek(a.length * FRAC.get(CLIPS[i], 0.5), true)
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 40
	for row in 3:
		cam.position = Vector3(0, 1.3, -row * 9.0 + 7.0)
		cam.look_at(Vector3(0, 0.95, -row * 9.0), Vector3.UP)
		cam.current = true
		await get_tree().create_timer(0.5).timeout
		await _snap("fbposes%d" % row)
	get_tree().quit()
