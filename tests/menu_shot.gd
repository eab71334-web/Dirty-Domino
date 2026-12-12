extends Node
## Home screen and its panels.

func _snap(name: String) -> void:
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://%s.png" % name)

func _ready() -> void:
	Profile.d["coins"] = 650
	Profile.d["xp"] = 400
	Profile.d["quest"] = {"play": 2, "win": 1}
	var m = load("res://scenes/menu.tscn").instantiate()
	add_child(m)
	await get_tree().create_timer(2.0).timeout
	await _snap("menu_home")
	m._open_play()
	await get_tree().create_timer(0.3).timeout
	await _snap("menu_play")
	m._open_shop()
	await get_tree().create_timer(0.3).timeout
	await _snap("menu_shop")
	m._shop_tab("title")
	await get_tree().create_timer(0.3).timeout
	await _snap("menu_titles")
	m._open_daily()
	await get_tree().create_timer(0.3).timeout
	await _snap("menu_daily")
	m._open_quests()
	await get_tree().create_timer(0.3).timeout
	await _snap("menu_quests")
	m._open_profile()
	await get_tree().create_timer(0.4).timeout
	m._open_settings()
	await get_tree().create_timer(0.4).timeout
	await _snap("menu_settings")
	# buying works and equips
	m._close_modal()
	var before: int = Profile.coins()
	var ok: bool = Profile.buy("tile_ebony")
	print("BUY ", ok, " ", before, " -> ", Profile.coins(), " equipped ", Profile.equipped("tile"))
	print("DAILY ", Profile.can_claim(), " ", Profile.claim_daily(), " ", Profile.can_claim())
	get_tree().quit()
