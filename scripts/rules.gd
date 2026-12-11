extends RefCounted
## Pure domino rules (double six, 4 players, no boneyard).

var hands: Array = []
var chain: Array = []   # each: [tile, side] in play order
var left_end := -1
var right_end := -1
var turn := 0
var passes := 0
var winner := -1
var over := false
var out := [false, false, false, false]   # eliminated seats (kept between rounds)
var sleeve: Array = [null, null, null, null]   # tile hidden by each seat
var opener = null
var starter := -1        # winner of the last round; they open (clockwise from them)
var scores := [0, 0, 0, 0]
var target := 100        # first to reach it wins the match
var last_gain := 0       # points the last finished round gave its winner

func active() -> int:
	return out.count(false)

func _advance() -> void:
	for i in 4:
		turn = (turn + 1) % 4
		if not out[turn]:
			return

## Cheat: hide a tile up the sleeve (once per round, never the last or the opener).
func hide_tile(p: int, t: Vector2i) -> bool:
	if over or out[p] or sleeve[p] != null or hands[p].size() < 2 or not hands[p].has(t):
		return false
	if chain.is_empty() and t == opener:
		return false
	hands[p].erase(t)
	sleeve[p] = t
	return true

func deal(seed_value: int = -1) -> void:
	var rng := RandomNumberGenerator.new()
	if seed_value >= 0:
		rng.seed = seed_value
	else:
		rng.randomize()
	var deck: Array = []
	for a in 7:
		for b in range(a, 7):
			deck.append(Vector2i(a, b))
	for i in range(deck.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = deck[i]
		deck[i] = deck[j]
		deck[j] = t
	hands = []
	for p in 4:
		hands.append([] if out[p] else deck.slice(p * 7, p * 7 + 7))
	chain = []
	left_end = -1
	right_end = -1
	passes = 0
	winner = -1
	over = false
	sleeve = [null, null, null, null]
	# Libyan opening: the starter (last round's winner) must open with a double.
	# Without one the turn moves clockwise to the next seat that holds a double.
	var first := starter if starter >= 0 and not out[starter] else rng.randi_range(0, 3)
	while out[first]:
		first = (first + 1) % 4
	opener = null
	for k in 4:
		var p := (first + k) % 4
		if out[p]:
			continue
		var best_d := -1
		for t in hands[p]:
			if t.x == t.y and t.x > best_d:
				best_d = t.x
				opener = t
		if opener != null:
			turn = p
			return
	# nobody holds a double (only with seats missing): heaviest tile of the starter
	var best := -1
	turn = first
	for t in hands[first]:
		if t.x + t.y > best:
			best = t.x + t.y
			opener = t

## Adds the round's points to the winner: the pips left in every other hand.
func award() -> int:
	last_gain = 0
	if winner < 0:
		return 0
	for p in 4:
		if p != winner:
			last_gain += pips(p)
			if sleeve[p] != null:
				last_gain += sleeve[p].x + sleeve[p].y
	scores[winner] += last_gain
	starter = winner
	return last_gain

## Seat that has reached the target, or -1.
func match_winner() -> int:
	var best := -1
	for p in 4:
		if scores[p] >= target and (best < 0 or scores[p] > scores[best]):
			best = p
	return best

## Sides (-1 left, 1 right) where the tile fits.
func sides_for(t: Vector2i) -> Array:
	if chain.is_empty():
		return [1] if t == opener else []
	var out: Array = []
	if t.x == left_end or t.y == left_end:
		out.append(-1)
	if t.x == right_end or t.y == right_end:
		out.append(1)
	return out

func can_play(p: int) -> bool:
	for t in hands[p]:
		if not sides_for(t).is_empty():
			return true
	return false

## Returns [inner, outer] pips of the placed tile.
func play(t: Vector2i, side: int) -> Array:
	assert(not over and hands[turn].has(t) and sides_for(t).has(side))
	var inner := t.x
	var outer := t.y
	if chain.is_empty():
		left_end = t.x
		right_end = t.y
	else:
		var end := left_end if side < 0 else right_end
		if t.x != end:
			inner = t.y
			outer = t.x
		if side < 0:
			left_end = outer
		else:
			right_end = outer
	hands[turn].erase(t)
	chain.append([t, side])
	passes = 0
	if hands[turn].is_empty():
		over = true
		winner = turn
	else:
		_advance()
	return [inner, outer]

func pass_turn() -> void:
	assert(not over and not can_play(turn))
	passes += 1
	if passes >= active():
		over = true
		var best := 999
		for p in 4:
			if out[p]:
				continue
			var s := pips(p)
			if s < best:
				best = s
				winner = p
			elif s == best:
				winner = -1
	else:
		_advance()

func pips(p: int) -> int:
	var s := 0
	for t in hands[p]:
		s += t.x + t.y
	return s

## Simple AI: dump heavy tiles, doubles first. Returns [] when it must pass.
func ai_choice() -> Array:
	var best: Array = []
	var score := -1
	for t in hands[turn]:
		for side in sides_for(t):
			var s: int = t.x + t.y + (8 if t.x == t.y else 0)
			if s > score:
				score = s
				best = [t, side]
	return best
