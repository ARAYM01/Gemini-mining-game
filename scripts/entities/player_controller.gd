extends CharacterBody3D

@export var world_manager_path: NodePath

var yaw: float = 0.0
var pitch: float = -0.35
var camera_dist: float = 6.2
var shake_intensity: float = 0.0
var dash_cooldown: float = 0.0

var move_vec: Vector2 = Vector2.ZERO
var is_mining: bool = false
var _mine_accum: float = 0.0

var _pivot: Node3D
var _camera: Camera3D
var _ray: RayCast3D
var _head_lamp: SpotLight3D

func _ready() -> void:
	add_to_group("player")
	position = Vector3(0, 1.5, 2)

	var body_mesh := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.42
	cap.height = 1.6
	body_mesh.mesh = cap
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.95, 0.78, 0.18)
	body_mesh.material_override = mat
	body_mesh.position.y = 0.9
	add_child(body_mesh)

	var col := CollisionShape3D.new()
	var cs := CapsuleShape3D.new()
	cs.radius = 0.42
	cs.height = 1.6
	col.shape = cs
	col.position.y = 0.9
	add_child(col)

	_pivot = Node3D.new()
	_pivot.position = Vector3(0, 1.6, 0)
	add_child(_pivot)

	_camera = Camera3D.new()
	_camera.fov = 65.0
	_pivot.add_child(_camera)

	_head_lamp = SpotLight3D.new()
	_head_lamp.spot_range = 24.0
	_head_lamp.spot_angle = 52.0
	_head_lamp.light_energy = 3.2
	_pivot.add_child(_head_lamp)

	_ray = RayCast3D.new()
	_ray.target_position = Vector3(0, -1.6, -3.2)
	add_child(_ray)

	GameState.rare_ore_broken.connect(func(_name, _pos):
		shake_intensity = 0.42
		Input.vibrate_handheld(90)
	)

func rotate_camera(delta_px: Vector2) -> void:
	yaw -= delta_px.x * 0.0055
	pitch = clamp(pitch - delta_px.y * 0.0045, -1.15, 0.35)

func trigger_jump() -> void:
	if is_on_floor():
		velocity.y = 7.8

func trigger_dash() -> void:
	if dash_cooldown > 0.0:
		return
	var dir := _get_world_move_dir()
	if dir.length() < 0.1:
		dir = -global_transform.basis.z
	velocity += dir.normalized() * 14.0
	dash_cooldown = 1.1
	AudioSynth.play_tone(320.0, 0.12, -9.0, 0)

func _get_world_move_dir() -> Vector3:
	var forward := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var right := Vector3(cos(yaw), 0.0, -sin(yaw))
	return (right * move_vec.x + forward * move_vec.y).normalized()

func _physics_process(delta: float) -> void:
	dash_cooldown = max(0.0, dash_cooldown - delta)

	if not is_on_floor():
		velocity.y -= 19.6 * delta

	var dir := _get_world_move_dir()
	var spd := GameState.get_move_speed()
	velocity.x = lerp(velocity.x, dir.x * spd, 12.0 * delta)
	velocity.z = lerp(velocity.z, dir.z * spd, 12.0 * delta)
	move_and_slide()

	_pivot.rotation = Vector3(pitch, yaw, 0.0)
	var desired_pos := Vector3(0.0, 0.0, camera_dist)
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(_pivot.global_position, _pivot.to_global(desired_pos))
	q.exclude = [self]
	var hit := space.intersect_ray(q)
	if not hit.is_empty():
		var dist := _pivot.global_position.distance_to(hit.position) - 0.35
		_camera.position = Vector3(0.0, 0.0, clamp(dist, 1.2, camera_dist))
	else:
		_camera.position = desired_pos

	var depth := max(0.0, -position.y)
	_head_lamp.light_energy = 2.6 + clamp(depth * 0.06, 0.0, 4.5)

	if shake_intensity > 0.0:
		_camera.position += Vector3(
			randf_range(-shake_intensity, shake_intensity),
			randf_range(-shake_intensity, shake_intensity),
			0.0
		)
		shake_intensity = max(0.0, shake_intensity - delta * 1.8)

	if is_mining:
		_mine_accum += delta
		if _mine_accum >= 0.22:
			_mine_accum = 0.0
			_perform_mine_step()

func _perform_mine_step() -> void:
	var wm := get_node_or_null(world_manager_path) as WorldManager
	if wm == null:
		return
	var target_pos := position + _get_world_move_dir() * 1.45 + Vector3(0, -0.5, 0)
	var res := wm.damage_voxel_at(target_pos, GameState.get_drill_power())
	if res.get("broken", false):
		GameState.add_raw_ore(str(res["ore_id"]), 1, res["pos"])
		shake_intensity = max(shake_intensity, 0.14)
