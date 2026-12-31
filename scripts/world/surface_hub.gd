extends Node3D

signal station_triggered(kind: String)

func _ready() -> void:
	_make_station("shop", Vector3(-6, 0, -4), Color(0.2, 0.75, 0.35), "المتجر")
	_make_station("furnace", Vector3(0, 0, -6), Color(0.95, 0.42, 0.12), "الأفران")
	_make_station("elevator", Vector3(6, 0, -4), Color(0.25, 0.65, 0.98), "المصعد")

func _make_station(kind: String, pos: Vector3, col: Color, _label: String) -> void:
	var root := Node3D.new()
	root.position = pos
	add_child(root)

	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(3.2, 2.2, 3.2)
	mesh.mesh = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 0.4
	mesh.material_override = mat
	mesh.position.y = 1.1
	root.add_child(mesh)

	var area := Area3D.new()
	var shape := CollisionShape3D.new()
	var cs := BoxShape3D.new()
	cs.size = Vector3(4.2, 3.0, 4.2)
	shape.shape = cs
	area.add_child(shape)
	area.position.y = 1.5
	root.add_child(area)
	area.body_entered.connect(func(b):
		if b.is_in_group("player"):
			station_triggered.emit(kind)
	)
