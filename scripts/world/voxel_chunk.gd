extends Node3D
class_name VoxelChunk

const SIZE_X := 8
const SIZE_Z := 8
const SIZE_Y := 12
const MAX_DEPTH := 60

var chunk_coord: Vector2i
var y_index: int
var cells: Dictionary = {}
var mesh_instance: MeshInstance3D
var body: StaticBody3D
var col_shape: CollisionShape3D

func _ready() -> void:
	mesh_instance = MeshInstance3D.new()
	add_child(mesh_instance)
	body = StaticBody3D.new()
	body.set_meta("chunk", self)
	add_child(body)
	col_shape = CollisionShape3D.new()
	body.add_child(col_shape)

func generate(coord: Vector2i, y_idx: int, rng: RandomNumberGenerator) -> void:
	chunk_coord = coord
	y_index = y_idx
	cells.clear()

	for lx in range(SIZE_X):
		for lz in range(SIZE_Z):
			for ly in range(SIZE_Y):
				var wx := coord.x * SIZE_X + lx
				var wz := coord.y * SIZE_Z + lz
				var wy := -(y_idx * SIZE_Y + ly + 1)
				var depth := -wy
				if depth > MAX_DEPTH:
					continue
				if abs(wx) <= 1 and abs(wz) <= 1 and depth <= 4:
					continue
				var ore := OreDB.roll_ore_for_depth(depth, rng)
				var hp := ore.hardness * (1.0 + float(depth) * 0.03)
				cells[Vector3i(wx, wy, wz)] = {
					"ore_id": ore.id,
					"hp": hp,
					"max_hp": hp,
					"depth": depth
				}
	rebuild_mesh()

func rebuild_mesh() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var box := BoxMesh.new()
	box.size = Vector3.ONE

	for key in cells.keys():
		var pos: Vector3i = key
		var data: Dictionary = cells[key]
		var ore := OreDB.get_ore(str(data.get("ore_id", "coal")))
		var mat := StandardMaterial3D.new()
		var depth: int = int(data.get("depth", 1))
		var layer_tint := Color(0.55, 0.50, 0.45).lerp(Color(0.14, 0.12, 0.24), clamp(float(depth) / 60.0, 0.0, 1.0))
		mat.albedo_color = (ore.color if ore else Color.GRAY).lerp(layer_tint, 0.28)
		if ore and ore.emissive_strength > 0.0:
			mat.emission_enabled = true
			mat.emission = ore.color
			mat.emission_energy_multiplier = ore.emissive_strength * 0.45
		var hp_ratio := float(data["hp"]) / max(0.01, float(data["max_hp"]))
		if hp_ratio < 0.99:
			mat.albedo_color = mat.albedo_color.darkened((1.0 - hp_ratio) * 0.55)

		var xform := Transform3D(Basis(), Vector3(pos) + Vector3(0.5, 0.5, 0.5))
		st.append_from(box, 0, xform)

		var cell_mesh := MeshInstance3D.new()
		cell_mesh.mesh = BoxMesh.new()
		cell_mesh.mesh.size = Vector3(0.98, 0.98, 0.98)
		cell_mesh.material_override = mat
		cell_mesh.position = Vector3(pos) + Vector3(0.5, 0.5, 0.5)
		cell_mesh.name = "cell_%d_%d_%d" % [pos.x, pos.y, pos.z]
		add_child(cell_mesh)

	for child in get_children():
		if child != mesh_instance and child != body and child.name.begins_with("cell_"):
			child.queue_free()

	var shape := BoxShape3D.new()
	shape.size = Vector3(SIZE_X, SIZE_Y, SIZE_Z)
	col_shape.shape = shape
	body.position = Vector3(
		chunk_coord.x * SIZE_X + SIZE_X * 0.5,
		-(y_index * SIZE_Y + SIZE_Y * 0.5),
		chunk_coord.y * SIZE_Z + SIZE_Z * 0.5
	)
