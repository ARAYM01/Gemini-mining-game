extends Node

signal state_changed
signal floating_text(text: String, world_pos: Vector3, color: Color)
signal rare_ore_broken(ore_name: String, world_pos: Vector3)

var cash: int = 25
var bag_raw: Dictionary = {}
var bag_ingots: Dictionary = {}

var drill_level: int = 1
var bag_level: int = 1
var speed_level: int = 1
var furnace_speed_level: int = 1
var furnace_slots_level: int = 1

var active_tool: String = "pickaxe"
var dynamite_count: int = 2

var miners_count: int = 0
var carriers_count: int = 0
var smelters_count: int = 0

var combo: int = 0
var combo_timer: float = 0.0
const COMBO_WINDOW := 3.5

var _profit_samples: Array = []
var first_time_tutorial_done: bool = false

var total_mined: int = 0
var total_smelted: int = 0
var total_sold_cash: int = 0
var achievements: Dictionary = {}

var _autosave_timer: float = 0.0

func _ready() -> void:
	load_game()

func _process(delta: float) -> void:
	if combo > 0:
		combo_timer -= delta
		if combo_timer <= 0.0:
			combo = 0
			state_changed.emit()

	_autosave_timer += delta
	if _autosave_timer >= 20.0:
		_autosave_timer = 0.0
		save_game()

func get_bag_capacity() -> int:
	return 18 + (bag_level - 1) * 12

func get_bag_used() -> int:
	var sum := 0
	for k in bag_raw.keys():
		sum += SaveManager.safe_int(bag_raw[k], 0, 0)
	for k in bag_ingots.keys():
		sum += SaveManager.safe_int(bag_ingots[k], 0, 0)
	return sum

func get_drill_power() -> float:
	return 2.4 + (drill_level - 1) * 1.8 + (2.2 if active_tool == "drill" else 0.0)

func get_move_speed() -> float:
	return 6.5 + (speed_level - 1) * 0.9

func get_furnace_speed_mult() -> float:
	return 1.0 + (furnace_speed_level - 1) * 0.25

func get_furnace_count() -> int:
	return clampi(1 + (furnace_slots_level - 1), 1, 6)

func get_worker_upkeep_per_min() -> int:
	return miners_count * 12 + carriers_count * 10 + smelters_count * 14

func get_net_profit_per_min() -> int:
	var now := Time.get_unix_time_from_system()
	var cutoff := now - 60.0
	var earned := 0
	var kept: Array = []
	for item in _profit_samples:
		if item[0] >= cutoff:
			earned += int(item[1])
			kept.append(item)
	_profit_samples = kept
	return earned - get_worker_upkeep_per_min()

func record_profit(amount: int) -> void:
	var now := Time.get_unix_time_from_system()
	_profit_samples.append([now, amount])

func add_raw_ore(ore_id: String, amount: int = 1, world_pos: Vector3 = Vector3.ZERO) -> bool:
	if amount <= 0:
		return false
	if get_bag_used() + amount > get_bag_capacity():
		floating_text.emit("الحقيبة ممتلئة!", world_pos + Vector3.UP, Color(1.0, 0.35, 0.25))
		return false
	bag_raw[ore_id] = SaveManager.safe_int(bag_raw.get(ore_id, 0)) + amount
	total_mined += amount
	combo += 1
	combo_timer = COMBO_WINDOW
	var ore := OreDB.get_ore(ore_id)
	if ore:
		floating_text.emit("+%d %s" % [amount, ore.name_ar], world_pos + Vector3.UP, ore.color)
		if ore.is_rare():
			rare_ore_broken.emit(ore.name_ar, world_pos)
	AudioSynth.play_pickup()
	state_changed.emit()
	return true

func sell_all_bag() -> int:
	var total := 0
	var bonus := 1.0 + min(0.5, float(combo) * 0.03)
	for ore_id in bag_raw.keys():
		var cnt := SaveManager.safe_int(bag_raw[ore_id], 0, 0)
		var ore := OreDB.get_ore(ore_id)
		if ore and cnt > 0:
			total += int(round(float(cnt * ore.raw_price) * bonus))
	for ore_id in bag_ingots.keys():
		var cnt := SaveManager.safe_int(bag_ingots[ore_id], 0, 0)
		var ore := OreDB.get_ore(ore_id)
		if ore and cnt > 0:
			var p := ore.ingot_price if ore.ingot_price > 0 else ore.raw_price * 2
			total += int(round(float(cnt * p) * bonus))
	bag_raw.clear()
	bag_ingots.clear()
	if total > 0:
		cash = SaveManager.safe_int(cash + total, cash, 0)
		total_sold_cash += total
		record_profit(total)
		AudioSynth.play_sell()
		state_changed.emit()
	return total

func get_upgrade_cost(kind: String) -> int:
	match kind:
		"drill": return int(45 * pow(1.55, drill_level - 1))
		"bag": return int(40 * pow(1.5, bag_level - 1))
		"speed": return int(50 * pow(1.48, speed_level - 1))
		"furnace_speed": return int(80 * pow(1.6, furnace_speed_level - 1))
		"furnace_slots": return int(120 * pow(1.85, furnace_slots_level - 1))
		_: return 999999

func buy_upgrade(kind: String) -> bool:
	var cost := get_upgrade_cost(kind)
	if cash < cost:
		return false
	match kind:
		"drill": drill_level += 1
		"bag": bag_level += 1
		"speed": speed_level += 1
		"furnace_speed": furnace_speed_level += 1
		"furnace_slots":
			if furnace_slots_level >= 6:
				return false
			furnace_slots_level += 1
		_: return false
	cash -= cost
	record_profit(-cost)
	AudioSynth.play_upgrade()
	state_changed.emit()
	return true

func save_game() -> void:
	SaveManager.save_data({
		"cash": cash,
		"bag_raw": bag_raw,
		"bag_ingots": bag_ingots,
		"drill_level": drill_level,
		"bag_level": bag_level,
		"speed_level": speed_level,
		"furnace_speed_level": furnace_speed_level,
		"furnace_slots_level": furnace_slots_level,
		"active_tool": active_tool,
		"dynamite_count": dynamite_count,
		"miners_count": miners_count,
		"carriers_count": carriers_count,
		"smelters_count": smelters_count,
		"total_mined": total_mined,
		"total_smelted": total_smelted,
		"total_sold_cash": total_sold_cash,
		"tutorial_done": first_time_tutorial_done
	})

func load_game() -> void:
	var d := SaveManager.load_data()
	if d.is_empty():
		return
	cash = SaveManager.safe_int(d.get("cash", 25), 25, 0)
	bag_raw = d.get("bag_raw", {}) if typeof(d.get("bag_raw", {})) == TYPE_DICTIONARY else {}
	bag_ingots = d.get("bag_ingots", {}) if typeof(d.get("bag_ingots", {})) == TYPE_DICTIONARY else {}
	drill_level = SaveManager.safe_int(d.get("drill_level", 1), 1, 1)
	bag_level = SaveManager.safe_int(d.get("bag_level", 1), 1, 1)
	speed_level = SaveManager.safe_int(d.get("speed_level", 1), 1, 1)
	furnace_speed_level = SaveManager.safe_int(d.get("furnace_speed_level", 1), 1, 1)
	furnace_slots_level = clampi(SaveManager.safe_int(d.get("furnace_slots_level", 1), 1, 1), 1, 6)
	active_tool = str(d.get("active_tool", "pickaxe"))
	dynamite_count = SaveManager.safe_int(d.get("dynamite_count", 2), 2, 0)
	miners_count = SaveManager.safe_int(d.get("miners_count", 0), 0, 0)
	carriers_count = SaveManager.safe_int(d.get("carriers_count", 0), 0, 0)
	smelters_count = SaveManager.safe_int(d.get("smelters_count", 0), 0, 0)
	total_mined = SaveManager.safe_int(d.get("total_mined", 0), 0, 0)
	total_smelted = SaveManager.safe_int(d.get("total_smelted", 0), 0, 0)
	total_sold_cash = SaveManager.safe_int(d.get("total_sold_cash", 0), 0, 0)
	first_time_tutorial_done = bool(d.get("tutorial_done", false))

func reset_game() -> void:
	SaveManager.reset_data()
	cash = 25
	bag_raw.clear()
	bag_ingots.clear()
	drill_level = 1
	bag_level = 1
	speed_level = 1
	furnace_speed_level = 1
	furnace_slots_level = 1
	active_tool = "pickaxe"
	dynamite_count = 2
	miners_count = 0
	carriers_count = 0
	smelters_count = 0
	combo = 0
	total_mined = 0
	total_smelted = 0
	total_sold_cash = 0
	first_time_tutorial_done = false
	state_changed.emit()
