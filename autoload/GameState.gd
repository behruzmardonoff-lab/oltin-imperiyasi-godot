extends Node

## Oltin Imperiyasi - Core Simulation & Persistence Autoload
## Pure 7-stage geological mining loop + Managers system decoupled via signals.

signal state_changed
signal core_delivered(site_id: String, amount: int)
signal assay_ready(site_id: String, grade_gt: float, payout: float)
signal quarry_opened(site_id: String, income_per_sec: float)
signal floating_text_requested(world_pos: Vector3, text: String, color: Color)
signal offline_earnings_calculated(seconds_away: int, cash_earned: float)

const BALANCE_PATH := "res://data/balance.json"
const SAVE_PATH := "user://oltin_save.json"
const AUTOSAVE_INTERVAL := 10.0

var balance: Dictionary = {}

# Core resources
var cash: float = 1200.0
var gold_kg: float = 0.0
var level: int = 1
var xp: float = 0.0

# Boost state
var boost_time_left: float = 0.0
var boost_multiplier: float = 2.0

# Drilling fleet
var drilling_rigs_total: int = 1
var rig_upgrade_level: int = 1

# Base processing modules
var warehouse_level: int = 1
var warehouse_cores: int = 4

var core_cutting_broken: bool = true
var core_cutting_level: int = 1
var cut_cores: int = 0
var _cutting_accum: float = 0.0

var crushing_broken: bool = true
var crushing_level: int = 1
var crushed_samples: int = 0
var _crushing_accum: float = 0.0

var transport_level: int = 1
var _transport_timer: float = 0.0

# Lab state
var own_lab_owned: bool = false
var own_lab_level: int = 1
var active_lab_contract_id: String = "tezkor_tahlil"
var auto_send_lab: bool = false
var lab_in_progress: bool = false
var lab_progress: float = 0.0
var lab_duration: float = 10.0
var lab_batch_count: int = 0
var lab_target_site_id: String = ""
var lab_active_grade_bonus: float = 1.0
var total_assays_completed: int = 0

# Kontora rooms: room_id -> level
var kontora_levels: Dictionary = {}

# Collectible/upgradeable Managers: manager_id -> level (0 = not hired yet)
var manager_levels: Dictionary = {}

# Sites runtime state: site_id -> Dictionary
var sites_state: Dictionary = {}
var site_order: Array[String] = []

# Timers
var _autosave_timer: float = 0.0
var _ui_emit_timer: float = 0.0
var _last_save_unix: float = 0.0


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

	# Stage 1 & 2: Survey & Drilling at all unlocked sites
	_step_sites(dt, mult)

	# Stage 3 & 4: Core transport -> Central Warehouse bottleneck
	_step_transport(dt, mult)

	# Stage 5: Core Cutting (when repaired)
	_step_core_cutting(dt, mult)

	# Stage 6: 2-Stage Crushing (Jaw + Pulverizer, when repaired)
	_step_crushing(dt, mult)

	# Stage 7: Lab Assay (Own Lab or Bosh Laborant auto-runs, else manual/auto_send_lab)
	_step_lab(dt, mult)

	# Passive Gold Quarry income
	var passive_income: float = get_total_passive_income_per_sec()
	if passive_income > 0.0:
		var earned: float = passive_income * dt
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
	drilling_rigs_total = int(start.get("drilling_rigs", 1))
	rig_upgrade_level = 1

	warehouse_level = 1
	warehouse_cores = 4
	core_cutting_broken = bool(start.get("core_cutting_broken", true))
	core_cutting_level = 1
	cut_cores = 0
	crushing_broken = bool(start.get("crushing_broken", true))
	crushing_level = 1
	crushed_samples = 0
	transport_level = 1

	own_lab_owned = bool(start.get("own_lab_owned", false))
	own_lab_level = 1
	active_lab_contract_id = str(start.get("active_lab_contract", "tezkor_tahlil"))
	auto_send_lab = false
	lab_in_progress = false
	lab_progress = 0.0
	lab_batch_count = 0
	lab_target_site_id = ""
	total_assays_completed = 0
	boost_time_left = 0.0
	boost_multiplier = float(start.get("boost_multiplier", 2.0))

	kontora_levels.clear()
	for room in balance.get("kontora_rooms", []):
		var r_id: String = str(room.get("id", ""))
		if r_id != "":
			kontora_levels[r_id] = 0

	manager_levels.clear()
	for mgr in balance.get("managers", []):
		var m_id: String = str(mgr.get("id", ""))
		if m_id != "":
			manager_levels[m_id] = 0

	sites_state.clear()
	site_order.clear()
	var sites_cfg: Array = balance.get("sites", [])
	for i in range(sites_cfg.size()):
		var cfg: Dictionary = sites_cfg[i]
		var s_id: String = str(cfg.get("id", "site_%d" % i))
		site_order.append(s_id)
		var is_first: bool = bool(cfg.get("unlocked_at_start", false))
		sites_state[s_id] = {
			"id": s_id,
			"unlocked": is_first,
			"survey_done": is_first,
			"survey_progress": 1.0 if is_first else 0.0,
			"assigned_rigs": 1 if is_first else 0,
			"depth_m": 18.0 if is_first else 0.0,
			"drill_meter_accum": 0.0,
			"field_cores": 3 if is_first else 0,
			"assay_done": false,
			"assay_grade_gt": 0.0,
			"quarry_open": false,
			"quarry_level": 1
		}


# ==============================================================================
# SIMULATION STAGES
# ==============================================================================

func _step_sites(dt: float, mult: float) -> void:
	var econ: Dictionary = balance.get("economy", {})
	var survey_dur: float = float(econ.get("survey_duration_sec", 7.0))
	var base_drill: float = float(econ.get("base_drill_speed_m_per_sec", 4.8))
	var meters_per_core: float = float(econ.get("meters_per_core_sample", 10.0))

	var geo_bonus: float = 1.0 + get_kontora_bonus("geologlar") + get_manager_bonus("bosh_geolog")
	var mgr_bonus: float = 1.0 + get_kontora_bonus("menejerlar") + get_manager_bonus("burgulash_ustasi")
	var rig_speed: float = base_drill * (1.0 + float(rig_upgrade_level - 1) * 0.35) * mgr_bonus * mult

	for s_id in site_order:
		var st: Dictionary = sites_state[s_id]
		if not bool(st["unlocked"]):
			continue

		if not bool(st["survey_done"]):
			var prog: float = float(st["survey_progress"]) + (dt * geo_bonus * mult) / maxf(1.0, survey_dur)
			if prog >= 1.0:
				st["survey_progress"] = 1.0
				st["survey_done"] = true
				_add_xp(15.0)
				floating_text_requested.emit(get_site_position(s_id) + Vector3(0.0, 3.4, 0.0), "Qidiruv tugadi!", Color(0.4, 0.96, 0.55))
			else:
				st["survey_progress"] = prog
			continue

		var rigs: int = int(st["assigned_rigs"])
		if rigs <= 0:
			continue
		var cfg: Dictionary = get_site_config(s_id)
		var target_depth: float = float(cfg.get("target_depth_m", 120.0))
		var drilled: float = float(rigs) * rig_speed * dt
		if float(st["depth_m"]) < target_depth:
			st["depth_m"] = minf(target_depth, float(st["depth_m"]) + drilled)

		if int(st["field_cores"]) < 20:
			var acc: float = float(st["drill_meter_accum"]) + drilled
			while acc >= meters_per_core and int(st["field_cores"]) < 20:
				acc -= meters_per_core
				st["field_cores"] = int(st["field_cores"]) + 1
			st["drill_meter_accum"] = acc


func _step_transport(dt: float, mult: float) -> void:
	var cap: int = get_warehouse_capacity()
	if warehouse_cores >= cap:
		return

	var has_field_cores: bool = false
	for s_id in site_order:
		if int(sites_state[s_id]["field_cores"]) > 0:
			has_field_cores = true
			break
	if not has_field_cores:
		return

	var trip_sec: float = get_transport_trip_seconds()
	_transport_timer += dt * mult
	if _transport_timer >= trip_sec:
		_transport_timer = 0.0
		var truck_cap: int = get_transport_capacity()
		var space_left: int = cap - warehouse_cores
		var budget: int = mini(truck_cap, space_left)
		for s_id in site_order:
			if budget <= 0:
				break
			var st: Dictionary = sites_state[s_id]
			var available: int = int(st["field_cores"])
			if available > 0:
				var take: int = mini(available, budget)
				st["field_cores"] = available - take
				warehouse_cores += take
				budget -= take
				core_delivered.emit(s_id, take)
				var base_pos: Vector3 = get_hub_position("baza")
				floating_text_requested.emit(base_pos + Vector3(0.0, 3.6, 0.0), "+%d Kern" % take, Color(1.0, 0.88, 0.35))


func _step_core_cutting(dt: float, mult: float) -> void:
	if core_cutting_broken or warehouse_cores <= 0:
		return
	var speed: float = get_cutting_speed() * mult
	_cutting_accum += speed * dt
	while _cutting_accum >= 1.0 and warehouse_cores > 0:
		_cutting_accum -= 1.0
		warehouse_cores -= 1
		cut_cores += 1


func _step_crushing(dt: float, mult: float) -> void:
	if crushing_broken or cut_cores <= 0:
		return
	var speed: float = get_crushing_speed() * mult
	_crushing_accum += speed * dt
	while _crushing_accum >= 1.0 and cut_cores > 0:
		_crushing_accum -= 1.0
		cut_cores -= 1
		crushed_samples += 1


func _step_lab(dt: float, mult: float) -> void:
	if not lab_in_progress:
		if crushed_samples > 0:
			if own_lab_owned or auto_send_lab or is_manager_hired("bosh_laborant"):
				start_lab_batch()
		return

	var lab_speed_bonus: float = 1.0 + get_manager_bonus("bosh_laborant")
	lab_progress += dt * mult * lab_speed_bonus
	if lab_progress >= lab_duration:
		_complete_lab_batch()


func _complete_lab_batch() -> void:
	lab_in_progress = false
	lab_progress = 0.0
	total_assays_completed += 1

	var target_id: String = lab_target_site_id
	if target_id == "" or not sites_state.has(target_id):
		target_id = _pick_best_site_for_assay()

	var cfg: Dictionary = get_site_config(target_id)
	var st: Dictionary = sites_state[target_id]
	var g_min: float = float(cfg.get("grade_min_gt", 1.8))
	var g_max: float = float(cfg.get("grade_max_gt", 3.4))
	var geo_bonus: float = 1.0 + get_kontora_bonus("geologlar") + get_manager_bonus("bosh_geolog")
	var raw_grade: float = randf_range(g_min, g_max) * lab_active_grade_bonus * geo_bonus
	var grade_gt: float = snappedf(raw_grade, 0.01)

	if not bool(st["assay_done"]) or grade_gt > float(st["assay_grade_gt"]):
		st["assay_grade_gt"] = grade_gt
	st["assay_done"] = true

	var sales_bonus: float = 1.0 + get_kontora_bonus("sotuv") + get_manager_bonus("bosh_laborant")
	var payout: float = roundf((130.0 + grade_gt * 62.0) * float(maxi(1, lab_batch_count)) * sales_bonus)
	cash += payout
	var sample_kg: float = snappedf(grade_gt * float(maxi(1, lab_batch_count)) * 0.004, 0.001)
	gold_kg += sample_kg
	_add_xp(25.0 + float(lab_batch_count) * 5.0)

	var lab_pos: Vector3 = get_hub_position("lab")
	floating_text_requested.emit(lab_pos + Vector3(0.0, 4.2, 0.0), "%.2f g/t  +$%s" % [grade_gt, format_number(payout)], Color(1.0, 0.86, 0.22))
	assay_ready.emit(target_id, grade_gt, payout)
	state_changed.emit()


func _pick_best_site_for_assay() -> String:
	for s_id in site_order:
		var st: Dictionary = sites_state[s_id]
		if bool(st["unlocked"]) and not bool(st["assay_done"]):
			return s_id
	var best: String = site_order[0] if site_order.size() > 0 else "qizilqum"
	for s_id in site_order:
		if bool(sites_state[s_id]["unlocked"]):
			best = s_id
	return best


# ==============================================================================
# PLAYER ACTIONS
# ==============================================================================

func repair_core_cutting() -> bool:
	if not core_cutting_broken:
		return false
	var cost: float = float(balance.get("base_modules", {}).get("core_cutting", {}).get("repair_cost", 350.0))
	if not _spend_cash(cost):
		return false
	core_cutting_broken = false
	_add_xp(30.0)
	floating_text_requested.emit(get_hub_position("baza") + Vector3(-4.2, 3.6, 0.0), "Kesish Sexi Ta'mirlandi!", Color(0.35, 0.96, 0.55))
	state_changed.emit()
	return true


func repair_crushing() -> bool:
	if not crushing_broken:
		return false
	var cost: float = float(balance.get("base_modules", {}).get("crushing", {}).get("repair_cost", 500.0))
	if not _spend_cash(cost):
		return false
	crushing_broken = false
	_add_xp(35.0)
	floating_text_requested.emit(get_hub_position("baza") + Vector3(4.2, 3.6, 0.0), "Maydalash Sexi Ta'mirlandi!", Color(0.35, 0.96, 0.55))
	state_changed.emit()
	return true


func upgrade_warehouse() -> bool:
	var cost: float = get_warehouse_upgrade_cost()
	if not _spend_cash(cost):
		return false
	warehouse_level += 1
	_add_xp(18.0)
	state_changed.emit()
	return true


func upgrade_core_cutting() -> bool:
	if core_cutting_broken:
		return repair_core_cutting()
	var cost: float = get_cutting_upgrade_cost()
	if not _spend_cash(cost):
		return false
	core_cutting_level += 1
	_add_xp(18.0)
	state_changed.emit()
	return true


func upgrade_crushing() -> bool:
	if crushing_broken:
		return repair_crushing()
	var cost: float = get_crushing_upgrade_cost()
	if not _spend_cash(cost):
		return false
	crushing_level += 1
	_add_xp(20.0)
	state_changed.emit()
	return true


func upgrade_transport() -> bool:
	var cost: float = get_transport_upgrade_cost()
	if not _spend_cash(cost):
		return false
	transport_level += 1
	_add_xp(20.0)
	state_changed.emit()
	return true


func buy_drilling_rig() -> bool:
	var cost: float = get_buy_rig_cost()
	if not _spend_cash(cost):
		return false
	drilling_rigs_total += 1
	_add_xp(30.0)
	state_changed.emit()
	return true


func upgrade_drilling_rigs() -> bool:
	var cost: float = get_upgrade_rig_cost()
	if not _spend_cash(cost):
		return false
	rig_upgrade_level += 1
	_add_xp(22.0)
	state_changed.emit()
	return true


func assign_rig_to_site(site_id: String, delta_rigs: int) -> bool:
	if not sites_state.has(site_id):
		return false
	var st: Dictionary = sites_state[site_id]
	if not bool(st["unlocked"]) or not bool(st["survey_done"]):
		return false
	if delta_rigs > 0:
		if get_free_rigs() < delta_rigs:
			return false
		st["assigned_rigs"] = int(st["assigned_rigs"]) + delta_rigs
	elif delta_rigs < 0:
		if int(st["assigned_rigs"]) + delta_rigs < 0:
			return false
		st["assigned_rigs"] = int(st["assigned_rigs"]) + delta_rigs
	state_changed.emit()
	return true


func unlock_site(site_id: String) -> bool:
	if not sites_state.has(site_id):
		return false
	var st: Dictionary = sites_state[site_id]
	if bool(st["unlocked"]):
		return false
	var cfg: Dictionary = get_site_config(site_id)
	var cost: float = float(cfg.get("unlock_cost", 0.0))
	if not _spend_cash(cost):
		return false
	st["unlocked"] = true
	st["survey_done"] = false
	st["survey_progress"] = 0.0
	_add_xp(50.0)
	floating_text_requested.emit(get_site_position(site_id) + Vector3(0.0, 3.8, 0.0), "Maydon Ochildi!", Color(1.0, 0.85, 0.25))
	state_changed.emit()
	return true


func open_quarry(site_id: String) -> bool:
	if not can_open_quarry(site_id):
		return false
	var cfg: Dictionary = get_site_config(site_id)
	var cost: float = float(cfg.get("quarry_open_cost", 1500.0))
	if not _spend_cash(cost):
		return false
	var st: Dictionary = sites_state[site_id]
	st["quarry_open"] = true
	st["quarry_level"] = 1
	var inc: float = get_site_quarry_income(site_id)
	_add_xp(90.0)
	floating_text_requested.emit(get_site_position(site_id) + Vector3(0.0, 4.4, 0.0), "KARYER OCHILDI! +$%s/s" % format_number(inc), Color(1.0, 0.84, 0.15))
	quarry_opened.emit(site_id, inc)
	state_changed.emit()
	return true


func upgrade_quarry(site_id: String) -> bool:
	if not sites_state.has(site_id):
		return false
	var st: Dictionary = sites_state[site_id]
	if not bool(st["quarry_open"]):
		return false
	var cost: float = get_quarry_upgrade_cost(site_id)
	if not _spend_cash(cost):
		return false
	st["quarry_level"] = int(st["quarry_level"]) + 1
	_add_xp(35.0)
	floating_text_requested.emit(get_site_position(site_id) + Vector3(0.0, 4.0, 0.0), "Karyer Lv.%d!" % int(st["quarry_level"]), Color(1.0, 0.88, 0.3))
	state_changed.emit()
	return true


func select_lab_contract(contract_id: String) -> void:
	for c in balance.get("lab_contracts", []):
		if str(c.get("id", "")) == contract_id:
			active_lab_contract_id = contract_id
			state_changed.emit()
			return


func buy_own_lab() -> bool:
	if own_lab_owned:
		return false
	var cost: float = float(balance.get("own_lab", {}).get("purchase_cost", 16000.0))
	if not _spend_cash(cost):
		return false
	own_lab_owned = true
	own_lab_level = 1
	_add_xp(120.0)
	floating_text_requested.emit(get_hub_position("lab") + Vector3(0.0, 4.4, 0.0), "Shaxsiy Lab Sotib Olindi!", Color(0.35, 0.92, 1.0))
	state_changed.emit()
	return true


func upgrade_own_lab() -> bool:
	if not own_lab_owned:
		return false
	var cost: float = get_own_lab_upgrade_cost()
	if not _spend_cash(cost):
		return false
	own_lab_level += 1
	_add_xp(40.0)
	state_changed.emit()
	return true


func start_lab_batch(preferred_site_id: String = "") -> bool:
	if lab_in_progress or crushed_samples <= 0:
		return false

	if own_lab_owned:
		var own_cfg: Dictionary = balance.get("own_lab", {})
		var batch_max: int = int(own_cfg.get("base_batch_size", 8)) + (own_lab_level - 1) * 2
		var take: int = mini(crushed_samples, batch_max)
		crushed_samples -= take
		lab_batch_count = take
		lab_duration = maxf(1.5, float(own_cfg.get("base_duration_sec", 4.0)) * pow(0.92, float(own_lab_level - 1)))
		lab_active_grade_bonus = float(own_cfg.get("base_grade_bonus", 1.30)) + float(own_lab_level - 1) * 0.08
	else:
		var contract: Dictionary = get_active_lab_contract()
		var cost: float = float(contract.get("cost_per_batch", 220.0))
		if not _spend_cash(cost):
			return false
		var batch_max: int = int(contract.get("batch_size", 4))
		var take: int = mini(crushed_samples, batch_max)
		crushed_samples -= take
		lab_batch_count = take
		lab_duration = float(contract.get("duration_sec", 10.0))
		lab_active_grade_bonus = float(contract.get("grade_bonus", 1.0))

	lab_target_site_id = preferred_site_id if preferred_site_id != "" else _pick_best_site_for_assay()
	lab_progress = 0.0
	lab_in_progress = true
	state_changed.emit()
	return true


func upgrade_kontora_room(room_id: String) -> bool:
	var cfg: Dictionary = get_kontora_room_config(room_id)
	if cfg.is_empty():
		return false
	var cur_lvl: int = int(kontora_levels.get(room_id, 0))
	var max_lvl: int = int(cfg.get("max_level", 15))
	if cur_lvl >= max_lvl:
		return false
	var cost: float = get_kontora_upgrade_cost(room_id)
	if not _spend_cash(cost):
		return false
	kontora_levels[room_id] = cur_lvl + 1
	_add_xp(30.0)
	floating_text_requested.emit(get_hub_position("kontora") + Vector3(0.0, 4.0, 0.0), "%s Lv.%d" % [str(cfg.get("name", room_id)), cur_lvl + 1], Color(0.55, 0.85, 1.0))
	state_changed.emit()
	return true


func hire_or_upgrade_manager(manager_id: String) -> bool:
	var cfg: Dictionary = get_manager_config(manager_id)
	if cfg.is_empty():
		return false
	var cur_lvl: int = get_manager_level(manager_id)
	var max_lvl: int = int(cfg.get("max_level", 10))
	if cur_lvl >= max_lvl:
		return false
	var cost: float = get_manager_cost(manager_id)
	if not _spend_cash(cost):
		return false
	manager_levels[manager_id] = cur_lvl + 1
	_add_xp(35.0)
	var label_msg: String = "%s Yollanildi!" % str(cfg.get("title", manager_id)) if cur_lvl == 0 else "%s Lv.%d!" % [str(cfg.get("title", manager_id)), cur_lvl + 1]
	floating_text_requested.emit(get_hub_position("baza") + Vector3(0.0, 4.4, 0.0), label_msg, Color(1.0, 0.84, 0.24))
	state_changed.emit()
	return true


func activate_boost() -> void:
	var dur: float = float(balance.get("starting_state", {}).get("boost_duration_sec", 60.0))
	boost_time_left = dur
	floating_text_requested.emit(get_hub_position("baza") + Vector3(0.0, 4.8, 0.0), "2x TEZLIK FAOL!", Color(1.0, 0.74, 0.12))
	state_changed.emit()


# ==============================================================================
# GETTERS & FORMULAS
# ==============================================================================

func get_global_speed_multiplier() -> float:
	return boost_multiplier if boost_time_left > 0.0 else 1.0


func get_kontora_bonus(room_id: String) -> float:
	var cfg: Dictionary = get_kontora_room_config(room_id)
	var per_lvl: float = float(cfg.get("bonus_per_level", 0.08))
	return float(kontora_levels.get(room_id, 0)) * per_lvl


func get_kontora_room_config(room_id: String) -> Dictionary:
	for r in balance.get("kontora_rooms", []):
		if str(r.get("id", "")) == room_id:
			return r
	return {}


func get_kontora_upgrade_cost(room_id: String) -> float:
	var cfg: Dictionary = get_kontora_room_config(room_id)
	var cur_lvl: int = int(kontora_levels.get(room_id, 0))
	var base_cost: float = float(cfg.get("base_cost", 800.0))
	var mult: float = float(cfg.get("cost_mult", 1.65))
	return roundf(base_cost * pow(mult, float(cur_lvl)))


func get_manager_config(manager_id: String) -> Dictionary:
	for m in balance.get("managers", []):
		if str(m.get("id", "")) == manager_id:
			return m
	return {}


func get_manager_level(manager_id: String) -> int:
	return int(manager_levels.get(manager_id, 0))


func is_manager_hired(manager_id: String) -> bool:
	return get_manager_level(manager_id) > 0


func get_manager_bonus(manager_id: String) -> float:
	var cfg: Dictionary = get_manager_config(manager_id)
	var per_lvl: float = float(cfg.get("bonus_per_level", 0.15))
	return float(get_manager_level(manager_id)) * per_lvl


func get_manager_cost(manager_id: String) -> float:
	var cfg: Dictionary = get_manager_config(manager_id)
	var lvl: int = get_manager_level(manager_id)
	if lvl <= 0:
		return float(cfg.get("hire_cost", 500.0))
	var base_c: float = float(cfg.get("upgrade_base", 800.0))
	var mult: float = float(cfg.get("upgrade_mult", 1.75))
	return roundf(base_c * pow(mult, float(lvl - 1)))


func get_site_config(site_id: String) -> Dictionary:
	for s in balance.get("sites", []):
		if str(s.get("id", "")) == site_id:
			return s
	return {}


func get_site_position(site_id: String) -> Vector3:
	var cfg: Dictionary = get_site_config(site_id)
	var arr: Array = cfg.get("position", [0.0, 0.0, -8.0])
	return Vector3(float(arr[0]), float(arr[1]), float(arr[2]))


func get_hub_position(hub_id: String) -> Vector3:
	var hubs: Dictionary = balance.get("city_hubs", {})
	var arr: Array = hubs.get(hub_id, {}).get("position", [0.0, 0.0, 4.0])
	return Vector3(float(arr[0]), float(arr[1]), float(arr[2]))


func get_free_rigs() -> int:
	var used: int = 0
	for s_id in site_order:
		used += int(sites_state[s_id]["assigned_rigs"])
	return maxi(0, drilling_rigs_total - used)


func get_warehouse_capacity() -> int:
	var cfg: Dictionary = balance.get("base_modules", {}).get("warehouse", {})
	return int(cfg.get("base_capacity", 24)) + (warehouse_level - 1) * int(cfg.get("capacity_per_level", 14))


func get_warehouse_upgrade_cost() -> float:
	var cfg: Dictionary = balance.get("base_modules", {}).get("warehouse", {})
	return roundf(float(cfg.get("upgrade_cost_base", 600.0)) * pow(float(cfg.get("upgrade_cost_mult", 1.55)), float(warehouse_level - 1)))


func get_cutting_speed() -> float:
	if core_cutting_broken:
		return 0.0
	var cfg: Dictionary = balance.get("base_modules", {}).get("core_cutting", {})
	var base_spd: float = float(cfg.get("base_speed", 0.55)) + float(core_cutting_level - 1) * float(cfg.get("speed_per_level", 0.25))
	return base_spd * (1.0 + get_kontora_bonus("menejerlar") + get_manager_bonus("kesish_ustasi"))


func get_cutting_upgrade_cost() -> float:
	var cfg: Dictionary = balance.get("base_modules", {}).get("core_cutting", {})
	if core_cutting_broken:
		return float(cfg.get("repair_cost", 350.0))
	return roundf(float(cfg.get("upgrade_cost_base", 550.0)) * pow(float(cfg.get("upgrade_cost_mult", 1.55)), float(core_cutting_level - 1)))


func get_crushing_speed() -> float:
	if crushing_broken:
		return 0.0
	var cfg: Dictionary = balance.get("base_modules", {}).get("crushing", {})
	var base_spd: float = float(cfg.get("base_speed", 0.50)) + float(crushing_level - 1) * float(cfg.get("speed_per_level", 0.22))
	return base_spd * (1.0 + get_kontora_bonus("menejerlar") + get_manager_bonus("maydalash_ustasi"))


func get_crushing_upgrade_cost() -> float:
	var cfg: Dictionary = balance.get("base_modules", {}).get("crushing", {})
	if crushing_broken:
		return float(cfg.get("repair_cost", 500.0))
	return roundf(float(cfg.get("upgrade_cost_base", 750.0)) * pow(float(cfg.get("upgrade_cost_mult", 1.58)), float(crushing_level - 1)))


func get_transport_capacity() -> int:
	var cfg: Dictionary = balance.get("base_modules", {}).get("transport", {})
	var base_cap: int = int(cfg.get("base_capacity", 6)) + (transport_level - 1) * int(cfg.get("capacity_per_level", 4))
	return int(roundf(float(base_cap) * (1.0 + get_kontora_bonus("logistika") + get_manager_bonus("logistika_boshligi"))))


func get_transport_trip_seconds() -> float:
	var cfg: Dictionary = balance.get("base_modules", {}).get("transport", {})
	var base_sec: float = float(cfg.get("base_trip_sec", 6.5))
	var spd_mult: float = 1.0 + float(transport_level - 1) * 0.14 + get_kontora_bonus("logistika") + get_manager_bonus("logistika_boshligi")
	return maxf(1.8, base_sec / spd_mult)


func get_transport_upgrade_cost() -> float:
	var cfg: Dictionary = balance.get("base_modules", {}).get("transport", {})
	return roundf(float(cfg.get("upgrade_cost_base", 700.0)) * pow(float(cfg.get("upgrade_cost_mult", 1.60)), float(transport_level - 1)))


func get_buy_rig_cost() -> float:
	var econ: Dictionary = balance.get("economy", {})
	return roundf(float(econ.get("rig_buy_cost_base", 1400.0)) * pow(float(econ.get("rig_buy_cost_mult", 1.85)), float(drilling_rigs_total - 1)))


func get_upgrade_rig_cost() -> float:
	var econ: Dictionary = balance.get("economy", {})
	return roundf(float(econ.get("rig_upgrade_cost_base", 500.0)) * pow(float(econ.get("rig_upgrade_cost_mult", 1.55)), float(rig_upgrade_level - 1)))


func get_active_lab_contract() -> Dictionary:
	for c in balance.get("lab_contracts", []):
		if str(c.get("id", "")) == active_lab_contract_id:
			return c
	var list: Array = balance.get("lab_contracts", [])
	return list[0] if list.size() > 0 else {}


func get_own_lab_upgrade_cost() -> float:
	var cfg: Dictionary = balance.get("own_lab", {})
	return roundf(float(cfg.get("upgrade_cost_base", 4500.0)) * pow(float(cfg.get("upgrade_cost_mult", 1.65)), float(own_lab_level - 1)))


func can_open_quarry(site_id: String) -> bool:
	if not sites_state.has(site_id):
		return false
	var st: Dictionary = sites_state[site_id]
	if not bool(st["unlocked"]) or bool(st["quarry_open"]):
		return false
	var cfg: Dictionary = get_site_config(site_id)
	var target_depth: float = float(cfg.get("target_depth_m", 120.0))
	return float(st["depth_m"]) >= target_depth and bool(st["assay_done"])


func get_site_quarry_income(site_id: String) -> float:
	if not sites_state.has(site_id):
		return 0.0
	var st: Dictionary = sites_state[site_id]
	if not bool(st["quarry_open"]):
		return 0.0
	var cfg: Dictionary = get_site_config(site_id)
	var base_inc: float = float(cfg.get("base_quarry_income", 45.0))
	var grade_factor: float = maxf(1.0, float(st["assay_grade_gt"]) / maxf(1.0, float(cfg.get("grade_min_gt", 1.8))))
	var lvl_factor: float = 1.0 + float(int(st["quarry_level"]) - 1) * 0.55
	var sales_bonus: float = 1.0 + get_kontora_bonus("sotuv") + get_manager_bonus("logistika_boshligi")
	return base_inc * grade_factor * lvl_factor * sales_bonus * get_global_speed_multiplier()


func get_quarry_upgrade_cost(site_id: String) -> float:
	var cfg: Dictionary = get_site_config(site_id)
	var lvl: int = int(sites_state.get(site_id, {}).get("quarry_level", 1))
	return roundf(float(cfg.get("quarry_upgrade_base", 900.0)) * pow(1.62, float(lvl - 1)))


func get_total_passive_income_per_sec() -> float:
	var total: float = 0.0
	for s_id in site_order:
		total += get_site_quarry_income(s_id)
	return total


func get_xp_for_next_level() -> float:
	var econ: Dictionary = balance.get("economy", {})
	return roundf(float(econ.get("xp_per_level_base", 100.0)) * pow(float(econ.get("xp_per_level_mult", 1.45)), float(level - 1)))


func get_current_quest() -> Dictionary:
	if core_cutting_broken:
		return {
			"title": "Topshiriq: 1. Bazada Kern Kesish sexini ta'mirlang ($350)",
			"target_type": "hub",
			"target_id": "baza"
		}
	if crushing_broken:
		return {
			"title": "Topshiriq: 2-Bosqichli Maydalash sexini ta'mirlang ($500)",
			"target_type": "hub",
			"target_id": "baza"
		}
	if total_assays_completed == 0:
		return {
			"title": "Topshiriq: 2. Laboratoriyada birinchi tahlilni o'tkazing",
			"target_type": "hub",
			"target_id": "lab"
		}
	var first_id: String = site_order[0] if site_order.size() > 0 else "qizilqum"
	if sites_state.has(first_id) and not bool(sites_state[first_id]["quarry_open"]):
		return {
			"title": "Topshiriq: Qizilqum Chekkasida Oltin Karyerini oching",
			"target_type": "site",
			"target_id": first_id
		}
	if not is_manager_hired("bosh_geolog") and not is_manager_hired("burgulash_ustasi"):
		return {
			"title": "Topshiriq: Menejerlar bo'limidan birinchi mutaxassisni yollang",
			"target_type": "managers",
			"target_id": ""
		}
	if not own_lab_owned:
		return {
			"title": "Topshiriq: Shaxsiy Laboratoriya sotib oling va yangi konlar oching",
			"target_type": "hub",
			"target_id": "lab"
		}
	return {
		"title": "Topshiriq: Muruntov Chuqurligigacha barcha 6 ta konni rivojlantiring",
		"target_type": "map",
		"target_id": ""
	}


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
	_last_save_unix = Time.get_unix_time_from_system()
	var payload: Dictionary = {
		"version": 2,
		"saved_at": _last_save_unix,
		"cash": cash,
		"gold_kg": gold_kg,
		"level": level,
		"xp": xp,
		"drilling_rigs_total": drilling_rigs_total,
		"rig_upgrade_level": rig_upgrade_level,
		"warehouse_level": warehouse_level,
		"warehouse_cores": warehouse_cores,
		"core_cutting_broken": core_cutting_broken,
		"core_cutting_level": core_cutting_level,
		"cut_cores": cut_cores,
		"crushing_broken": crushing_broken,
		"crushing_level": crushing_level,
		"crushed_samples": crushed_samples,
		"transport_level": transport_level,
		"own_lab_owned": own_lab_owned,
		"own_lab_level": own_lab_level,
		"active_lab_contract_id": active_lab_contract_id,
		"auto_send_lab": auto_send_lab,
		"total_assays_completed": total_assays_completed,
		"kontora_levels": kontora_levels,
		"manager_levels": manager_levels,
		"sites_state": sites_state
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
	drilling_rigs_total = int(data.get("drilling_rigs_total", drilling_rigs_total))
	rig_upgrade_level = int(data.get("rig_upgrade_level", rig_upgrade_level))
	warehouse_level = int(data.get("warehouse_level", warehouse_level))
	warehouse_cores = int(data.get("warehouse_cores", warehouse_cores))
	core_cutting_broken = bool(data.get("core_cutting_broken", core_cutting_broken))
	core_cutting_level = int(data.get("core_cutting_level", core_cutting_level))
	cut_cores = int(data.get("cut_cores", cut_cores))
	crushing_broken = bool(data.get("crushing_broken", crushing_broken))
	crushing_level = int(data.get("crushing_level", crushing_level))
	crushed_samples = int(data.get("crushed_samples", crushed_samples))
	transport_level = int(data.get("transport_level", transport_level))
	own_lab_owned = bool(data.get("own_lab_owned", own_lab_owned))
	own_lab_level = int(data.get("own_lab_level", own_lab_level))
	active_lab_contract_id = str(data.get("active_lab_contract_id", active_lab_contract_id))
	auto_send_lab = bool(data.get("auto_send_lab", auto_send_lab))
	total_assays_completed = int(data.get("total_assays_completed", total_assays_completed))

	var saved_kontora: Variant = data.get("kontora_levels", {})
	if typeof(saved_kontora) == TYPE_DICTIONARY:
		for k in saved_kontora.keys():
			kontora_levels[str(k)] = int(saved_kontora[k])

	var saved_managers: Variant = data.get("manager_levels", {})
	if typeof(saved_managers) == TYPE_DICTIONARY:
		for m in saved_managers.keys():
			manager_levels[str(m)] = int(saved_managers[m])

	var saved_sites: Variant = data.get("sites_state", {})
	if typeof(saved_sites) == TYPE_DICTIONARY:
		for s_id in site_order:
			if saved_sites.has(s_id) and typeof(saved_sites[s_id]) == TYPE_DICTIONARY:
				var src: Dictionary = saved_sites[s_id]
				var dst: Dictionary = sites_state[s_id]
				for field in dst.keys():
					if src.has(field):
						dst[field] = src[field]

	var saved_at: float = float(data.get("saved_at", 0.0))
	if saved_at > 0.0:
		var now_unix: float = Time.get_unix_time_from_system()
		var elapsed: float = maxf(0.0, now_unix - saved_at)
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
