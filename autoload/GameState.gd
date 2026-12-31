extends Node

## Oltin Imperiyasi - Core Simulation & Persistence Autoload
## Powers FieldDepotScene (Truck Depot), WorkshopsScene (TV Empire cutaway),
## KontoraScene (City HQ cutaway), and the 300m -> 500m -> 1000m -> 2000m Contract Loop.

signal state_changed
signal core_delivered(amount: int)
signal assay_ready(grade_gt: float, payout: float)
signal contract_completed(contract_id: String, payout: float, passive_add: float)
signal contract_started(contract_id: String, biome: String)
signal floating_text_requested(scene_name: String, world_pos: Vector3, text: String, color: Color)
signal offline_earnings_calculated(seconds_away: int, cash_earned: float)

const BALANCE_PATH := "res://data/balance.json"
const SAVE_PATH := "user://oltin_save_v3.json"
const AUTOSAVE_INTERVAL := 10.0

var balance: Dictionary = {}

# Core resources
var cash: float = 1200.0
var gold_kg: float = 0.0
var level: int = 1
var xp: float = 0.0
var permanent_passive_income: float = 0.0

# Boost state
var boost_time_left: float = 0.0
var boost_multiplier: float = 2.0

# Active Field Contract state
var active_contract_id: String = "desert_300"
var contract_depth_m: float = 24.0
var _drill_meter_accum: float = 0.0
var contract_assay_done: bool = false
var contract_assay_grade_gt: float = 0.0
var contract_completed_ready: bool = false
var contracts_completed_count: int = 0

var field_rigs_count: int = 1 # 1..3 pads
var field_rig_level: int = 1
var field_cores: int = 3
var _transport_timer: float = 0.0

# Processing pipeline buffers
var warehouse_cores: int = 4
var cut_cores: int = 0
var jaw_crushed_cores: int = 0
var enveloped_samples: int = 0
var _cutting_accum: float = 0.0
var _crush1_accum: float = 0.0
var _crush2_accum: float = 0.0

# Lab state
var active_lab_contract_id: String = "tezkor_tahlil"
var auto_send_lab: bool = false
var lab_in_progress: bool = false
var lab_progress: float = 0.0
var lab_duration: float = 9.0
var lab_batch_count: int = 0
var lab_active_grade_bonus: float = 1.0
var total_assays_completed: int = 0

# Cutaway Workshop rooms: room_id -> {broken, unlocked, level, machines, workers}
var workshops: Dictionary = {}

# Cutaway Kontora rooms: room_id -> {unlocked, level, desks, staff}
var kontora: Dictionary = {}

# Timers
var _autosave_timer: float = 0.0
var _ui_emit_timer: float = 0.0


func _ready() -> void:
	_load_balance()
	_init_default_state()
	load_game()
	state_changed.emit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		save_game()


func _process(delta: float) -> void:
	var dt: float = minf(delta, 0.25)

	if boost_time_left > 0.0:
		boost_time_left = maxf(0.0, boost_time_left - dt)

	var mult: float = get_global_speed_multiplier()

	_step_field_drilling(dt, mult)
	_step_core_transport(dt, mult)
	_step_workshops(dt, mult)
	_step_lab(dt, mult)
	_check_contract_completion()

	# Permanent passive quarry income
	var passive_inc: float = get_total_passive_income_per_sec()
	if passive_inc > 0.0:
		var earned: float = passive_inc * dt
		cash += earned
		var gold_price: float = float(balance.get("economy", {}).get("gold_price_per_kg", 68000.0))
		if gold_price > 0.0:
			gold_kg += (earned / gold_price) * 2.5

	_ui_emit_timer += dt
	if _ui_emit_timer >= 0.2:
		_ui_emit_timer = 0.0
		state_changed.emit()

	_autosave_timer += dt
	if _autosave_timer >= AUTOSAVE_INTERVAL:
		_autosave_timer = 0.0
		save_game()


func _load_balance() -> void:
	if not FileAccess.file_exists(BALANCE_PATH):
		push_error("GameState: Missing balance.json at " + BALANCE_PATH)
		return
	var file := FileAccess.open(BALANCE_PATH, FileAccess.READ)
	if file == null:
		push_error("GameState: Could not open balance.json")
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) == TYPE_DICTIONARY:
		balance = parsed
	else:
		push_error("GameState: Failed to parse balance.json")


func _init_default_state() -> void:
	var start: Dictionary = balance.get("starting_state", {})
	cash = float(start.get("cash", 1200.0))
	gold_kg = float(start.get("gold_kg", 0.0))
	level = int(start.get("level", 1))
	xp = float(start.get("xp", 0.0))
	permanent_passive_income = 0.0
	boost_time_left = 0.0
	boost_multiplier = float(start.get("boost_multiplier", 2.0))

	active_contract_id = str(start.get("active_contract_id", "desert_300"))
	contract_depth_m = 24.0
	_drill_meter_accum = 0.0
	contract_assay_done = false
	contract_assay_grade_gt = 0.0
	contract_completed_ready = false
	contracts_completed_count = 0

	field_rigs_count = int(start.get("field_rigs", 1))
	field_rig_level = int(start.get("field_rig_level", 1))
	field_cores = 3

	warehouse_cores = 4
	cut_cores = 0
	jaw_crushed_cores = 0
	enveloped_samples = 0

	active_lab_contract_id = str(start.get("active_lab_contract", "tezkor_tahlil"))
	auto_send_lab = false
	lab_in_progress = false
	lab_progress = 0.0
	lab_batch_count = 0
	total_assays_completed = 0

	workshops.clear()
	for cfg in balance.get("workshop_rooms", []):
		var r_id: String = str(cfg.get("id", ""))
		if r_id == "":
			continue
		var starts_locked: bool = bool(cfg.get("starts_locked", false))
		var starts_broken: bool = bool(cfg.get("starts_broken", false))
		workshops[r_id] = {
			"broken": starts_broken,
			"unlocked": not starts_locked,
			"level": 1,
			"machines": 1,
			"workers": 1 if (r_id == "warehouse" or r_id == "crushing2") else 0
		}

	kontora.clear()
	for cfg in balance.get("kontora_rooms", []):
		var r_id: String = str(cfg.get("id", ""))
		if r_id == "":
			continue
		kontora[r_id] = {
			"unlocked": false,
			"level": 1,
			"desks": 1,
			"staff": 0
		}


# ==============================================================================
# SIMULATION LOOP
# ==============================================================================

func _step_field_drilling(dt: float, mult: float) -> void:
	if contract_completed_ready:
		return
	var cfg: Dictionary = get_active_contract_config()
	var target_depth: float = float(cfg.get("target_depth_m", 300.0))
	var meters_per_core: float = float(balance.get("economy", {}).get("meters_per_core_sample", 15.0))

	var drill_spd: float = get_field_drill_speed() * mult
	var drilled: float = drill_spd * dt
	if contract_depth_m < target_depth:
		contract_depth_m = minf(target_depth, contract_depth_m + drilled)

	if field_cores < 24:
		_drill_meter_accum += drilled
		while _drill_meter_accum >= meters_per_core and field_cores < 24:
			_drill_meter_accum -= meters_per_core
			field_cores += 1


func _step_core_transport(dt: float, mult: float) -> void:
	if field_cores <= 0:
		return
	var cap: int = get_warehouse_capacity()
	if warehouse_cores >= cap:
		return
	var trip_sec: float = get_transport_trip_seconds()
	_transport_timer += dt * mult
	if _transport_timer >= trip_sec:
		_transport_timer = 0.0
		var take: int = mini(field_cores, mini(get_transport_capacity(), cap - warehouse_cores))
		if take > 0:
			field_cores -= take
			warehouse_cores += take
			core_delivered.emit(take)
			floating_text_requested.emit("dala", Vector3(0.0, 3.2, 4.5), "+%d Kern" % take, Color(1.0, 0.88, 0.32))


func _step_workshops(dt: float, mult: float) -> void:
	# Room 2: Core Cutting (warehouse_cores -> cut_cores)
	if not is_workshop_broken("cutting") and warehouse_cores > 0:
		_cutting_accum += get_workshop_speed("cutting") * mult * dt
		while _cutting_accum >= 1.0 and warehouse_cores > 0:
			_cutting_accum -= 1.0
			warehouse_cores -= 1
			cut_cores += 1

	# Room 3: 1-Maydalash Jaw Crushing (cut_cores -> jaw_crushed_cores)
	if not is_workshop_broken("crushing1") and cut_cores > 0:
		_crush1_accum += get_workshop_speed("crushing1") * mult * dt
		while _crush1_accum >= 1.0 and cut_cores > 0:
			_crush1_accum -= 1.0
			cut_cores -= 1
			jaw_crushed_cores += 1

	# Room 4: 2-Maydalash & Konvertlash (jaw_crushed_cores -> enveloped_samples)
	if jaw_crushed_cores > 0:
		_crush2_accum += get_workshop_speed("crushing2") * mult * dt
		while _crush2_accum >= 1.0 and jaw_crushed_cores > 0:
			_crush2_accum -= 1.0
			jaw_crushed_cores -= 1
			enveloped_samples += 1


func _step_lab(dt: float, mult: float) -> void:
	var own_lab: bool = is_own_lab_owned()
	var mgr_auto: bool = get_kontora_power("menejerlar") > 0
	if not lab_in_progress:
		if enveloped_samples > 0:
			if own_lab or auto_send_lab or mgr_auto:
				start_lab_batch()
		return

	var lab_mult: float = 1.0 + get_kontora_bonus("menejerlar")
	if own_lab:
		var st: Dictionary = workshops.get("lab", {})
		lab_mult += float(int(st.get("machines", 1)) - 1) * 0.35 + float(int(st.get("workers", 0))) * 0.25
	lab_progress += dt * mult * lab_mult
	if lab_progress >= lab_duration:
		_complete_lab_batch()


func _complete_lab_batch() -> void:
	lab_in_progress = false
	lab_progress = 0.0
	total_assays_completed += 1

	var cfg: Dictionary = get_active_contract_config()
	var g_min: float = float(cfg.get("grade_min_gt", 2.0))
	var g_max: float = float(cfg.get("grade_max_gt", 3.8))
	var geo_bonus: float = 1.0 + get_kontora_bonus("geologlar")
	var raw_grade: float = randf_range(g_min, g_max) * lab_active_grade_bonus * geo_bonus
	var grade_gt: float = snappedf(raw_grade, 0.01)

	if not contract_assay_done or grade_gt > contract_assay_grade_gt:
		contract_assay_grade_gt = grade_gt
	contract_assay_done = true

	var sales_bonus: float = 1.0 + get_kontora_bonus("sotuv")
	var payout: float = roundf((150.0 + grade_gt * 68.0) * float(maxi(1, lab_batch_count)) * sales_bonus)
	cash += payout
	gold_kg += snappedf(grade_gt * float(maxi(1, lab_batch_count)) * 0.004, 0.001)
	_add_xp(25.0 + float(lab_batch_count) * 5.0)

	floating_text_requested.emit("sexlar", Vector3(5.8, 3.6, 4.2), "%.2f g/t  +$%s" % [grade_gt, format_number(payout)], Color(1.0, 0.86, 0.22))
	assay_ready.emit(grade_gt, payout)
	state_changed.emit()


func _check_contract_completion() -> void:
	if contract_completed_ready:
		return
	var cfg: Dictionary = get_active_contract_config()
	var target_depth: float = float(cfg.get("target_depth_m", 300.0))
	if contract_depth_m >= target_depth and contract_assay_done:
		contract_completed_ready = true
		contracts_completed_count += 1
		var sales_bonus: float = 1.0 + get_kontora_bonus("sotuv")
		var payout: float = roundf(float(cfg.get("completion_payout", 3200.0)) * sales_bonus)
		var passive_add: float = roundf(float(cfg.get("passive_income_add", 55.0)) * sales_bonus)
		cash += payout
		permanent_passive_income += passive_add
		_add_xp(120.0)
		floating_text_requested.emit("dala", Vector3(0.0, 4.8, 0.0), "SHARTNOMA BAJARILDI! +$%s" % format_number(payout), Color(0.35, 1.0, 0.55))
		contract_completed.emit(active_contract_id, payout, passive_add)
		state_changed.emit()


# ==============================================================================
# FIELD DEPOT & CONTRACT ACTIONS
# ==============================================================================

func buy_field_rig() -> bool:
	if field_rigs_count >= 3:
		return false
	var cost: float = get_next_field_rig_cost()
	if not _spend_cash(cost):
		return false
	field_rigs_count += 1
	_add_xp(28.0)
	floating_text_requested.emit("dala", Vector3(0.0, 3.8, -3.0), "Burg'u %d/3 O'rnatildi!" % field_rigs_count, Color(1.0, 0.85, 0.24))
	state_changed.emit()
	return true


func upgrade_field_rigs() -> bool:
	var cost: float = get_field_rig_upgrade_cost()
	if not _spend_cash(cost):
		return false
	field_rig_level += 1
	_add_xp(22.0)
	floating_text_requested.emit("dala", Vector3(0.0, 3.6, -2.0), "Burg'u Lv.%d!" % field_rig_level, Color(0.45, 0.92, 1.0))
	state_changed.emit()
	return true


func can_start_contract(contract_id: String) -> bool:
	var cfg: Dictionary = get_contract_config(contract_id)
	if cfg.is_empty():
		return false
	var req: int = int(cfg.get("required_completed", 0))
	if contracts_completed_count < req:
		return false
	var buy_in: float = float(cfg.get("buy_in_cost", 0.0))
	return cash >= buy_in


func start_new_contract(contract_id: String) -> bool:
	if not can_start_contract(contract_id):
		return false
	var cfg: Dictionary = get_contract_config(contract_id)
	var buy_in: float = float(cfg.get("buy_in_cost", 0.0))
	if not _spend_cash(buy_in):
		return false

	active_contract_id = contract_id
	contract_depth_m = 0.0
	_drill_meter_accum = 0.0
	contract_assay_done = false
	contract_assay_grade_gt = 0.0
	contract_completed_ready = false
	field_rigs_count = 1
	field_cores = 2

	var biome: String = str(cfg.get("biome", "golden_desert"))
	contract_started.emit(contract_id, biome)
	floating_text_requested.emit("dala", Vector3(0.0, 4.4, 0.0), str(cfg.get("name", contract_id)), Color(1.0, 0.88, 0.28))
	state_changed.emit()
	return true


# ==============================================================================
# WORKSHOP ROOM ACTIONS (TV EMPIRE CUTAWAY)
# ==============================================================================

func repair_workshop_room(room_id: String) -> bool:
	if not workshops.has(room_id):
		return false
	var st: Dictionary = workshops[room_id]
	if not bool(st["broken"]):
		return false
	var cfg: Dictionary = get_workshop_config(room_id)
	var cost: float = float(cfg.get("repair_cost", 350.0))
	if not _spend_cash(cost):
		return false
	st["broken"] = false
	_add_xp(30.0)
	floating_text_requested.emit("sexlar", Vector3(0.0, 3.6, 0.0), "%s Ta'mirlandi!" % str(cfg.get("name", room_id)), Color(0.35, 0.96, 0.55))
	state_changed.emit()
	return true


func unlock_workshop_room(room_id: String) -> bool:
	if not workshops.has(room_id):
		return false
	var st: Dictionary = workshops[room_id]
	if bool(st["unlocked"]):
		return false
	var cfg: Dictionary = get_workshop_config(room_id)
	var cost: float = float(cfg.get("unlock_cost", 14000.0))
	if not _spend_cash(cost):
		return false
	st["unlocked"] = true
	st["level"] = 1
	st["machines"] = 1
	st["workers"] = 1
	_add_xp(120.0)
	floating_text_requested.emit("sexlar", Vector3(5.8, 3.8, 4.2), "Shaxsiy Laboratoriya Ochildi!", Color(0.35, 0.94, 1.0))
	state_changed.emit()
	return true


func expand_workshop_room(room_id: String) -> bool:
	if not workshops.has(room_id):
		return false
	var st: Dictionary = workshops[room_id]
	if bool(st["broken"]) or not bool(st["unlocked"]):
		return false
	var max_s: int = int(get_workshop_config(room_id).get("max_slots", 3))
	if int(st["level"]) >= max_s:
		return false
	var cost: float = get_workshop_expand_cost(room_id)
	if not _spend_cash(cost):
		return false
	st["level"] = int(st["level"]) + 1
	_add_xp(30.0)
	state_changed.emit()
	return true


func buy_workshop_machine(room_id: String) -> bool:
	if not workshops.has(room_id):
		return false
	var st: Dictionary = workshops[room_id]
	if bool(st["broken"]) or not bool(st["unlocked"]):
		return false
	if int(st["machines"]) >= int(st["level"]):
		return false
	var cost: float = get_workshop_machine_cost(room_id)
	if not _spend_cash(cost):
		return false
	st["machines"] = int(st["machines"]) + 1
	_add_xp(25.0)
	state_changed.emit()
	return true


func hire_workshop_worker(room_id: String) -> bool:
	if not workshops.has(room_id):
		return false
	var st: Dictionary = workshops[room_id]
	if bool(st["broken"]) or not bool(st["unlocked"]):
		return false
	if int(st["workers"]) >= int(st["level"]):
		return false
	var cost: float = get_workshop_worker_cost(room_id)
	if not _spend_cash(cost):
		return false
	st["workers"] = int(st["workers"]) + 1
	_add_xp(22.0)
	state_changed.emit()
	return true


func select_lab_contract(contract_id: String) -> void:
	for c in balance.get("lab_contracts", []):
		if str(c.get("id", "")) == contract_id:
			active_lab_contract_id = contract_id
			state_changed.emit()
			return


func start_lab_batch() -> bool:
	if lab_in_progress or enveloped_samples <= 0:
		return false
	if is_own_lab_owned():
		var cfg: Dictionary = get_workshop_config("lab")
		var st: Dictionary = workshops["lab"]
		var batch_max: int = int(cfg.get("base_batch_size", 8)) + (int(st["machines"]) - 1) * 3
		var take: int = mini(enveloped_samples, batch_max)
		enveloped_samples -= take
		lab_batch_count = take
		lab_duration = maxf(1.4, float(cfg.get("base_duration_sec", 4.2)))
		lab_active_grade_bonus = float(cfg.get("base_grade_bonus", 1.32)) + float(int(st["level"]) - 1) * 0.12
	else:
		var c: Dictionary = get_active_lab_contract()
		var cost: float = float(c.get("cost_per_batch", 220.0))
		if not _spend_cash(cost):
			return false
		var batch_max: int = int(c.get("batch_size", 4))
		var take: int = mini(enveloped_samples, batch_max)
		enveloped_samples -= take
		lab_batch_count = take
		lab_duration = float(c.get("duration_sec", 9.0))
		lab_active_grade_bonus = float(c.get("grade_bonus", 1.0))

	lab_progress = 0.0
	lab_in_progress = true
	state_changed.emit()
	return true


# ==============================================================================
# KONTORA ROOM ACTIONS (CITY HQ CUTAWAY)
# ==============================================================================

func unlock_kontora_room(room_id: String) -> bool:
	if not kontora.has(room_id):
		return false
	var st: Dictionary = kontora[room_id]
	if bool(st["unlocked"]):
		return false
	var cfg: Dictionary = get_kontora_config(room_id)
	var cost: float = float(cfg.get("unlock_cost", 650.0))
	if not _spend_cash(cost):
		return false
	st["unlocked"] = true
	st["level"] = 1
	st["desks"] = 1
	st["staff"] = 1
	_add_xp(40.0)
	floating_text_requested.emit("kontora", Vector3(0.0, 3.8, 0.0), "%s Ochildi!" % str(cfg.get("name", room_id)), Color(0.55, 0.90, 1.0))
	state_changed.emit()
	return true


func expand_kontora_room(room_id: String) -> bool:
	if not kontora.has(room_id):
		return false
	var st: Dictionary = kontora[room_id]
	if not bool(st["unlocked"]):
		return false
	var max_s: int = int(get_kontora_config(room_id).get("max_slots", 3))
	if int(st["level"]) >= max_s:
		return false
	var cost: float = get_kontora_expand_cost(room_id)
	if not _spend_cash(cost):
		return false
	st["level"] = int(st["level"]) + 1
	_add_xp(32.0)
	state_changed.emit()
	return true


func buy_kontora_desk(room_id: String) -> bool:
	if not kontora.has(room_id):
		return false
	var st: Dictionary = kontora[room_id]
	if not bool(st["unlocked"]) or int(st["desks"]) >= int(st["level"]):
		return false
	var cost: float = get_kontora_desk_cost(room_id)
	if not _spend_cash(cost):
		return false
	st["desks"] = int(st["desks"]) + 1
	_add_xp(25.0)
	state_changed.emit()
	return true


func hire_kontora_staff(room_id: String) -> bool:
	if not kontora.has(room_id):
		return false
	var st: Dictionary = kontora[room_id]
	if not bool(st["unlocked"]) or int(st["staff"]) >= int(st["desks"]):
		return false
	var cost: float = get_kontora_staff_cost(room_id)
	if not _spend_cash(cost):
		return false
	st["staff"] = int(st["staff"]) + 1
	_add_xp(25.0)
	state_changed.emit()
	return true


func activate_boost() -> void:
	var dur: float = float(balance.get("starting_state", {}).get("boost_duration_sec", 60.0))
	boost_time_left = dur
	state_changed.emit()


# ==============================================================================
# GETTERS & FORMULAS
# ==============================================================================

func get_global_speed_multiplier() -> float:
	return boost_multiplier if boost_time_left > 0.0 else 1.0


func get_contract_config(contract_id: String) -> Dictionary:
	for c in balance.get("contracts", []):
		if str(c.get("id", "")) == contract_id:
			return c
	var list: Array = balance.get("contracts", [])
	return list[0] if list.size() > 0 else {}


func get_active_contract_config() -> Dictionary:
	return get_contract_config(active_contract_id)


func get_active_biome() -> String:
	return str(get_active_contract_config().get("biome", "golden_desert"))


func get_field_drill_speed() -> float:
	var base_spd: float = float(balance.get("economy", {}).get("base_drill_speed_m_per_sec", 6.0))
	var lvl_mult: float = 1.0 + float(field_rig_level - 1) * 0.35
	var bonus: float = 1.0 + get_kontora_bonus("geologlar") + get_kontora_bonus("menejerlar")
	return float(field_rigs_count) * base_spd * lvl_mult * bonus


func get_next_field_rig_cost() -> float:
	var costs: Array = balance.get("economy", {}).get("field_rig_costs", [0.0, 950.0, 2600.0])
	if field_rigs_count < costs.size():
		return float(costs[field_rigs_count])
	return 0.0


func get_field_rig_upgrade_cost() -> float:
	var econ: Dictionary = balance.get("economy", {})
	return roundf(float(econ.get("field_rig_upgrade_base", 450.0)) * pow(float(econ.get("field_rig_upgrade_mult", 1.6)), float(field_rig_level - 1)))


func get_transport_capacity() -> int:
	var base_cap: int = int(balance.get("economy", {}).get("transport_base_capacity", 6))
	return int(roundf(float(base_cap) * (1.0 + get_kontora_bonus("logistika"))))


func get_transport_trip_seconds() -> float:
	var base_sec: float = float(balance.get("economy", {}).get("transport_base_trip_sec", 5.5))
	return maxf(1.6, base_sec / (1.0 + get_kontora_bonus("logistika")))


func get_workshop_config(room_id: String) -> Dictionary:
	for r in balance.get("workshop_rooms", []):
		if str(r.get("id", "")) == room_id:
			return r
	return {}


func is_workshop_broken(room_id: String) -> bool:
	return bool(workshops.get(room_id, {}).get("broken", false))


func is_own_lab_owned() -> bool:
	return bool(workshops.get("lab", {}).get("unlocked", false))


func get_warehouse_capacity() -> int:
	var cfg: Dictionary = get_workshop_config("warehouse")
	var st: Dictionary = workshops.get("warehouse", {})
	var base_c: int = int(cfg.get("base_capacity", 24))
	var per_m: int = int(cfg.get("capacity_per_machine", 14))
	return base_c + (int(st.get("machines", 1)) - 1) * per_m + int(st.get("workers", 0)) * 6


func get_workshop_speed(room_id: String) -> float:
	var st: Dictionary = workshops.get(room_id, {})
	if bool(st.get("broken", false)) or not bool(st.get("unlocked", true)):
		return 0.0
	var cfg: Dictionary = get_workshop_config(room_id)
	var base_spd: float = float(cfg.get("base_speed", 0.5))
	var m_count: int = int(st.get("machines", 1))
	var w_count: int = int(st.get("workers", 0))
	var mult: float = float(m_count) * (1.0 + float(w_count) * 0.45) * (1.0 + get_kontora_bonus("menejerlar"))
	return base_spd * mult


func get_workshop_expand_cost(room_id: String) -> float:
	var cfg: Dictionary = get_workshop_config(room_id)
	var lvl: int = int(workshops.get(room_id, {}).get("level", 1))
	return roundf(float(cfg.get("expand_cost_base", 700.0)) * pow(2.1, float(lvl - 1)))


func get_workshop_machine_cost(room_id: String) -> float:
	var cfg: Dictionary = get_workshop_config(room_id)
	var m: int = int(workshops.get(room_id, {}).get("machines", 1))
	return roundf(float(cfg.get("machine_cost_base", 600.0)) * pow(1.85, float(m - 1)))


func get_workshop_worker_cost(room_id: String) -> float:
	var cfg: Dictionary = get_workshop_config(room_id)
	var w: int = int(workshops.get(room_id, {}).get("workers", 0))
	return roundf(float(cfg.get("worker_cost_base", 450.0)) * pow(1.75, float(w)))


func get_active_lab_contract() -> Dictionary:
	for c in balance.get("lab_contracts", []):
		if str(c.get("id", "")) == active_lab_contract_id:
			return c
	var list: Array = balance.get("lab_contracts", [])
	return list[0] if list.size() > 0 else {}


func get_kontora_config(room_id: String) -> Dictionary:
	for r in balance.get("kontora_rooms", []):
		if str(r.get("id", "")) == room_id:
			return r
	return {}


func get_kontora_power(room_id: String) -> int:
	var st: Dictionary = kontora.get(room_id, {})
	if not bool(st.get("unlocked", false)):
		return 0
	return int(st.get("desks", 1)) + int(st.get("staff", 0))


func get_kontora_bonus(room_id: String) -> float:
	var cfg: Dictionary = get_kontora_config(room_id)
	var per_p: float = float(cfg.get("bonus_per_power", 0.12))
	return float(get_kontora_power(room_id)) * per_p


func get_kontora_expand_cost(room_id: String) -> float:
	var cfg: Dictionary = get_kontora_config(room_id)
	var lvl: int = int(kontora.get(room_id, {}).get("level", 1))
	return roundf(float(cfg.get("expand_cost_base", 900.0)) * pow(2.1, float(lvl - 1)))


func get_kontora_desk_cost(room_id: String) -> float:
	var cfg: Dictionary = get_kontora_config(room_id)
	var d: int = int(kontora.get(room_id, {}).get("desks", 1))
	return roundf(float(cfg.get("desk_cost_base", 550.0)) * pow(1.85, float(d - 1)))


func get_kontora_staff_cost(room_id: String) -> float:
	var cfg: Dictionary = get_kontora_config(room_id)
	var s: int = int(kontora.get(room_id, {}).get("staff", 0))
	return roundf(float(cfg.get("staff_cost_base", 450.0)) * pow(1.75, float(s)))


func get_total_passive_income_per_sec() -> float:
	return permanent_passive_income * get_global_speed_multiplier()


func get_xp_for_next_level() -> float:
	var econ: Dictionary = balance.get("economy", {})
	return roundf(float(econ.get("xp_per_level_base", 100.0)) * pow(float(econ.get("xp_per_level_mult", 1.45)), float(level - 1)))


func get_current_quest() -> Dictionary:
	if is_workshop_broken("cutting"):
		return {"title": "Topshiriq: Sexlarda Kern kesish xonasini ta'mirlang ($350)", "tab": "sexlar", "room": "cutting"}
	if is_workshop_broken("crushing1"):
		return {"title": "Topshiriq: 1-Maydalash xonasini ta'mirlang ($500)", "tab": "sexlar", "room": "crushing1"}
	if not contract_assay_done:
		return {"title": "Topshiriq: Laboratoriyada birinchi tahlilni o'tkazing", "tab": "sexlar", "room": "lab"}
	if contract_completed_ready:
		return {"title": "Shartnoma bajarildi! Yangi shartnoma tanlang", "tab": "shartnomalar", "room": ""}
	var cfg: Dictionary = get_active_contract_config()
	var target_d: float = float(cfg.get("target_depth_m", 300.0))
	if contract_depth_m < target_d:
		return {"title": "Burg'ulash: %.0fm / %.0fm — Dalada yangi burg'u qo'shing" % [contract_depth_m, target_d], "tab": "dala", "room": ""}
	return {"title": "Kontora xonalarini ochib imperiyangizni kengaytiring", "tab": "kontora", "room": "geologlar"}


func _spend_cash(amount: float) -> bool:
	if cash < amount:
		return false
	cash -= amount
	return true


func _add_xp(amount: float) -> void:
	xp += amount
	while xp >= get_xp_for_next_level():
		xp -= get_xp_for_next_level()
		level += 1


# ==============================================================================
# PERSISTENCE & OFFLINE EARNINGS
# ==============================================================================

func save_game() -> void:
	var payload: Dictionary = {
		"version": 3,
		"saved_at": Time.get_unix_time_from_system(),
		"cash": cash,
		"gold_kg": gold_kg,
		"level": level,
		"xp": xp,
		"permanent_passive_income": permanent_passive_income,
		"active_contract_id": active_contract_id,
		"contract_depth_m": contract_depth_m,
		"contract_assay_done": contract_assay_done,
		"contract_assay_grade_gt": contract_assay_grade_gt,
		"contract_completed_ready": contract_completed_ready,
		"contracts_completed_count": contracts_completed_count,
		"field_rigs_count": field_rigs_count,
		"field_rig_level": field_rig_level,
		"field_cores": field_cores,
		"warehouse_cores": warehouse_cores,
		"cut_cores": cut_cores,
		"jaw_crushed_cores": jaw_crushed_cores,
		"enveloped_samples": enveloped_samples,
		"active_lab_contract_id": active_lab_contract_id,
		"auto_send_lab": auto_send_lab,
		"total_assays_completed": total_assays_completed,
		"workshops": workshops,
		"kontora": kontora
	}
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(payload, "\t"))


func load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var data: Dictionary = parsed

	cash = float(data.get("cash", cash))
	gold_kg = float(data.get("gold_kg", gold_kg))
	level = int(data.get("level", level))
	xp = float(data.get("xp", xp))
	permanent_passive_income = float(data.get("permanent_passive_income", permanent_passive_income))
	active_contract_id = str(data.get("active_contract_id", active_contract_id))
	contract_depth_m = float(data.get("contract_depth_m", contract_depth_m))
	contract_assay_done = bool(data.get("contract_assay_done", contract_assay_done))
	contract_assay_grade_gt = float(data.get("contract_assay_grade_gt", contract_assay_grade_gt))
	contract_completed_ready = bool(data.get("contract_completed_ready", contract_completed_ready))
	contracts_completed_count = int(data.get("contracts_completed_count", contracts_completed_count))
	field_rigs_count = int(data.get("field_rigs_count", field_rigs_count))
	field_rig_level = int(data.get("field_rig_level", field_rig_level))
	field_cores = int(data.get("field_cores", field_cores))
	warehouse_cores = int(data.get("warehouse_cores", warehouse_cores))
	cut_cores = int(data.get("cut_cores", cut_cores))
	jaw_crushed_cores = int(data.get("jaw_crushed_cores", jaw_crushed_cores))
	enveloped_samples = int(data.get("enveloped_samples", enveloped_samples))
	active_lab_contract_id = str(data.get("active_lab_contract_id", active_lab_contract_id))
	auto_send_lab = bool(data.get("auto_send_lab", auto_send_lab))
	total_assays_completed = int(data.get("total_assays_completed", total_assays_completed))

	var saved_w: Variant = data.get("workshops", {})
	if typeof(saved_w) == TYPE_DICTIONARY:
		for k in workshops.keys():
			if saved_w.has(k) and typeof(saved_w[k]) == TYPE_DICTIONARY:
				for f in workshops[k].keys():
					if saved_w[k].has(f):
						workshops[k][f] = saved_w[k][f]

	var saved_k: Variant = data.get("kontora", {})
	if typeof(saved_k) == TYPE_DICTIONARY:
		for k in kontora.keys():
			if saved_k.has(k) and typeof(saved_k[k]) == TYPE_DICTIONARY:
				for f in kontora[k].keys():
					if saved_k[k].has(f):
						kontora[k][f] = saved_k[k][f]

	var saved_at: float = float(data.get("saved_at", 0.0))
	if saved_at > 0.0:
		var elapsed: float = maxf(0.0, Time.get_unix_time_from_system() - saved_at)
		var max_off: float = float(balance.get("economy", {}).get("offline_max_seconds", 28800))
		var eff: float = float(balance.get("economy", {}).get("offline_efficiency", 0.65))
		var clamped_sec: float = minf(elapsed, max_off)
		var passive: float = get_total_passive_income_per_sec()
		if clamped_sec >= 30.0 and passive > 0.0:
			var earned: float = roundf(passive * clamped_sec * eff)
			if earned > 0.0:
				cash += earned
				offline_earnings_calculated.emit(int(clamped_sec), earned)


func format_number(val: float) -> String:
	var abs_v: float = absf(val)
	if abs_v >= 1_000_000_000.0:
		return "%.2fB" % (val / 1_000_000_000.0)
	if abs_v >= 1_000_000.0:
		return "%.2fM" % (val / 1_000_000.0)
	if abs_v >= 10_000.0:
		return "%.1fK" % (val / 1_000.0)
	return "%.0f" % val
