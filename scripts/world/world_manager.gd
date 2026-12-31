extends Node3D
class_name WorldManager

@export var player_path: NodePath
var chunks: Dictionary = {}
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.seed = 20261231
	_build_surface_floor()
	_generate_initial_chunks()

func _build_surface_floor() -> void:
	var floor_body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80, 1, 80)
	col.shape = box
	floor_body.add_child(col)
	floor_body.position = Vector3(0, -0.5, 0)
	add_child(floor_body)

	var mesh := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(80, 80)
	mesh.mesh = pm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.24, 0.42, 0.22)
	mesh.material_override = mat
	add_child(mesh)

func _generate_initial_chunks() -> void:
	for cx in range(-1, 2):
		for cz in range(-1, 2):
			for cy in range(0, 3):
				_ensure_chunk(Vector2i(cx, cz), cy)

func _ensure_chunk(coord: Vector2i, y_idx: int) -> VoxelChunk:
	var key := "%d_%d_%d" % [coord.x, coord.y, y_idx]
	if chunks.has(key):
		return chunks[key]
	var c := VoxelChunk.new()
	add_child(c)
	c.generate(coord, y_idx, _rng)
	chunks[key] = c
	return c

func damage_voxel_at(world_pos: Vector3, dmg: float) -> Dictionary:
	var cell := Vector3i(floor(world_pos.x), floor(world_pos.y), floor(world_pos.z))
	var cx := int(floor(float(cell.x) / float(VoxelChunk.SIZE_X)))
	var cz := int(floor(float(cell.z) / float(VoxelChunk.SIZE_Z)))
	var cy := int(floor(float(-cell.y - 1) / float(VoxelChunk.SIZE_Y)))
	if cy < 0:
		return {"broken": false}
	var chunk := _ensure_chunk(Vector2i(cx, cz), cy)
	if not chunk.cells.has(cell):
		return {"broken": false}
	var data: Dictionary = chunk.cells[cell]
	data["hp"] = float(data["hp"]) - dmg
	AudioSynth.play_hit()
	if float(data["hp"]) <= 0.0:
		var ore_id := str(data["ore_id"])
		chunk.cells.erase(cell)
		chunk.rebuild_mesh()
		var ore := OreDB.get_ore(ore_id)
		var is_rare := ore != null and ore.is_rare()
		AudioSynth.play_break(is_rare)
		_spawn_debris(Vector3(cell) + Vector3(0.5, 0.5, 0.5), ore.color if ore else Color.GRAY)
		return {"broken": true, "ore_id": ore_id, "pos": Vector3(cell) + Vector3(0.5, 0.5, 0.5)}
	chunk.cells[cell] = data
	chunk.rebuild_mesh()
	return {"broken": false}

func _spawn_debris(pos: Vector3, col: Color) -> void:
	for i in range(6):
		var p := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.18, 0.18, 0.18)
		p.mesh = bm
		var mat := StandardMaterial3D.new()
		mat.albedo_color = col
		mat.emission_enabled = true
		mat.emission = col
		mat.emission_energy_multiplier = 1.2
		p.material_override = mat
		p.position = pos + Vector3(randf_range(-0.3, 0.3), randf_range(0.0, 0.4), randf_range(-0.3, 0.3))
		add_child(p)
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(p, "position", p.position + Vector3(randf_range(-1.2, 1.2), -0.6, randf_range(-1.2, 1.2)), 0.45)
		tw.tween_property(p, "scale", Vector3.ZERO, 0.45)
		tw.chain().tween_callback(p.queue_free)
