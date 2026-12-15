class_name FBSim
extends RefCounted
## Football match simulation in metres. Pitch x: -52.5..52.5 (length), y: -34..34 (width).
## Team 0 (Libya) attacks +x in the first half, team 1 (Egypt) attacks -x; sides swap at half time.
## 4-4-2 shapes that shift with the ball, pressing, passing lanes, tackles, fouls, cards, shots with a
## goalkeeper, corners, throw-ins, goal kicks, free kicks and penalties.

const HL := 52.5
const HW := 34.0
const GOAL_HW := 3.66
const BAR := 2.44
const MATCH_SECONDS := 300.0       # real seconds for 90 game minutes (x18)
const TEMPO := 1.25

signal event(kind: String, d: Dictionary)

var pl: Array = []
var ball = Vector2.ZERO
var bz = 0.0
var bv = Vector2.ZERO
var bvz = 0.0
var owner = -1
var last_touch = -1
var pass_target = -1
var dir = [1.0, -1.0]
var score = [0, 0]
var t = 0.0
var half = 1
var state = "restart"       # play | restart | goal | halftime | fulltime
var restart = {}
var wait = 0.0
var shot = {}               # active shot: {team, speed, penalty, outcome}
var stats = {"pass": 0, "shot": [0, 0], "foul": 0, "corner": 0, "goal": 0, "save": 0, "tackle": 0, "out": 0, "yellow": 0, "pen": 0}
var hold_goal = false       # the controller keeps the match paused after a goal (replay)
var rng = RandomNumberGenerator.new()

const FORM := [Vector2(0.03, 0.5),
	Vector2(0.2, 0.1), Vector2(0.2, 0.37), Vector2(0.2, 0.63), Vector2(0.2, 0.9),
	Vector2(0.42, 0.1), Vector2(0.42, 0.37), Vector2(0.42, 0.63), Vector2(0.42, 0.9),
	Vector2(0.62, 0.38), Vector2(0.62, 0.62)]

func _init(seed_v := 5) -> void:
	rng.seed = seed_v
	for team in 2:
		for k in 11:
			var role = "GK" if k == 0 else ("DF" if k < 5 else ("MF" if k < 9 else "FW"))
			var p = {"team": team, "k": k, "role": role, "home": FORM[k], "pos": Vector2.ZERO, "vel": Vector2.ZERO,
				"maxv": rng.randf_range(7.4, 8.6) if role != "GK" else 6.5, "think": 0.0, "cool": 0.0, "act": "", "act_t": 0.0,
				"yaw": 0.0 if team == 0 else PI, "num": k + 1}
			pl.append(p)
	_to_kickoff(0)

func idx(team: int, k: int) -> int:
	return team * 11 + k

func is_gk(i: int) -> bool:
	return i % 11 == 0

func minute() -> int:
	return int(t * 90.0 / MATCH_SECONDS)

## where a formation slot stands for its team (team-relative u = progress towards the opponent goal)
func home_world(team: int, k: int) -> Vector2:
	var h: Vector2 = FORM[k]
	return Vector2((-HL + h.x * 2.0 * HL) * dir[team], (h.y - 0.5) * 2.0 * HW * 0.92)

func _to_kickoff(team: int) -> void:
	for i in pl.size():
		var p: Dictionary = pl[i]
		var h = home_world(p.team, p.k)
		var u: float = h.x * dir[p.team]
		h.x = -absf(h.x) * dir[p.team] * 0.0 + (-absf(u) * dir[p.team])  # always in own half
		if p.k >= 9 and p.team == team:
			h = Vector2(-1.5 * dir[p.team] * (1.0 if p.k == 9 else 0.0), 0.0) if p.k == 9 else Vector2(-3.0 * dir[p.team], 6.0)
		elif p.team != team:
			h.x = clampf(absf(h.x), 11.0, HL) * -dir[p.team] * -1.0 * -1.0
			h.x = -absf(h.x) * dir[p.team] * -1.0 * -1.0
		p.pos = h
		p.vel = Vector2.ZERO
		p.act = ""
	ball = Vector2.ZERO
	bz = 0.0
	bv = Vector2.ZERO
	bvz = 0.0
	owner = -1
	pass_target = -1
	shot = {}
	var taker = idx(team, 9)
	pl[taker].pos = Vector2(-0.6 * dir[team], 0.0)
	state = "restart"
	restart = {"type": "kickoff", "team": team, "taker": taker, "timer": 2.0, "spot": Vector2.ZERO}
	event.emit("kickoff", {"team": team, "i": taker})

func _team_has_ball() -> int:
	if owner >= 0:
		return pl[owner].team
	return last_touch if last_touch >= 0 else 0

# ------------------------------------------------------------------ main loop

func step(dt_real: float) -> void:
	var dt = dt_real * TEMPO
	match state:
		"play":
			t += dt_real
			_play(dt)
			if half == 1 and t >= MATCH_SECONDS * 0.5:
				_end_half()
			elif half == 2 and t >= MATCH_SECONDS:
				state = "fulltime"
				wait = 12.0
				event.emit("fulltime", {"score": score.duplicate()})
		"restart":
			t += dt_real
			_restart(dt)
		"goal":
			if not hold_goal:
				wait -= dt_real
				_idle_move(dt)
				if wait <= 0.0:
					_to_kickoff(1 - restart.get("scorer", 0))
		"halftime":
			wait -= dt_real
			_idle_move(dt)
			if wait <= 0.0:
				dir = [-dir[0], -dir[1]]
				half = 2
				_to_kickoff(1)
		"fulltime":
			wait -= dt_real
			_idle_move(dt)
			if wait <= 0.0:
				score = [0, 0]
				t = 0.0
				half = 1
				dir = [1.0, -1.0]
				stats = {"pass": 0, "shot": [0, 0], "foul": 0, "corner": 0, "goal": 0, "save": 0, "tackle": 0, "out": 0, "yellow": 0, "pen": 0}
				_to_kickoff(0)

func _end_half() -> void:
	state = "halftime"
	wait = 7.0
	owner = -1
	bv = Vector2.ZERO
	event.emit("halftime", {"score": score.duplicate()})

func _idle_move(dt: float) -> void:
	for p in pl:
		p.vel = p.vel.lerp(Vector2.ZERO, minf(1.0, dt * 3.0))
		p.pos += p.vel * dt

# ------------------------------------------------------------------ play

func _play(dt: float) -> void:
	_ball_physics(dt)
	_control(dt)
	_players(dt)
	_boundaries()

func _ball_physics(dt: float) -> void:
	if owner >= 0:
		var o: Dictionary = pl[owner]
		var f = Vector2(cos(o.yaw_move if o.has("yaw_move") else 0.0), sin(o.yaw_move if o.has("yaw_move") else 0.0))
		ball = o.pos + f * 0.55
		bz = 0.0
		bv = Vector2.ZERO
		return
	ball += bv * dt
	if bz > 0.0 or bvz > 0.0:
		bvz -= 9.8 * dt
		bz += bvz * dt
		if bz <= 0.0:
			bz = 0.0
			if bvz < -2.0:
				bvz = -bvz * 0.5
				bv *= 0.8
			else:
				bvz = 0.0
		bv *= (1.0 - 0.12 * dt)
	else:
		bv *= (1.0 - 0.75 * dt)
		if bv.length() < 0.2:
			bv = Vector2.ZERO

func _take(i: int) -> void:
	owner = i
	last_touch = pl[i].team
	pass_target = -1
	bv = Vector2.ZERO
	bvz = 0.0
	if not shot.is_empty() and shot.team != pl[i].team and is_gk(i):
		pass
	shot = {}
	pl[i].think = rng.randf_range(0.25, 0.6)

func _control(dt: float) -> void:
	for p in pl:
		p.cool = maxf(0.0, p.cool - dt)
		p.act_t = maxf(0.0, p.act_t - dt)
		if p.act_t <= 0.0:
			p.act = ""
	if owner >= 0:
		return
	var speed = bv.length()
	var best = -1
	var bd = 1e9
	for i in pl.size():
		var p: Dictionary = pl[i]
		if p.cool > 0.0 or p.act == "dive_fail":
			continue
		var reach = 1.0 + (0.4 if i == pass_target else 0.0)
		var d: float = p.pos.distance_to(ball)
		if p.act == "dive":
			reach = 2.1
		if d < (reach + (1.0 if is_gk(i) and not shot.is_empty() else 0.0)) and bz < (2.3 if is_gk(i) else 1.0):
			var score_d = d + rng.randf() * 0.5
			if score_d < bd:
				bd = score_d
				best = i
	if best < 0:
		return
	var p: Dictionary = pl[best]
	# a shot reaching the keeper: save or beaten
	if not shot.is_empty() and is_gk(best) and p.team != shot.team:
		var q: float = shot.get("quality", 0.5)
		var chance = clampf(0.95 - (shot.speed - 20.0) * 0.02 - q * 0.35, 0.45, 0.96)
		if shot.get("outcome", "") == "save":
			chance = 1.0
		elif shot.get("outcome", "") == "goal":
			chance = 0.0
		if rng.randf() < chance:
			stats.save += 1
			event.emit("save", {"i": best, "team": p.team})
			last_touch = p.team
			if rng.randf() < 0.45:
				# parried behind: corner
				bv = Vector2(-sign(ball.x) * -1.0 * 0.0, 0.0) + Vector2(sign(ball.x) * 6.0, signf(ball.y if absf(ball.y) > 0.3 else 1.0) * 6.0)
				bvz = 2.0
				shot = {}
				p.cool = 0.8
			else:
				_take(best)
		else:
			p.cool = 0.8   # beaten
		return
	# a fast ball is harder to control
	var tq = clampf(1.15 - speed / 32.0, 0.3, 1.0)
	if best == pass_target:
		tq = minf(1.0, tq + 0.25)
	if rng.randf() < tq:
		var was_team = last_touch
		_take(best)
		if was_team >= 0 and was_team != p.team:
			event.emit("intercept", {"i": best})
	else:
		p.cool = 0.5
		bv = bv.rotated(rng.randf_range(-0.8, 0.8)) * 0.5

func _players(dt: float) -> void:
	var poss = _team_has_ball()
	# who presses: closest outfield opponents to the ball
	var order: Array = []
	for i in pl.size():
		if not is_gk(i):
			order.append([pl[i].pos.distance_to(ball), i])
	order.sort_custom(func(a, b): return a[0] < b[0])
	var press = {}
	var counts = [0, 0]
	for o in order:
		var tm: int = pl[o[1]].team
		if tm != poss and counts[tm] < 2 and o[0] < 28.0:
			press[o[1]] = counts[tm]
			counts[tm] += 1
	# nearest players to a loose ball chase it
	var chaser = -1
	if owner < 0:
		var bd = 1e9
		for i in pl.size():
			var d: float = pl[i].pos.distance_to(ball + bv * 0.4)
			if not is_gk(i) and d < bd and (shot.is_empty()):
				bd = d
				chaser = i
	for i in pl.size():
		var p: Dictionary = pl[i]
		var tgt = _target(i, poss, press, chaser)
		var fac = 0.62
		if i == owner:
			fac = 0.9
		elif press.has(i) or i == chaser or i == pass_target:
			fac = 1.0
		elif p.act == "dive":
			fac = 1.2
		if is_gk(i):
			fac = 1.0 if (not shot.is_empty() and shot.team != p.team) else 0.5
		_move(p, tgt, fac, dt)
	if owner >= 0:
		_owner_think(owner, dt)
		_tackles(dt)
	if not shot.is_empty() and owner < 0:
		_last_shooter = shot.by

func _target(i: int, poss: int, press: Dictionary, chaser: int) -> Vector2:
	var p: Dictionary = pl[i]
	var a: float = dir[p.team]
	var ball_u = ball.x * a
	var own = poss == p.team
	if is_gk(i):
		var gu = -HL + clampf(1.5 + maxf(0.0, ball_u + HL) * 0.035, 1.5, 7.0)
		var gy = clampf(ball.y * 0.14, -4.0, 4.0)
		# shot coming: slide along the line to the predicted crossing point
		if not shot.is_empty() and shot.team != p.team:
			var gx_goal: float = -HL * a
			var dxg = gx_goal - ball.x
			if absf(bv.x) > 1.0 and signf(dxg) == signf(bv.x):
				var tt = dxg / bv.x
				gy = clampf(ball.y + bv.y * tt, -5.5, 5.5)
				if absf(gy - p.pos.y) > 1.3 and tt < 0.7 and p.act != "dive":
					p.act = "dive"
					p.act_t = 1.6
					p.dive_side = signf(gy - p.pos.y)
					event.emit("dive", {"i": i, "side": p.dive_side})
		return Vector2(gu * a, gy)
	if restart.get("type", "") in ["corner"] and state == "restart":
		return _setpiece_target(i)
	var h: Vector2 = FORM[p.k]
	var u = -HL + h.x * 2.0 * HL
	u += ball_u * 0.42
	var y = (h.y - 0.5) * 2.0 * HW * 0.9 + ball.y * 0.26
	if own:
		if p.role == "MF":
			u += 6.0
		elif p.role == "FW":
			u = maxf(u, ball_u + 6.0 + (p.k - 9) * 4.0)
		elif p.role == "DF":
			u += 6.0
	else:
		if p.role == "FW":
			u -= 10.0
		elif p.role == "MF":
			u -= 6.0
		elif p.role == "DF":
			u = minf(u - 4.0, ball_u - 7.0)
	u = clampf(u, -HL + 4.0, HL - 3.0)
	if p.role == "FW" and own:
		y *= 0.8
	var tgt = Vector2(u * a, clampf(y, -HW + 2.0, HW - 2.0))
	if i == chaser:
		return ball + bv * 0.35
	if i == pass_target:
		return ball + bv * minf(0.8, ball.distance_to(pl[i].pos) / maxf(bv.length(), 4.0))
	if press.has(i):
		if owner >= 0:
			var op: Vector2 = pl[owner].pos
			var goal_side = Vector2(-HL * dir[p.team] * -1.0, 0.0)
			# close down the carrier from the goal side
			var to_goal: Vector2 = (Vector2(-HL * a, 0.0) - op).normalized()
			return op + to_goal * (0.8 if press[i] == 0 else 4.0)
		return ball
	if own and owner >= 0 and i != owner:
		# supporting runs: spread around the ball in the attacking direction
		var oi: Dictionary = pl[owner]
		var d: float = p.pos.distance_to(oi.pos)
		if p.role != "DF" and d < 26.0 and p.role == "MF":
			tgt.x += a * 3.0
	return tgt

func _setpiece_target(i: int) -> Vector2:
	var p: Dictionary = pl[i]
	var team: int = restart.team
	var a: float = dir[team]
	if p.team == team:
		if p.role == "FW" or (p.role == "MF" and p.k < 7) or (p.role == "DF" and p.k < 3):
			var slot = float(p.k) * 2.3 - 8.0
			return Vector2((HL - 9.0 - absf(fmod(slot, 4.0))) * a, fmod(slot * 1.6, 9.0))
		return home_world(p.team, p.k) * Vector2(0.7, 1.0)
	if p.role == "GK":
		return Vector2((HL - 2.0) * a, 0.0) * 1.0
	var slot2 = float(p.k) * 2.1 - 7.0
	return Vector2((HL - 7.0 - absf(fmod(slot2, 3.5))) * a, fmod(slot2 * 1.5, 8.0))

func _move(p: Dictionary, tgt: Vector2, fac: float, dt: float) -> void:
	var d = tgt - p.pos
	var spd: float = p.maxv * fac
	var want = d.normalized() * minf(spd, d.length() * 2.5)
	p.vel = p.vel.lerp(want, minf(1.0, dt * 5.0))
	if p.act == "dive":
		p.vel = Vector2(0.0, p.get("dive_side", 1.0) * 5.5)
	p.pos += p.vel * dt
	p.pos.x = clampf(p.pos.x, -HL - 3.0, HL + 3.0)
	p.pos.y = clampf(p.pos.y, -HW - 3.0, HW + 3.0)
	if p.vel.length() > 0.8:
		p.yaw_move = p.vel.angle()

# ------------------------------------------------------------------ the ball carrier

func _opp_dist(pos: Vector2, team: int) -> float:
	var m = 1e9
	for p in pl:
		if p.team != team:
			m = minf(m, p.pos.distance_to(pos))
	return m

func _seg_clear(a: Vector2, b: Vector2, team: int) -> float:
	var m = 99.0
	var ab = b - a
	var l2 = maxf(ab.length_squared(), 0.01)
	for p in pl:
		if p.team != team:
			var t2 = clampf((p.pos - a).dot(ab) / l2, 0.0, 1.0)
			m = minf(m, p.pos.distance_to(a + ab * t2))
	return m

func _owner_think(i: int, dt: float) -> void:
	var p: Dictionary = pl[i]
	p.think -= dt
	var a: float = dir[p.team]
	var goal_c = Vector2(HL * a, 0.0)
	var dg = p.pos.distance_to(goal_c)
	var nd = _opp_dist(p.pos, p.team)
	var pressed = nd < 2.4
	# dribble toward goal
	var tgt = goal_c
	if dg > 30.0:
		tgt = p.pos + Vector2(a * 12.0, -signf(p.pos.y) * 3.0)
	_move(p, tgt, 0.9, dt)
	if p.think > 0.0 and not (pressed and p.think > 0.5):
		return
	p.think = rng.randf_range(0.9, 2.1) if not pressed else rng.randf_range(0.25, 0.6)
	if p.role == "DF" and pressed and p.pos.x * a < -26.0 and rng.randf() < 0.5:
		_clear(i)
		return
	# shoot?
	var shoot_p = 0.0
	if dg < 30.0 and absf(p.pos.y) < 24.0:
		shoot_p = pow(clampf((30.0 - dg) / 30.0, 0.0, 1.0), 0.7) * 0.85 + (0.1 if pressed else 0.0)
		if p.role == "DF":
			shoot_p *= 0.25
		if _seg_clear(p.pos, goal_c, p.team) < 1.2:
			shoot_p *= 0.5
	if rng.randf() < shoot_p:
		_shoot(i, false)
		return
	# pass options
	var best = -1
	var best_s = -99.0
	for j in range(p.team * 11, p.team * 11 + 11):
		if j == i:
			continue
		var q: Dictionary = pl[j]
		var d: float = q.pos.distance_to(p.pos)
		if d < 5.0 or d > 42.0:
			continue
		var fwd = (q.pos.x - p.pos.x) * a
		var open = minf(_opp_dist(q.pos, p.team), 8.0)
		var lane = minf(_seg_clear(p.pos, q.pos, p.team), 5.0)
		var s = fwd * 0.07 + open * 0.25 + lane * 0.5 - d * 0.02 + rng.randf() * 0.9
		if is_gk(j):
			s -= 2.5 if not (pressed and p.role == "DF") else 0.2
		if (q.pos.x * a) > 38.0 and absf(q.pos.y) < 14.0:
			s += 0.8
		if s > best_s:
			best_s = s
			best = j
	var want_pass = pressed or (best >= 0 and best_s > 3.2) or rng.randf() < 0.12
	if p.role == "DF" and dg > 60.0 and rng.randf() < 0.55:
		want_pass = true
	if best >= 0 and want_pass:
		_pass(i, best)
	elif pressed and best >= 0:
		_pass(i, best)

func _kick_dir_error(sigma: float) -> float:
	return rng.randfn(0.0, sigma)

func _pass(i: int, j: int) -> void:
	var p: Dictionary = pl[i]
	var q: Dictionary = pl[j]
	var d: float = q.pos.distance_to(p.pos)
	var v = clampf(7.0 + d * 0.95, 9.0, 22.0)
	var lead: Vector2 = q.pos + q.vel * (d / v) * 0.7
	var pressure = 1.0 if _opp_dist(p.pos, p.team) < 2.5 else 0.0
	var ang = (lead - p.pos).angle() + _kick_dir_error(0.03 + d * 0.0032 + pressure * 0.09)
	var lofted = d > 24.0 or (_seg_clear(p.pos, q.pos, p.team) < 1.6 and rng.randf() < 0.6)
	_release(i)
	bv = Vector2(cos(ang), sin(ang)) * (v * (0.85 if lofted else 1.0))
	if lofted:
		bvz = clampf(d * 0.2, 3.0, 9.0)
	pass_target = j
	stats.pass += 1
	p.cool = 0.6
	event.emit("pass", {"i": i, "to": j, "lofted": lofted, "dist": d})

func _release(i: int) -> void:
	var p: Dictionary = pl[i]
	last_touch = p.team
	owner = -1
	ball = p.pos + Vector2(cos(p.get("yaw_move", 0.0)), sin(p.get("yaw_move", 0.0))) * 0.6

func _shoot(i: int, penalty: bool, forced := "") -> void:
	var p: Dictionary = pl[i]
	var a: float = dir[p.team]
	var goal_c = Vector2(HL * a, 0.0)
	var dg = p.pos.distance_to(goal_c)
	var pressure = 1.0 if _opp_dist(p.pos, p.team) < 2.5 else 0.0
	var ty = rng.randf_range(-3.0, 3.0)
	if forced == "miss":
		ty = signf(rng.randf() - 0.5) * 5.5
	var aim = Vector2(goal_c.x, ty)
	var sigma = 0.05 + dg * 0.0085 + pressure * 0.05
	if penalty:
		sigma = 0.006
	var ang = (aim - p.pos).angle() + _kick_dir_error(sigma)
	var sp = rng.randf_range(20.0, 28.0)
	_release(i)
	ball = p.pos + (aim - p.pos).normalized() * 0.6
	bv = Vector2(cos(ang), sin(ang)) * sp
	bvz = rng.randf_range(0.5, 3.2) if forced != "miss" else 6.5
	if dg > 20.0 and not penalty:
		bvz += 1.2
	shot = {"team": p.team, "speed": sp, "quality": clampf(1.0 - dg / 30.0 + (0.0 if pressure > 0.0 else 0.25) - sigma * 4.0, 0.0, 1.0), "outcome": forced, "pen": penalty, "by": i}
	stats.shot[p.team] += 1
	p.act = "kick"
	p.act_t = 0.5
	p.cool = 0.8
	pass_target = -1
	event.emit("shot", {"i": i, "dist": dg, "penalty": penalty})

# ------------------------------------------------------------------ duels

func _tackles(dt: float) -> void:
	if owner < 0:
		return
	var o: Dictionary = pl[owner]
	for j in pl.size():
		var q: Dictionary = pl[j]
		if q.team == o.team or q.cool > 0.0 or is_gk(j) and q.pos.distance_to(o.pos) > 2.0:
			continue
		if q.pos.distance_to(o.pos) < 1.9:
			q.cool = rng.randf_range(0.6, 1.1)
			var r = rng.randf()
			if r < 0.42:
				stats.tackle += 1
				event.emit("tackle", {"i": j, "victim": owner, "won": true})
				_release(owner)
				bv = (o.pos - q.pos).normalized().rotated(rng.randf_range(-1.2, 1.2)) * rng.randf_range(2.5, 5.0)
				o.cool = 0.8
				q.act = "tackle"
				q.act_t = 1.2
				return
			elif r < 0.6:
				_foul(j, owner)
				return

func _foul(j: int, victim: int) -> void:
	var f: Dictionary = pl[j]
	var v: Dictionary = pl[victim]
	stats.foul += 1
	var spot: Vector2 = v.pos
	var card = ""
	if rng.randf() < 0.22:
		card = "yellow"
		stats.yellow += 1
	event.emit("foul", {"i": j, "victim": victim, "card": card})
	if card != "":
		event.emit("card", {"i": j})
	owner = -1
	bv = Vector2.ZERO
	var a: float = dir[v.team]
	var pen: bool = spot.x * a > HL - 16.5 and absf(spot.y) < 20.16
	var taker = _best_taker(v.team, spot)
	state = "restart"
	if pen:
		stats.pen += 1
		spot = Vector2((HL - 11.0) * a, 0.0)
		restart = {"type": "penalty", "team": v.team, "taker": idx(v.team, 10), "timer": 3.2, "spot": spot}
		event.emit("penalty", {"team": v.team})
	else:
		restart = {"type": "freekick", "team": v.team, "taker": taker, "timer": 2.0, "spot": spot}
		event.emit("freekick", {"team": v.team, "i": taker})
	f.act = "tackle"
	f.act_t = 1.0
	v.act = "fall"
	v.act_t = 1.6
	ball = spot
	last_touch = v.team

func _best_taker(team: int, spot: Vector2) -> int:
	var best = idx(team, 5)
	var bd = 1e9
	for k in range(1, 11):
		var j = idx(team, k)
		var d: float = pl[j].pos.distance_to(spot)
		if d < bd:
			bd = d
			best = j
	return best

# ------------------------------------------------------------------ boundaries

func _boundaries() -> void:
	if owner >= 0:
		# carrier steps over a line: restart for the opponents
		var o: Dictionary = pl[owner]
		if absf(o.pos.y) > HW + 0.5 or absf(o.pos.x) > HL + 0.5:
			_out(o.team, o.pos)
		return
	# goal?
	if absf(ball.x) >= HL:
		var side = signf(ball.x)
		if absf(ball.y) <= GOAL_HW and bz <= BAR:
			var scoring = 0 if dir[0] == side else 1
			_goal(scoring)
			return
		var att_team = 0 if dir[0] == side else 1     # team attacking this end
		if not shot.is_empty() and shot.team == att_team:
			event.emit("miss", {"i": shot.by, "team": att_team})
			shot = {}
		if last_touch == att_team:
			_restart_start("goalkick", 1 - att_team, Vector2((HL - 5.5) * side, 0.0))
			stats.out += 1
			event.emit("goalkick", {"team": 1 - att_team})
		else:
			var cy = signf(ball.y) if absf(ball.y) > 0.1 else 1.0
			_restart_start("corner", att_team, Vector2((HL - 0.4) * side, cy * (HW - 0.4)))
			stats.corner += 1
			event.emit("corner", {"team": att_team})
		return
	if absf(ball.y) >= HW:
		var spot = Vector2(clampf(ball.x, -HL + 2.0, HL - 2.0), signf(ball.y) * (HW - 0.3))
		stats.out += 1
		_out_ball(spot)

func _out(team: int, pos: Vector2) -> void:
	_release(owner)
	ball = pos
	_out_ball(Vector2(clampf(pos.x, -HL + 2.0, HL - 2.0), clampf(pos.y, -HW + 0.3, HW - 0.3)))

func _out_ball(spot: Vector2) -> void:
	var team = 1 - last_touch if last_touch >= 0 else 0
	_restart_start("throwin", team, spot)
	event.emit("throwin", {"team": team})

func _restart_start(kind: String, team: int, spot: Vector2) -> void:
	state = "restart"
	owner = -1
	shot = {}
	pass_target = -1
	bv = Vector2.ZERO
	bvz = 0.0
	bz = 0.0
	ball = spot
	var taker = idx(team, 0) if kind == "goalkick" else _best_taker(team, spot)
	if kind == "corner":
		taker = idx(team, 8 if spot.y > 0.0 else 5)
	restart = {"type": kind, "team": team, "taker": taker, "timer": 1.8 if kind != "corner" else 2.6, "spot": spot}

func _goal(team: int) -> void:
	score[team] += 1
	stats.goal += 1
	state = "goal"
	wait = 5.0
	owner = -1
	shot = {}
	restart = {"scorer": team}
	bv = bv * 0.2
	event.emit("goal", {"team": team, "i": last_touch_player(team), "score": score.duplicate()})

var _last_shooter = -1
func last_touch_player(team: int) -> int:
	return _last_shooter if _last_shooter >= 0 else idx(team, 9)

# ------------------------------------------------------------------ restarts

func _restart(dt: float) -> void:
	var r = restart
	var taker: int = r.taker
	var spot: Vector2 = r.spot
	r.timer -= dt
	var tk: Dictionary = pl[taker]
	var poss: int = r.team
	last_touch = poss
	owner = -1
	if r.type != "kickoff":
		ball = spot
	else:
		ball = Vector2.ZERO
	for i in pl.size():
		var p: Dictionary = pl[i]
		var tgt: Vector2
		if i == taker:
			tgt = spot - Vector2(cos(0.0), 0.0) * 0.0 + (Vector2(-1.2 * dir[p.team], 0.0) if r.type == "kickoff" else (spot + (Vector2(0, -1.2 * signf(spot.y if spot.y != 0 else 1.0)) if r.type == "throwin" else Vector2(-1.2 * dir[p.team], 0.0))) - spot)
		elif r.type == "kickoff":
			var h = home_world(p.team, p.k)
			var u: float = h.x * dir[p.team]
			var uu = -absf(u)
			if p.team != r.team:
				uu = minf(uu, -11.0)
			if p.k == 10 and p.team == r.team:
				uu = -3.0
			tgt = Vector2(uu * dir[p.team], h.y)
		elif r.type == "corner":
			tgt = _setpiece_target(i)
		elif r.type == "penalty":
			var side = signf(spot.x)
			if is_gk(i) and p.team != r.team:
				tgt = Vector2((HL - 0.6) * side, 0.0)
			else:
				tgt = Vector2((HL - 20.0) * side - (i % 5) * 2.0 * side, -12.0 + (i % 12) * 2.2)
		else:
			tgt = _target(i, poss, {}, -1)
			if r.type == "throwin" or r.type == "freekick":
				# keep a little distance from the ball for the defending side
				if p.team != r.team and p.pos.distance_to(spot) < 6.0:
					tgt = p.pos + (p.pos - spot).normalized() * 3.0
		_move(p, tgt, 0.9 if i == taker else 0.7, dt)
	if r.timer > 0.0:
		return
	if r.type == "kickoff":
		_kick_off(taker)
	elif r.type == "penalty":
		_penalty(taker)
	else:
		_set_piece_kick(r, taker)

func _kick_off(taker: int) -> void:
	state = "play"
	var team: int = pl[taker].team
	var mate = idx(team, 6)
	owner = taker
	_pass(taker, mate)

func _penalty(taker: int) -> void:
	state = "play"
	owner = taker
	_last_shooter = taker
	var r = rng.randf()
	var forced = "goal" if r < 0.74 else ("save" if r < 0.9 else "miss")
	event.emit("penalty_taken", {"i": taker})
	_shoot(taker, true, forced)

func _set_piece_kick(r: Dictionary, taker: int) -> void:
	state = "play"
	owner = taker
	var p: Dictionary = pl[taker]
	var team: int = p.team
	var a: float = dir[team]
	if r.type == "corner":
		var tgt = Vector2((HL - 8.0) * a, rng.randf_range(-5.0, 5.0))
		var best = -1
		var bd = 1e9
		for k in range(1, 11):
			var j = idx(team, k)
			var d: float = pl[j].pos.distance_to(tgt)
			if d < bd:
				bd = d
				best = j
		var ang = (pl[best].pos - p.pos).angle() + _kick_dir_error(0.05)
		var dd: float = pl[best].pos.distance_to(p.pos)
		_release(taker)
		bv = Vector2(cos(ang), sin(ang)) * clampf(dd * 0.9 + 5.0, 12.0, 21.0)
		bvz = clampf(dd * 0.2, 4.0, 8.0)
		pass_target = best
		event.emit("pass", {"i": taker, "to": best, "lofted": true, "dist": dd})
	elif r.type == "goalkick":
		var to = idx(team, 2 + rng.randi() % 3) if rng.randf() < 0.45 else idx(team, 6 + rng.randi() % 3)
		_pass(taker, to)
	elif r.type == "freekick":
		var dg: float = p.pos.distance_to(Vector2(HL * a, 0.0))
		if dg < 28.0 and rng.randf() < 0.55:
			_last_shooter = taker
			_shoot(taker, false)
		else:
			var best2 = _pick_target(taker)
			_pass(taker, best2)
	else:
		_pass(taker, _pick_target(taker, 16.0))

func _pick_target(i: int, maxd := 40.0) -> int:
	var p: Dictionary = pl[i]
	var best = -1
	var bs = -99.0
	for j in range(p.team * 11 + 1, p.team * 11 + 11):
		if j == i:
			continue
		var d: float = pl[j].pos.distance_to(p.pos)
		if d < 4.0 or d > maxd:
			continue
		var s = minf(_opp_dist(pl[j].pos, p.team), 8.0) - d * 0.05 + rng.randf()
		if s > bs:
			bs = s
			best = j
	if best < 0:
		best = idx(p.team, 6)
	return best

func _clear(i: int) -> void:
	var p: Dictionary = pl[i]
	var a: float = dir[p.team]
	var side = signf(p.pos.y) if absf(p.pos.y) > 3.0 else (1.0 if rng.randf() < 0.5 else -1.0)
	var aim = Vector2(p.pos.x + a * rng.randf_range(24.0, 38.0), side * rng.randf_range(20.0, 36.0))
	var ang = (aim - p.pos).angle() + _kick_dir_error(0.08)
	_release(i)
	bv = Vector2(cos(ang), sin(ang)) * rng.randf_range(15.0, 21.0)
	bvz = rng.randf_range(5.0, 8.0)
	pass_target = -1
	p.cool = 0.8
	event.emit("clear", {"i": i})
