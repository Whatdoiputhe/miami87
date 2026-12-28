extends Node3D
## Builds the gray-box test street: a straight 120 m block running along Z.

const LENGTH := 120.0
const ROAD_WIDTH := 9.0
const SIDEWALK_WIDTH := 4.0
## Low enough for the player's capsule to walk over without a step-up routine.
const CURB := 0.08

const ROAD := Color(0.33, 0.33, 0.35)
const PAVEMENT := Color(0.62, 0.62, 0.63)
const LINE := Color(0.85, 0.85, 0.82)
const TRUNK := Color(0.5, 0.48, 0.46)
const FROND := Color(0.45, 0.5, 0.46)
const CAR := Color(0.55, 0.57, 0.62)
const GLASS := Color(0.22, 0.23, 0.26)

var _materials := {}


func _ready() -> void:
	_box(Vector3(0, -0.5, 0), Vector3(60, 1, LENGTH), ROAD)
	for side: float in [-1.0, 1.0]:
		var x := side * (ROAD_WIDTH + SIDEWALK_WIDTH) / 2.0
		_box(Vector3(x, CURB / 2.0, 0), Vector3(SIDEWALK_WIDTH, CURB, LENGTH), PAVEMENT)
		_buildings(side)
		for i in 9:
			_palm(Vector3(side * (ROAD_WIDTH / 2.0 + 0.7), CURB, -52.0 + i * 13.0))
	for i in 24:
		_box(Vector3(0, 0.005, -57.5 + i * 5.0), Vector3(0.15, 0.01, 2.2), LINE, false)
	for i in 8:
		_box(Vector3(-3.85 + i * 1.1, 0.006, 30), Vector3(0.55, 0.012, 3), LINE, false)
	for spot: Vector2 in [Vector2(3.4, 20), Vector2(3.4, -8), Vector2(-3.4, 6), Vector2(-3.4, -26)]:
		_car(Vector3(spot.x, 0, spot.y))
	# Walls that close off both ends of the block.
	for end: float in [-1.0, 1.0]:
		_box(Vector3(0, 1.5, end * (LENGTH / 2.0 - 0.5)), Vector3(ROAD_WIDTH + SIDEWALK_WIDTH * 2.0, 3, 1), PAVEMENT)


func _buildings(side: float) -> void:
	var heights := [7.0, 11.0, 5.0, 9.0, 14.0, 6.0]
	var face := ROAD_WIDTH / 2.0 + SIDEWALK_WIDTH
	for i in heights.size():
		var height: float = heights[i if side > 0.0 else heights.size() - 1 - i]
		var z := -50.0 + i * 20.0
		var shade := 0.68 + 0.05 * float((i + int(side > 0.0)) % 3)
		_box(Vector3(side * (face + 5.0), height / 2.0, z), Vector3(10, height, 20), Color(shade, shade, shade + 0.01))
		_box(Vector3(side * (face - 0.03), 1.3, z), Vector3(0.1, 2.4, 1.6), GLASS, false)
		var row := 4.0
		while row < height - 1.0:
			_box(Vector3(side * (face - 0.03), row, z), Vector3(0.1, 1.2, 16), GLASS, false)
			row += 3.0


func _palm(base: Vector3) -> void:
	_box(base + Vector3(0, 2.6, 0), Vector3(0.28, 5.2, 0.28), TRUNK)
	for i in 6:
		var frond := _box(base + Vector3(0, 5.2, 0), Vector3(0.35, 0.06, 2.0), FROND, false)
		frond.rotation = Vector3(-0.35, TAU * i / 6.0, 0)
		frond.position += frond.basis.z * 1.0


func _car(base: Vector3) -> void:
	_box(base + Vector3(0, 0.6, 0), Vector3(1.8, 0.6, 4.4), CAR)
	_box(base + Vector3(0, 1.15, 0.2), Vector3(1.55, 0.5, 2.1), GLASS)
	for x: float in [-0.85, 0.85]:
		for z: float in [-1.4, 1.4]:
			_box(base + Vector3(x, 0.32, z), Vector3(0.22, 0.64, 0.64), GLASS, false)


func _box(at: Vector3, size: Vector3, color: Color, solid := true) -> MeshInstance3D:
	if not _materials.has(color):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = 0.95
		_materials[color] = material
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = _materials[color]
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = at
	add_child(instance)
	if solid:
		var shape := BoxShape3D.new()
		shape.size = size
		var collision := CollisionShape3D.new()
		collision.shape = shape
		var body := StaticBody3D.new()
		body.add_child(collision)
		instance.add_child(body)
	return instance
