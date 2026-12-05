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
	# opening: the highest double on the table, else the heaviest tile
	var best := -1
	for p in 4:
		for t in hands[p]:
			var s: int = t.x + t.y + (100 if t.x == t.y else 0)
			if s > best:
				best = s
				opener = t
				turn = p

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
