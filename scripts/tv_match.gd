class_name TVMatch
extends Node2D
## A little procedural football match drawn for the café TV: stripes, 10 v 10 players
## chasing the ball, passes, shots, goals with a flash, a scoreboard and a match clock.

const W := 512.0
const H := 288.0
const FONT := preload("res://fonts/DejaVuSans-Bold.ttf")
const PAD := Vector2(26, 34)          # pitch margin inside the screen

var pl: Array = []                    # {p, home, team, v}
var ball := Vector2(W / 2, H / 2)
var ball_v := Vector2.ZERO
var holder := 0
var score := [0, 0]
var clock := 0.0
var _t := 0.0
var _flash := 0.0
var _goal_t := 0.0
var _pass_t := 1.0
var _target := -1
var shot_goal := -1
var overlay_only := false   # when a 3D view shows the pitch, only the scoreboard is drawn
signal goal(team: int)
signal kicked(i: int, kind: String)   # 'shot' or 'pass'
signal ball_out(i: int)               # who restarts with a throw-in
signal tackle(i: int)

func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var lines := [Vector2(0.06, 0.5), Vector2(0.22, 0.2), Vector2(0.22, 0.4), Vector2(0.22, 0.6), Vector2(0.22, 0.8),
		Vector2(0.4, 0.25), Vector2(0.4, 0.5), Vector2(0.4, 0.75), Vector2(0.46, 0.38), Vector2(0.46, 0.62)]
	for team in 2:
		for l in lines:
			var hx: float = l.x if team == 0 else 1.0 - l.x
			pl.append({"p": _pt(hx, l.y), "home": Vector2(hx, l.y), "team": team, "v": Vector2.ZERO})
	holder = 20 - 3
	ball = pl[holder].p

func _pt(nx: float, ny: float) -> Vector2:
	return Vector2(lerpf(PAD.x, W - PAD.x, nx), lerpf(PAD.y, H - PAD.y, ny))

func _process(delta: float) -> void:
	_t += delta
	clock += delta * 18.0
	if clock > 5400.0:
		clock = 0.0
		score = [0, 0]
	_flash = maxf(0.0, _flash - delta)
	_tick_t = maxf(0.0, _tick_t - delta)
	_goal_t = maxf(0.0, _goal_t - delta)
	if _goal_t > 0.0:
		# celebration: ball sits in the net, players jog back
		for p in pl:
			p.p = p.p.lerp(_pt(p.home.x, p.home.y), delta * 1.5)
		queue_redraw()
		return
	var bx: float = ball.x / W
	for i in pl.size():
		var p: Dictionary = pl[i]
		var home: Vector2 = p.home
		var pull := (bx - 0.5) * 0.35
		var tgt := _pt(clampf(home.x + pull, 0.03, 0.97), home.y)
		if i == holder:
			var goal_x: float = W - PAD.x if p.team == 0 else PAD.x
			tgt = p.p + Vector2(signf(goal_x - p.p.x) * 40.0, sin(_t * 1.3 + i) * 22.0)
		elif _target == i:
			tgt = ball
		else:
			var near: float = p.p.distance_to(ball)
			if near < 70.0 and p.team != pl[holder].team:
				tgt = ball
				if near < 14.0 and randf() < delta * 0.35:
					tackle.emit(i)
					say("تدخل قوي!")
		var d: Vector2 = tgt - p.p
		var spd := 38.0 if i != holder else 46.0
		p.v = p.v.lerp(d.normalized() * minf(spd, d.length() * 2.0), delta * 4.0)
		p.p += p.v * delta
		p.p.x = clampf(p.p.x, PAD.x - 6, W - PAD.x + 6)
		p.p.y = clampf(p.p.y, PAD.y - 4, H - PAD.y + 4)
	# ball: dribbled by the holder, or flying
	if ball_v.length() > 4.0:
		ball += ball_v * delta
		ball_v *= pow(0.5, delta * 1.6)
		var gy := absf(ball.y - H / 2)
		if shot_goal >= 0 and ((shot_goal == 1 and ball.x > W - PAD.x + 2) or (shot_goal == 0 and ball.x < PAD.x - 2)):
			if gy < 22.0:
				_score(1 - shot_goal)
			else:
				ball_v = Vector2.ZERO
				holder = 20 - 3 if shot_goal == 1 else 3
			shot_goal = -1
		elif _target >= 0 and ball.distance_to(pl[_target].p) < 9.0:
			holder = _target
			_target = -1
			ball_v = Vector2.ZERO
		elif ball.x < 4 or ball.x > W - 4 or ball.y < 10 or ball.y > H - 10:
			ball = ball.clamp(Vector2(6, 12), Vector2(W - 6, H - 12))
			ball_v = Vector2.ZERO
			holder = _closest(ball, -1)
			ball_out.emit(holder)
			say("رمية تماس")
		elif ball_v.length() < 12.0:
			ball_v = Vector2.ZERO
			holder = _closest(ball, -1)
	else:
		ball = ball.lerp(pl[holder].p + Vector2(4, 2), delta * 12.0)
		_pass_t -= delta
		if _pass_t <= 0.0:
			_pass_t = randf_range(1.0, 2.4)
			var team: int = pl[holder].team
			var goal_x: float = W - PAD.x if team == 0 else PAD.x
			var dist: float = absf(pl[holder].p.x - goal_x)
			if dist < 120.0 and randf() < 0.7:
				shot_goal = 1 if team == 0 else 0
				kicked.emit(holder, "shot")
				say("تسديدة!")
				var aim := Vector2(goal_x, H / 2 + randf_range(-30.0, 30.0))
				ball_v = (aim - ball).normalized() * 250.0
			else:
				var best := -1
				var bd := 1e9
				for j in pl.size():
					if j != holder and pl[j].team == team:
						var fwd: float = (pl[j].p.x - pl[holder].p.x) * (1.0 if team == 0 else -1.0)
						var dd: float = pl[j].p.distance_to(pl[holder].p)
						if fwd > -10.0 and dd > 25.0 and dd < bd and randf() < 0.6:
							bd = dd
							best = j
				if best >= 0:
					_target = best
					kicked.emit(holder, "pass")
					ball_v = (pl[best].p - ball).normalized() * 150.0
	queue_redraw()

func _closest(pos: Vector2, team: int) -> int:
	var b := 0
	var bd := 1e9
	for i in pl.size():
		if team >= 0 and pl[i].team != team:
			continue
		var d: float = pl[i].p.distance_to(pos)
		if d < bd:
			bd = d
			b = i
	return b

func _score(team: int) -> void:
	score[team] += 1
	_goal_t = 3.2
	_flash = 3.2
	ball_v = Vector2.ZERO
	holder = _closest(Vector2(W / 2, H / 2), 1 - team)
	ball = Vector2(W / 2, H / 2)
	_target = -1
	goal.emit(team)

func _draw() -> void:
	if not overlay_only:
		_draw_pitch()
	_draw_hud()

func _draw_pitch() -> void:
	draw_rect(Rect2(0, 0, W, H), Color(0.05, 0.06, 0.05))
	var a := PAD
	var b := Vector2(W, H) - PAD
	for i in 10:
		var c := Color(0.12, 0.5, 0.18) if i % 2 == 0 else Color(0.1, 0.44, 0.16)
		draw_rect(Rect2(a.x + (b.x - a.x) * i / 10.0, a.y, (b.x - a.x) / 10.0 + 1, b.y - a.y), c)
	var lc := Color(1, 1, 1, 0.85)
	draw_rect(Rect2(a, b - a), lc, false, 1.5)
	draw_line(Vector2(W / 2, a.y), Vector2(W / 2, b.y), lc, 1.5)
	draw_arc(Vector2(W / 2, H / 2), 30.0, 0, TAU, 32, lc, 1.5)
	for s in [0, 1]:
		var x := a.x if s == 0 else b.x
		var dir := 1.0 if s == 0 else -1.0
		draw_rect(Rect2(x if s == 0 else x - 58, H / 2 - 50, 58, 100), lc, false, 1.5)
		draw_rect(Rect2(x if s == 0 else x - 20, H / 2 - 24, 20, 48), lc, false, 1.5)
		draw_rect(Rect2(x - 8 if s == 0 else x, H / 2 - 22, 8, 44), Color(1, 1, 1, 0.3))
	for p in pl:
		var col := Color(0.1, 0.8, 0.25) if p.team == 0 else Color(0.9, 0.12, 0.1)
		draw_circle(p.p + Vector2(1, 2), 5.0, Color(0, 0, 0, 0.35))
		draw_circle(p.p, 4.6, col)
		draw_circle(p.p + Vector2(0, -3.5), 2.2, Color(0.85, 0.65, 0.5))
	draw_circle(ball + Vector2(1, 2), 3.2, Color(0, 0, 0, 0.35))
	draw_circle(ball, 3.0, Color(1, 1, 1))

const LOGO_PATH := "res://assets/krg_logo.png"

## "Presented by KRG": the real logo file when it is in the project, otherwise a KRG badge + the game name
func _sponsor(at: Vector2, k: float) -> void:
	draw_string(FONT, at + Vector2(-8, 4) * k, "برعاية", HORIZONTAL_ALIGNMENT_LEFT, -1, int(11 * k), Color(0.8, 0.8, 0.85))
	var x := at.x + 40.0 * k
	if ResourceLoader.exists(LOGO_PATH):
		var tex: Texture2D = load(LOGO_PATH)
		var h := 18.0 * k
		draw_texture_rect(tex, Rect2(x, at.y - h / 2.0, h * tex.get_width() / tex.get_height(), h), false)
		return
	draw_rect(Rect2(x, at.y - 8.0 * k, 40.0 * k, 16.0 * k), Color(1.0, 0.72, 0.2))
	draw_string(FONT, Vector2(x + 4.0 * k, at.y + 5.0 * k), "KRG", HORIZONTAL_ALIGNMENT_LEFT, -1, int(13 * k), Color(0.08, 0.06, 0.04))
	draw_string(FONT, Vector2(x + 46.0 * k, at.y + 4.5 * k), "خانة وغش", HORIZONTAL_ALIGNMENT_LEFT, -1, int(12 * k), Color(1.0, 0.85, 0.5))

var ticker := ""
var _tick_t := 0.0

func say(text: String) -> void:
	ticker = text
	_tick_t = 2.4

func _team_badge(c: Vector2, col: Color, letter: String, r: float) -> void:
	draw_circle(c, r, Color(1, 1, 1))
	draw_circle(c, r - 2.0, col)
	draw_string(FONT, c + Vector2(-r * 0.4, r * 0.38), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, int(r * 1.1), Color.WHITE)

func _draw_hud() -> void:
	# scoreboard: badge, name, score, name, badge
	var by := 8.0
	draw_rect(Rect2(10, by, 300, 38), Color(0.04, 0.04, 0.07, 0.93))
	draw_rect(Rect2(10, by, 300, 3), Color(1.0, 0.72, 0.2))
	_team_badge(Vector2(30, by + 22), Color(0.1, 0.75, 0.25), "أ", 11.0)
	draw_string(FONT, Vector2(46, by + 29), "الأخضر", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color.WHITE)
	draw_rect(Rect2(122, by + 6, 66, 28), Color(0.12, 0.12, 0.18))
	draw_string(FONT, Vector2(122, by + 28), "%d - %d" % [score[0], score[1]], HORIZONTAL_ALIGNMENT_CENTER, 66, 24, Color(1, 0.9, 0.4))
	draw_string(FONT, Vector2(196, by + 29), "الأحمر", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color.WHITE)
	_team_badge(Vector2(292, by + 22), Color(0.88, 0.12, 0.1), "ح", 11.0)
	# clock and half
	var m := int(clock / 60.0)
	draw_rect(Rect2(W - 160, by, 150, 38), Color(0.04, 0.04, 0.07, 0.93))
	draw_rect(Rect2(W - 160, by, 150, 3), Color(1.0, 0.72, 0.2))
	draw_string(FONT, Vector2(W - 154, by + 28), "%02d:%02d" % [m, int(clock) % 60], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color.WHITE)
	draw_string(FONT, Vector2(W - 84, by + 25), "الشوط الأول" if m < 45 else "الشوط الثاني", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.8, 0.8, 0.85))
	# bottom bar: LIVE on the left, sponsor in the middle
	draw_rect(Rect2(0, H - 30, W, 30), Color(0.04, 0.04, 0.07, 0.94))
	draw_rect(Rect2(0, H - 30, W, 2), Color(1.0, 0.72, 0.2))
	draw_circle(Vector2(18, H - 14), 5.0, Color(1, 0.1, 0.1, 0.5 + 0.5 * sin(_t * 5.0)))
	draw_string(FONT, Vector2(30, H - 8), "LIVE", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color.WHITE)
	_sponsor(Vector2(W / 2 - 52, H - 14), 1.3)
	# event ticker slides in above the bar
	if _tick_t > 0.0:
		var k := minf(_tick_t * 3.0, 1.0)
		draw_rect(Rect2(10, H - 66 - (1.0 - k) * 20.0, 190, 28), Color(0.95, 0.75, 0.15, 0.95 * k))
		draw_string(FONT, Vector2(18, H - 46 - (1.0 - k) * 20.0), ticker, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.08, 0.06, 0.04, k))
	if _flash > 0.0:
		var k2 := minf(_flash / 3.2 * 3.0, 1.0)
		draw_rect(Rect2(0, H / 2 - 40, W, 80), Color(0, 0, 0, 0.6 * k2))
		draw_string(FONT, Vector2(0, H / 2 + 18), "جــــــوووول!", HORIZONTAL_ALIGNMENT_CENTER, W, 56, Color(1, 0.9, 0.2, k2))
