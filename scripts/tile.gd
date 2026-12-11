extends Node3D
## A 3D domino. Long axis is X, face is +Y. Value a on -X, b on +X.

const L := 0.09
const W := 0.045
const H := 0.014

const PIPS := {
	0: [], 1: [[0, 0]], 2: [[-1, -1], [1, 1]], 3: [[-1, -1], [0, 0], [1, 1]],
	4: [[-1, -1], [-1, 1], [1, -1], [1, 1]],
	5: [[-1, -1], [-1, 1], [0, 0], [1, -1], [1, 1]],
	6: [[-1, -1], [0, -1], [1, -1], [-1, 1], [0, 1], [1, 1]],
}

static var _ivory: StandardMaterial3D
static var _ink: StandardMaterial3D
static var _brass: StandardMaterial3D
static var _skin := ""

static func _mat(c: Color, rough: float, metal: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m

func setup(a: int, b: int) -> void:
	var skin_id: String = Profile.equipped("tile")
	if _ivory == null or _skin != skin_id:
		var sk: Dictionary = Profile.tile_skin()
		_skin = skin_id
		_ivory = _mat(sk["body"], 0.35 - float(sk["metal"]) * 0.2, sk["metal"])
		_ink = _mat(sk["pip"], 0.35)
		_brass = _mat(Color(0.72, 0.55, 0.22), 0.3, 0.9)
	var body := BoxMesh.new()
	body.size = Vector3(L - 0.0015, H, W - 0.0015)
	_add(body, _ivory, Vector3.ZERO)
	var line := BoxMesh.new()
	line.size = Vector3(0.0016, 0.0006, W * 0.78)
	_add(line, _ink, Vector3(0, H / 2, 0))
	var pin := CylinderMesh.new()
	pin.top_radius = 0.0028
	pin.bottom_radius = 0.0028
	pin.height = 0.0016
	_add(pin, _brass, Vector3(0, H / 2, 0))
	var dot := CylinderMesh.new()
	dot.top_radius = 0.0042
	dot.bottom_radius = 0.0042
	dot.height = 0.0008
	dot.radial_segments = 12
	for half in [[a, -L / 4], [b, L / 4]]:
		for p in PIPS[half[0]]:
			_add(dot, _ink, Vector3(half[1] + p[0] * 0.0125, H / 2, p[1] * 0.0125))

func _add(mesh: Mesh, mat: Material, pos: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	add_child(mi)
