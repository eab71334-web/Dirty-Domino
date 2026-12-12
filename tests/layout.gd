extends Node
## The chain must never overlap itself or leave the table, however it grows.

func _rect(c: Vector3, h: Vector3, along: float, across: float) -> PackedVector2Array:
	var f := Vector2(h.x, h.z) * along / 2.0
	var s := Vector2(-h.z, h.x) * across / 2.0
	var m := Vector2(c.x, c.z)
	return PackedVector2Array([m - f - s, m + f - s, m + f + s, m - f + s])

const Tile := preload("res://scripts/tile.gd")

func _ready() -> void:
	var Main = load("res://scripts/main.gd")
	var main = Main.new()
	var fails := 0
	var worst_x := 0.0
	var worst_z := 0.0
	var rng := RandomNumberGenerator.new()
	for round in 200:
		rng.seed = round
		var rects: Array = []
		var first_double := rng.randf() < 0.5
		var length: float = Tile.W if first_double else Tile.L
		# first tile
		var cur := {}
		cur[-1] = {"pos": Vector3(-length / 2 - 0.004, 0, -0.05), "heading": Vector3(-1, 0, 0), "sz": -1.0, "turns": 0, "across": Tile.L if first_double else Tile.W}
		cur[1] = {"pos": Vector3(length / 2 + 0.004, 0, -0.05), "heading": Vector3(1, 0, 0), "sz": 1.0, "turns": 0, "across": Tile.L if first_double else Tile.W}
		rects.append(_rect(Vector3(0, 0, -0.05), Vector3(1, 0, 0), length, Tile.L if first_double else Tile.W))
		var side := 1
		for k in 27:
			var dbl := rng.randf() < 0.2
			var l: float = Tile.W if dbl else Tile.L
			var st: Array = main._step(cur[side], l, Tile.L if dbl else Tile.W)
			var along := l
			var across := Tile.L if dbl else Tile.W
			var r := _rect(st[0], st[1], along, across)
			for q in rects:
				var inter := Geometry2D.intersect_polygons(Geometry2D.offset_polygon(r, -0.002)[0] if not Geometry2D.offset_polygon(r, -0.002).is_empty() else r, q)
				if not inter.is_empty():
					if fails < 3:
						print("OVERLAP round ", round, " tile ", k, " side ", side, " c=", st[0], " h=", st[1], " dbl=", dbl, " cursor=", cur[side])
					fails += 1
					break
			rects.append(r)
			for pt in r:
				worst_x = maxf(worst_x, absf(pt.x))
				worst_z = maxf(worst_z, absf(pt.y + 0.05))
			side = -side if rng.randf() < 0.8 else side
	print("LAYOUT worst_x=", worst_x, " worst_z=", worst_z)
	print("RESULT fails=", fails)
	get_tree().quit()
