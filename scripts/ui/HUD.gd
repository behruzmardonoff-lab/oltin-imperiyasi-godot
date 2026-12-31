extends CanvasLayer

## Oltin Imperiyasi - 9:16 Mobile HUD (TV Empire Tycoon + Truck Depot architecture)
## Bottom tabs: ⛏️ Dala | 🏭 Sexlar | 🏢 Kontora | 📜 Shartnomalar
## Tapping any 3D pad or cutaway room opens its TV Empire-style bottom card.

signal switch_scene_requested(scene_name: String)

var _active_tab: String = "dala"
var _active_sheet_type: String = "" # "", "field", "workshop", "kontora", "contracts"
var _active_sheet_id: String = ""
var _last_completed_banner: String = ""

var _lbl_level: Label
var _lbl_gold: Label
var _lbl_cash: Label
var _lbl_income: Label
var _lbl_contract_name: Label
var _lbl_contract_depth: Label
var _bar_contract_depth: ProgressBar
var _btn_boost: Button
var _btn_quest: Button

var _offline_panel: PanelContainer
var _offline_label: Label

var _sheet_panel: PanelContainer
var _sheet_title: Label
var _sheet_scroll: ScrollContainer
var _sheet_body: VBoxContainer
var _last_sheet_refresh_ms: int = 0

var _nav_buttons: Dictionary = {}

var _style_card: StyleBoxFlat
var _style_panel: StyleBoxFlat
var _style_btn: StyleBoxFlat
var _style_btn_gold: StyleBoxFlat
var _style_btn_warn: StyleBoxFlat
var _style_btn_green: StyleBoxFlat
var _style_btn_nav: StyleBoxFlat
var _style_btn_nav_active: StyleBoxFlat


func _ready() -> void:
	layer = 10
	_init_styles()
	_build_ui()
	GameState.state_changed.connect(_refresh_hud)
	GameState.offline_earnings_calculated.connect(_on_offline_earnings)
	GameState.contract_completed.connect(_on_contract_completed)
	_refresh_hud()


func open_field_sheet() -> void:
	_active_sheet_type = "field"
	_active_sheet_id = ""
	_sheet_panel.visible = true
	_rebuild_sheet()


func open_workshop_room_sheet(room_id: String) -> void:
	_active_sheet_type = "workshop"
	_active_sheet_id = room_id
	_sheet_panel.visible = true
	_rebuild_sheet()


func open_kontora_room_sheet(room_id: String) -> void:
	_active_sheet_type = "kontora"
	_active_sheet_id = room_id
	_sheet_panel.visible = true
	_rebuild_sheet()


func open_contracts_modal() -> void:
	_active_sheet_type = "contracts"
	_active_sheet_id = ""
	_sheet_panel.visible = true
	_rebuild_sheet()


func close_sheet() -> void:
	_active_sheet_type = ""
	_active_sheet_id = ""
	if _sheet_panel != null:
		_sheet_panel.visible = false


# ==============================================================================
# UI CONSTRUCTION
# ==============================================================================

func _init_styles() -> void:
	_style_panel = _make_style(Color(0.07, 0.10, 0.16, 0.95), Color(0.90, 0.72, 0.18, 0.90), 2, 14)
	_style_card = _make_style(Color(0.12, 0.16, 0.24, 0.96), Color(0.28, 0.36, 0.48, 0.85), 1, 10)
	_style_btn = _make_style(Color(0.17, 0.24, 0.36, 1.0), Color(0.36, 0.46, 0.60, 1.0), 1, 8)
	_style_btn_gold = _make_style(Color(0.76, 0.56, 0.08, 1.0), Color(0.98, 0.82, 0.24, 1.0), 2, 8)
	_style_btn_warn = _make_style(Color(0.78, 0.32, 0.08, 1.0), Color(1.0, 0.62, 0.20, 1.0), 2, 8)
	_style_btn_green = _make_style(Color(0.12, 0.52, 0.32, 1.0), Color(0.32, 0.88, 0.56, 1.0), 2, 8)
	_style_btn_nav = _make_style(Color(0.10, 0.14, 0.22, 0.96), Color(0.45, 0.52, 0.64, 0.75), 1, 10)
	_style_btn_nav_active = _make_style(Color(0.22, 0.18, 0.08, 0.98), Color(0.98, 0.80, 0.20, 1.0), 2, 10)


func _build_ui() -> void:
	var root: Control = $Root
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE

	# --- TOP RESOURCE BAR + QUEST STRIP ---
	var top_vbox := VBoxContainer.new()
	top_vbox.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_vbox.offset_left = 10
	top_vbox.offset_top = 10
	top_vbox.offset_right = -10
	top_vbox.offset_bottom = 140
	top_vbox.add_theme_constant_override("separation", 6)
	top_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top_vbox)

	var res_panel := PanelContainer.new()
	res_panel.add_theme_stylebox_override("panel", _style_panel)
	top_vbox.add_child(res_panel)

	var res_margin := MarginContainer.new()
	res_margin.add_theme_constant_override("margin_left", 10)
	res_margin.add_theme_constant_override("margin_right", 10)
	res_margin.add_theme_constant_override("margin_top", 7)
	res_margin.add_theme_constant_override("margin_bottom", 7)
	res_panel.add_child(res_margin)

	var res_vbox := VBoxContainer.new()
	res_vbox.add_theme_constant_override("separation", 5)
	res_margin.add_child(res_vbox)

	var res_hbox := HBoxContainer.new()
	res_hbox.add_theme_constant_override("separation", 8)
	res_vbox.add_child(res_hbox)

	var lvl_box := VBoxContainer.new()
	lvl_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	res_hbox.add_child(lvl_box)
	lvl_box.add_child(_make_small_label("DARAJA", Color(0.68, 0.75, 0.85)))
	_lbl_level = _make_value_label("Lv.1", Color(0.55, 0.86, 1.0))
	lvl_box.add_child(_lbl_level)

	var gold_box := VBoxContainer.new()
	gold_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	res_hbox.add_child(gold_box)
	gold_box.add_child(_make_small_label("OLTIN", Color(0.95, 0.82, 0.35)))
	_lbl_gold = _make_value_label("0.00 kg", Color(1.0, 0.86, 0.24))
	gold_box.add_child(_lbl_gold)

	var cash_box := VBoxContainer.new()
	cash_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	res_hbox.add_child(cash_box)
	cash_box.add_child(_make_small_label("PUL", Color(0.50, 0.90, 0.65)))
	_lbl_cash = _make_value_label("$1,200", Color(0.40, 0.96, 0.60))
	cash_box.add_child(_lbl_cash)
	_lbl_income = _make_small_label("+$0/s", Color(0.75, 0.95, 0.82))
	cash_box.add_child(_lbl_income)

	_btn_boost = _make_action_btn("2x", _style_btn_gold)
	_btn_boost.custom_minimum_size = Vector2(64, 40)
	_btn_boost.pressed.connect(func() -> void: GameState.activate_boost())
	res_hbox.add_child(_btn_boost)

	# Active contract depth progress strip (e.g. 142m / 300m)
	var depth_hbox := HBoxContainer.new()
	depth_hbox.add_theme_constant_override("separation", 6)
	res_vbox.add_child(depth_hbox)

	_lbl_contract_name = Label.new()
	_lbl_contract_name.text = "⛏️ Shartnoma"
	_lbl_contract_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lbl_contract_name.add_theme_font_size_override("font_size", 12)
	_lbl_contract_name.add_theme_color_override("font_color", Color(0.84, 0.90, 0.98))
	depth_hbox.add_child(_lbl_contract_name)

	_lbl_contract_depth = Label.new()
	_lbl_contract_depth.text = "0m / 300m"
	_lbl_contract_depth.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_lbl_contract_depth.add_theme_font_size_override("font_size", 12)
	_lbl_contract_depth.add_theme_color_override("font_color", Color(1.0, 0.88, 0.34))
	depth_hbox.add_child(_lbl_contract_depth)

	_bar_contract_depth = ProgressBar.new()
	_bar_contract_depth.custom_minimum_size = Vector2(0, 6)
	_bar_contract_depth.show_percentage = false
	_bar_contract_depth.max_value = 300.0
	_bar_contract_depth.value = 0.0
	_bar_contract_depth.add_theme_stylebox_override("background", _make_style(Color(0.14, 0.19, 0.28, 1.0), Color(0.24, 0.30, 0.42, 0.7), 1, 3))
	_bar_contract_depth.add_theme_stylebox_override("fill", _make_style(Color(0.96, 0.76, 0.14, 1.0), Color(1.0, 0.88, 0.38, 1.0), 0, 3))
	res_vbox.add_child(_bar_contract_depth)

	_btn_quest = Button.new()
	_btn_quest.text = "Topshiriq yuklanmoqda..."
	_btn_quest.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_btn_quest.add_theme_font_size_override("font_size", 13)
	_btn_quest.add_theme_color_override("font_color", Color(1.0, 0.93, 0.65))
	_btn_quest.add_theme_stylebox_override("normal", _style_card)
	_btn_quest.add_theme_stylebox_override("hover", _style_btn)
	_btn_quest.add_theme_stylebox_override("pressed", _style_btn_gold)
	_btn_quest.custom_minimum_size = Vector2(0, 36)
	_btn_quest.pressed.connect(_on_quest_pressed)
	top_vbox.add_child(_btn_quest)

	_offline_panel = PanelContainer.new()
	_offline_panel.add_theme_stylebox_override("panel", _style_panel)
	_offline_panel.visible = false
	top_vbox.add_child(_offline_panel)

	var off_hbox := HBoxContainer.new()
	off_hbox.add_theme_constant_override("separation", 8)
	_offline_panel.add_child(off_hbox)
	_offline_label = Label.new()
	_offline_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_offline_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	_offline_label.add_theme_font_size_override("font_size", 13)
	_offline_label.add_theme_color_override("font_color", Color(0.55, 1.0, 0.68))
	off_hbox.add_child(_offline_label)
	var off_close := _make_action_btn("OK", _style_btn_green)
	off_close.custom_minimum_size = Vector2(54, 32)
	off_close.pressed.connect(func() -> void: _offline_panel.visible = false)
	off_hbox.add_child(off_close)

	# --- BOTTOM SHEET / MODAL PANEL ---
	_sheet_panel = PanelContainer.new()
	_sheet_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_sheet_panel.offset_left = 10
	_sheet_panel.offset_right = -10
	_sheet_panel.offset_bottom = -84
	_sheet_panel.offset_top = -500
	_sheet_panel.add_theme_stylebox_override("panel", _style_panel)
	_sheet_panel.visible = false
	root.add_child(_sheet_panel)

	var sheet_margin := MarginContainer.new()
	sheet_margin.add_theme_constant_override("margin_left", 12)
	sheet_margin.add_theme_constant_override("margin_right", 12)
	sheet_margin.add_theme_constant_override("margin_top", 10)
	sheet_margin.add_theme_constant_override("margin_bottom", 10)
	_sheet_panel.add_child(sheet_margin)

	var sheet_vbox := VBoxContainer.new()
	sheet_vbox.add_theme_constant_override("separation", 8)
	sheet_margin.add_child(sheet_vbox)

	var header := HBoxContainer.new()
	sheet_vbox.add_child(header)

	_sheet_title = Label.new()
	_sheet_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sheet_title.add_theme_font_size_override("font_size", 18)
	_sheet_title.add_theme_color_override("font_color", Color(1.0, 0.86, 0.30))
	header.add_child(_sheet_title)

	var btn_close := _make_action_btn("X", _style_btn)
	btn_close.custom_minimum_size = Vector2(36, 32)
	btn_close.pressed.connect(close_sheet)
	header.add_child(btn_close)

	_sheet_scroll = ScrollContainer.new()
	_sheet_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_sheet_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sheet_vbox.add_child(_sheet_scroll)

	_sheet_body = VBoxContainer.new()
	_sheet_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sheet_body.add_theme_constant_override("separation", 8)
	_sheet_scroll.add_child(_sheet_body)

	# --- BOTTOM 4-TAB BAR ---
	var nav_bar := HBoxContainer.new()
	nav_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	nav_bar.offset_left = 8
	nav_bar.offset_right = -8
	nav_bar.offset_top = -74
	nav_bar.offset_bottom = -10
	nav_bar.add_theme_constant_override("separation", 6)
	root.add_child(nav_bar)

	var tabs: Array = [
		["dala", "⛏️ Dala"],
		["sexlar", "🏭 Sexlar"],
		["kontora", "🏢 Kontora"],
		["shartnomalar", "📜 Shartnomalar"]
	]
	for t in tabs:
		var t_id: String = str(t[0])
		var b := _make_nav_btn(str(t[1]))
		b.pressed.connect(func() -> void: _on_tab_pressed(t_id))
		nav_bar.add_child(b)
		_nav_buttons[t_id] = b


func _on_tab_pressed(tab_id: String) -> void:
	if tab_id == "shartnomalar":
		open_contracts_modal()
		return
	_active_tab = tab_id
	close_sheet()
	switch_scene_requested.emit(tab_id)
	_update_nav_styles()


func _update_nav_styles() -> void:
	for k in _nav_buttons.keys():
		var b: Button = _nav_buttons[k]
		var is_act: bool = (k == _active_tab) or (k == "shartnomalar" and _active_sheet_type == "contracts")
		b.add_theme_stylebox_override("normal", _style_btn_nav_active if is_act else _style_btn_nav)


# ==============================================================================
# REFRESH & SHEET BUILDERS
# ==============================================================================

func _refresh_hud() -> void:
	if _lbl_level == null:
		return
	_lbl_level.text = "Lv.%d" % GameState.level
	_lbl_gold.text = "%.2f kg" % GameState.gold_kg
	_lbl_cash.text = "$%s" % GameState.format_number(GameState.cash)
	_lbl_income.text = "+$%s/s" % GameState.format_number(GameState.get_total_passive_income_per_sec())

	var active_cfg: Dictionary = GameState.get_active_contract_config()
	var target_depth: float = maxf(1.0, float(active_cfg.get("target_depth_m", 300.0)))
	if _lbl_contract_name != null:
		_lbl_contract_name.text = "⛏️ %s" % str(active_cfg.get("name", "Shartnoma"))
	if _lbl_contract_depth != null:
		if GameState.contract_completed_ready:
			_lbl_contract_depth.text = "BAJARILDI! (%.0fm)" % target_depth
			_lbl_contract_depth.add_theme_color_override("font_color", Color(0.42, 1.0, 0.62))
		else:
			_lbl_contract_depth.text = "%.0fm / %.0fm" % [GameState.contract_depth_m, target_depth]
			_lbl_contract_depth.add_theme_color_override("font_color", Color(1.0, 0.88, 0.34))
	if _bar_contract_depth != null:
		_bar_contract_depth.max_value = target_depth
		_bar_contract_depth.value = minf(GameState.contract_depth_m, target_depth)

	var quest: Dictionary = GameState.get_current_quest()
	_btn_quest.text = "  " + str(quest.get("title", ""))

	if GameState.boost_time_left > 0.0:
		_btn_boost.text = "2x %ds" % int(ceil(GameState.boost_time_left))
	else:
		_btn_boost.text = "2x"

	_update_nav_styles()

	if _sheet_panel != null and _sheet_panel.visible and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		var now_ms: int = Time.get_ticks_msec()
		if now_ms - _last_sheet_refresh_ms >= 500:
			_rebuild_sheet()


func _rebuild_sheet() -> void:
	_last_sheet_refresh_ms = Time.get_ticks_msec()
	var prev_scroll: int = _sheet_scroll.scroll_vertical if _sheet_scroll != null else 0
	for child in _sheet_body.get_children():
		child.queue_free()

	match _active_sheet_type:
		"field":
			_build_field_sheet()
		"workshop":
			_build_workshop_room_sheet(_active_sheet_id)
		"kontora":
			_build_kontora_room_sheet(_active_sheet_id)
		"contracts":
			_build_contracts_modal()

	if _sheet_scroll != null:
		_sheet_scroll.call_deferred("set", "scroll_vertical", prev_scroll)


func _build_field_sheet() -> void:
	var cfg: Dictionary = GameState.get_active_contract_config()
	var target_d: float = float(cfg.get("target_depth_m", 300.0))
	_sheet_title.text = "⛏️ Dala — %s" % str(cfg.get("name", "Shartnoma"))

	var prog_card := _make_card_box()
	prog_card.add_child(_make_info_label("Burg'ulash: %.0fm / %.0fm  •  Tezlik: %.1f m/s" % [
		GameState.contract_depth_m, target_d, GameState.get_field_drill_speed()
	], Color(0.95, 0.96, 0.98)))
	var pb := ProgressBar.new()
	pb.max_value = target_d
	pb.value = GameState.contract_depth_m
	prog_card.add_child(pb)

	var assay_str: String = "Tahlil natijasi: %.2f g/t (Tasdiqlangan)" % GameState.contract_assay_grade_gt if GameState.contract_assay_done else "Tahlil: Sexlarda kernlarni qayta ishlab Labga yuboring"
	prog_card.add_child(_make_small_label("%s  •  Dala kernlari: %d" % [assay_str, GameState.field_cores], Color(1.0, 0.88, 0.36)))

	var rig_card := _make_card_box()
	rig_card.add_child(_make_info_label("Burg'ulash Uskunalari: %d / 3 maydoncha  (Daraja Lv.%d)" % [GameState.field_rigs_count, GameState.field_rig_level], Color(0.95, 0.96, 0.98)))

	if GameState.field_rigs_count < 3:
		var next_cost: float = GameState.get_next_field_rig_cost()
		var btn_buy := _make_action_btn("Yangi Burg'u O'rnatish (%d/3) — $%s" % [GameState.field_rigs_count + 1, GameState.format_number(next_cost)], _style_btn_green)
		btn_buy.disabled = GameState.cash < next_cost
		btn_buy.pressed.connect(func() -> void: GameState.buy_field_rig())
		rig_card.add_child(btn_buy)
	else:
		rig_card.add_child(_make_small_label("Barcha 3 ta burg'ulash maydonchasi to'liq faol!", Color(0.45, 0.98, 0.62)))

	var up_cost: float = GameState.get_field_rig_upgrade_cost()
	var btn_up := _make_action_btn("Burg'ulash Tezligini Oshirish ($%s)" % GameState.format_number(up_cost), _style_btn_gold)
	btn_up.disabled = GameState.cash < up_cost
	btn_up.pressed.connect(func() -> void: GameState.upgrade_field_rigs())
	rig_card.add_child(btn_up)


func _build_workshop_room_sheet(room_id: String) -> void:
	var cfg: Dictionary = GameState.get_workshop_config(room_id)
	var st: Dictionary = GameState.workshops.get(room_id, {})
	if cfg.is_empty() or st.is_empty():
		return

	_sheet_title.text = "🏭 %s" % str(cfg.get("name", room_id))
	_sheet_body.add_child(_make_small_label(str(cfg.get("role", "")), Color(0.76, 0.84, 0.92)))

	var is_broken: bool = bool(st["broken"])
	var is_unlocked: bool = bool(st["unlocked"])
	var lvl: int = int(st["level"])
	var max_s: int = int(cfg.get("max_slots", 3))
	var m_cnt: int = int(st["machines"])
	var w_cnt: int = int(st["workers"])

	# Broken workshop repair card
	if is_broken:
		var rep_cost: float = float(cfg.get("repair_cost", 350.0))
		var card := _make_card_box()
		card.add_child(_make_info_label("BU XONA BUZUK! Ishga tushirish uchun ta'mirlang.", Color(1.0, 0.54, 0.24)))
		var btn_rep := _make_action_btn("Ta'mirlash ($%s)" % GameState.format_number(rep_cost), _style_btn_warn)
		btn_rep.disabled = GameState.cash < rep_cost
		btn_rep.pressed.connect(func() -> void: GameState.repair_workshop_room(room_id))
		card.add_child(btn_rep)
		return

	# Locked Lab -> External Lab Contracts + Buy Own Lab
	if room_id == "lab" and not is_unlocked:
		_build_external_lab_section(cfg)
		return

	# Room status & Lab progress if lab is unlocked
	var stat_card := _make_card_box()
	if room_id == "warehouse":
		stat_card.add_child(_make_info_label("Ombor holati: %d / %d kern" % [GameState.warehouse_cores, GameState.get_warehouse_capacity()], Color(1.0, 0.90, 0.42)))
	elif room_id == "lab":
		stat_card.add_child(_make_info_label("SHAXSIY LAB FAOL (Bepul avto-tahlil) • Tayyor konvertlar: %d" % GameState.enveloped_samples, Color(0.45, 0.96, 1.0)))
		if GameState.lab_in_progress:
			var pb := ProgressBar.new()
			pb.max_value = 100.0
			pb.value = (GameState.lab_progress / maxf(0.1, GameState.lab_duration)) * 100.0
			stat_card.add_child(pb)
	else:
		stat_card.add_child(_make_info_label("Qayta ishlash tezligi: %.2f /s  •  Konveyer: Ombor(%d) -> Kes(%d) -> 1-May(%d) -> Konv(%d)" % [
			GameState.get_workshop_speed(room_id),
			GameState.warehouse_cores,
			GameState.cut_cores,
			GameState.jaw_crushed_cores,
			GameState.enveloped_samples
		], Color(0.55, 0.96, 0.70)))

	# 1. Expand Room (unlocks extra 3D slots 1..3)
	var exp_card := _make_card_box()
	exp_card.add_child(_make_info_label("Xona darajasi: Lv.%d / %d (Ochiq joylar: %d)" % [lvl, max_s, lvl], Color(0.95, 0.96, 0.98)))
	var exp_cost: float = GameState.get_workshop_expand_cost(room_id)
	var btn_exp := _make_action_btn("MAX KENGAYTIRILGAN" if lvl >= max_s else "Xonani Kengaytirish ($%s)" % GameState.format_number(exp_cost), _style_btn_gold if lvl < max_s else _style_btn)
	btn_exp.disabled = lvl >= max_s or GameState.cash < exp_cost
	btn_exp.pressed.connect(func() -> void: GameState.expand_workshop_room(room_id))
	exp_card.add_child(btn_exp)

	# 2. Buy Additional 3D Machines (visually spawns in 3D room!)
	var mach_card := _make_card_box()
	var m_name: String = str(cfg.get("machine_name", "Uskuna"))
	mach_card.add_child(_make_info_label("%s: %d / %d o'rnatilgan" % [m_name, m_cnt, lvl], Color(0.95, 0.96, 0.98)))
	var m_cost: float = GameState.get_workshop_machine_cost(room_id)
	var m_label: String = "Barcha joylar band (Xonani kengaytiring)" if m_cnt >= lvl else "+1 %s Qo'shish ($%s)" % [m_name, GameState.format_number(m_cost)]
	var btn_m := _make_action_btn(m_label, _style_btn_green if m_cnt < lvl else _style_btn)
	btn_m.disabled = m_cnt >= lvl or GameState.cash < m_cost
	btn_m.pressed.connect(func() -> void: GameState.buy_workshop_machine(room_id))
	mach_card.add_child(btn_m)

	# 3. Hire 3D Workers (visually spawns animated Worker3D in room!)
	var wrk_card := _make_card_box()
	wrk_card.add_child(_make_info_label("Xona Ishchilari: %d / %d nafar (+45%% tezlik/ishchi)" % [w_cnt, lvl], Color(0.95, 0.96, 0.98)))
	var w_cost: float = GameState.get_workshop_worker_cost(room_id)
	var w_label: String = "Barcha ishchi o'rinlari band" if w_cnt >= lvl else "+1 Ishchi Yollash ($%s)" % GameState.format_number(w_cost)
	var btn_w := _make_action_btn(w_label, _style_btn_gold if w_cnt < lvl else _style_btn)
	btn_w.disabled = w_cnt >= lvl or GameState.cash < w_cost
	btn_w.pressed.connect(func() -> void: GameState.hire_workshop_worker(room_id))
	wrk_card.add_child(btn_w)


func _build_external_lab_section(lab_cfg: Dictionary) -> void:
	var status_card := _make_card_box()
	status_card.add_child(_make_info_label("Tayyor konvertlangan namunalar: %d  •  Jami tahlillar: %d" % [GameState.enveloped_samples, GameState.total_assays_completed], Color(0.95, 0.96, 0.98)))
	if GameState.lab_in_progress:
		var pct: int = int((GameState.lab_progress / maxf(0.1, GameState.lab_duration)) * 100.0)
		status_card.add_child(_make_info_label("Tashqi Lab tahlili: %d%%" % pct, Color(0.55, 0.92, 1.0)))
		var pb := ProgressBar.new()
		pb.max_value = 100.0
		pb.value = float(pct)
		status_card.add_child(pb)

	var active_c: Dictionary = GameState.get_active_lab_contract()
	var send_cost: float = float(active_c.get("cost_per_batch", 220.0))
	var send_btn := _make_action_btn("Tashqi Labga Yuborish ($%s)" % GameState.format_number(send_cost), _style_btn_green)
	send_btn.disabled = GameState.lab_in_progress or GameState.enveloped_samples <= 0 or GameState.cash < send_cost
	send_btn.pressed.connect(func() -> void: GameState.start_lab_batch())
	status_card.add_child(send_btn)

	var auto_btn := _make_action_btn("Avto-yuborish: %s" % ("YOQILGAN" if GameState.auto_send_lab else "O'CHIQ"), _style_btn_gold if GameState.auto_send_lab else _style_btn)
	auto_btn.pressed.connect(func() -> void:
		GameState.auto_send_lab = not GameState.auto_send_lab
		GameState.state_changed.emit()
	)
	status_card.add_child(auto_btn)

	for c in GameState.balance.get("lab_contracts", []):
		var c_id: String = str(c.get("id", ""))
		var is_sel: bool = c_id == GameState.active_lab_contract_id
		var c_card := _make_card_box()
		c_card.add_child(_make_info_label("%s • $%s | %.1fs | +%d%% baho" % [
			str(c.get("name", "")),
			GameState.format_number(float(c.get("cost_per_batch", 0.0))),
			float(c.get("duration_sec", 9.0)),
			int((float(c.get("grade_bonus", 1.0)) - 1.0) * 100.0)
		], Color(1.0, 0.88, 0.35) if is_sel else Color(0.90, 0.93, 0.98)))
		var sel_btn := _make_action_btn("Tanlangan" if is_sel else "Tanlash", _style_btn_gold if is_sel else _style_btn)
		sel_btn.disabled = is_sel
		sel_btn.pressed.connect(func() -> void: GameState.select_lab_contract(c_id))
		c_card.add_child(sel_btn)

	var unlock_cost: float = float(lab_cfg.get("unlock_cost", 14000.0))
	var buy_card := _make_card_box()
	buy_card.add_child(_make_info_label("Shaxsiy Laboratoriya xonasini ochsangiz tahlillar BEPUL va AVTO bo'ladi!", Color(0.55, 0.94, 1.0)))
	var btn_buy := _make_action_btn("Shaxsiy Laboratoriya Ochish ($%s)" % GameState.format_number(unlock_cost), _style_btn_gold)
	btn_buy.disabled = GameState.cash < unlock_cost
	btn_buy.pressed.connect(func() -> void: GameState.unlock_workshop_room("lab"))
	buy_card.add_child(btn_buy)


func _build_kontora_room_sheet(room_id: String) -> void:
	var cfg: Dictionary = GameState.get_kontora_config(room_id)
	var st: Dictionary = GameState.kontora.get(room_id, {})
	if cfg.is_empty() or st.is_empty():
		return

	_sheet_title.text = "🏢 %s" % str(cfg.get("name", room_id))
	_sheet_body.add_child(_make_small_label(str(cfg.get("role", "")), Color(0.76, 0.84, 0.92)))

	var is_unlocked: bool = bool(st["unlocked"])
	if not is_unlocked:
		var u_cost: float = float(cfg.get("unlock_cost", 650.0))
		var card := _make_card_box()
		card.add_child(_make_info_label("Bu bo'lim hali ochilmagan. Ochilgach stol va xodimlar qo'sha olasiz.", Color(0.92, 0.95, 1.0)))
		var btn_u := _make_action_btn("Xonani Ochish ($%s)" % GameState.format_number(u_cost), _style_btn_gold)
		btn_u.disabled = GameState.cash < u_cost
		btn_u.pressed.connect(func() -> void: GameState.unlock_kontora_room(room_id))
		card.add_child(btn_u)
		return

	var lvl: int = int(st["level"])
	var max_s: int = int(cfg.get("max_slots", 3))
	var d_cnt: int = int(st["desks"])
	var s_cnt: int = int(st["staff"])
	var bonus_pct: int = int(roundf(GameState.get_kontora_bonus(room_id) * 100.0))

	var info_card := _make_card_box()
	info_card.add_child(_make_info_label("Jami bo'lim bonusi: +%d%%" % bonus_pct, Color(0.45, 0.98, 0.62)))

	var exp_card := _make_card_box()
	exp_card.add_child(_make_info_label("Xona darajasi: Lv.%d / %d (Stol joylari: %d)" % [lvl, max_s, lvl], Color(0.95, 0.96, 0.98)))
	var exp_cost: float = GameState.get_kontora_expand_cost(room_id)
	var btn_exp := _make_action_btn("MAX DARAJA" if lvl >= max_s else "Xonani Kengaytirish ($%s)" % GameState.format_number(exp_cost), _style_btn_gold if lvl < max_s else _style_btn)
	btn_exp.disabled = lvl >= max_s or GameState.cash < exp_cost
	btn_exp.pressed.connect(func() -> void: GameState.expand_kontora_room(room_id))
	exp_card.add_child(btn_exp)

	var desk_card := _make_card_box()
	desk_card.add_child(_make_info_label("Ish stollari & Jihozlar: %d / %d" % [d_cnt, lvl], Color(0.95, 0.96, 0.98)))
	var d_cost: float = GameState.get_kontora_desk_cost(room_id)
	var btn_d := _make_action_btn("Stol joylari to'la" if d_cnt >= lvl else "+1 Stol/Jihoz Qo'shish ($%s)" % GameState.format_number(d_cost), _style_btn_green if d_cnt < lvl else _style_btn)
	btn_d.disabled = d_cnt >= lvl or GameState.cash < d_cost
	btn_d.pressed.connect(func() -> void: GameState.buy_kontora_desk(room_id))
	desk_card.add_child(btn_d)

	var staff_card := _make_card_box()
	staff_card.add_child(_make_info_label("Ofis Xodimlari: %d / %d" % [s_cnt, d_cnt], Color(0.95, 0.96, 0.98)))
	var s_cost: float = GameState.get_kontora_staff_cost(room_id)
	var btn_s := _make_action_btn("Avval yangi stol qo'shing" if s_cnt >= d_cnt else "+1 Xodim Yollash ($%s)" % GameState.format_number(s_cost), _style_btn_gold if s_cnt < d_cnt else _style_btn)
	btn_s.disabled = s_cnt >= d_cnt or GameState.cash < s_cost
	btn_s.pressed.connect(func() -> void: GameState.hire_kontora_staff(room_id))
	staff_card.add_child(btn_s)


func _build_contracts_modal() -> void:
	_sheet_title.text = "📜 Yangi Shartnomalar"

	if _last_completed_banner != "":
		var win_card := _make_card_box()
		win_card.add_child(_make_info_label(_last_completed_banner, Color(0.42, 1.0, 0.62)))

	var cur_cfg: Dictionary = GameState.get_active_contract_config()
	var cur_target: float = float(cur_cfg.get("target_depth_m", 300.0))
	var cur_card := _make_card_box()
	cur_card.add_child(_make_info_label("Joriy shartnoma: %s (%.0fm / %.0fm) • Bajarilgan: %d" % [
		str(cur_cfg.get("name", "")),
		GameState.contract_depth_m,
		cur_target,
		GameState.contracts_completed_count
	], Color(1.0, 0.88, 0.35)))
	cur_card.add_child(_make_small_label("Yangi shartnoma boshlanganda Dala biomi yangilanadi, lekin Sexlar, Lab, Kontora va +$%s/s passiv daromad saqlanib qoladi!" % GameState.format_number(GameState.permanent_passive_income), Color(0.76, 0.84, 0.92)))

	for c in GameState.balance.get("contracts", []):
		var c_id: String = str(c.get("id", ""))
		var buy_in: float = float(c.get("buy_in_cost", 0.0))
		var payout: float = float(c.get("completion_payout", 3200.0))
		var pass_add: float = float(c.get("passive_income_add", 55.0))
		var req: int = int(c.get("required_completed", 0))
		var is_active: bool = (c_id == GameState.active_contract_id and not GameState.contract_completed_ready)

		var card := _make_card_box()
		card.add_child(_make_info_label("%s  •  Mukofot: $%s +$%s/s" % [
			str(c.get("name", "")),
			GameState.format_number(payout),
			GameState.format_number(pass_add)
		], Color(1.0, 0.88, 0.35) if not is_active else Color(0.55, 0.94, 1.0)))
		card.add_child(_make_small_label(str(c.get("subtitle", "")), Color(0.75, 0.82, 0.90)))

		var btn_text: String = ""
		var can_go: bool = false
		if is_active:
			btn_text = "HOZIR FAOL"
		elif GameState.contracts_completed_count < req:
			btn_text = "QULF (%d ta shartnoma bajaring)" % req
		else:
			can_go = GameState.cash >= buy_in
			btn_text = "Boshlash (Bepul)" if buy_in <= 0.0 else "Shartnomani Boshlash ($%s)" % GameState.format_number(buy_in)

		var btn := _make_action_btn(btn_text, _style_btn_green if can_go else _style_btn)
		btn.disabled = not can_go
		btn.pressed.connect(func() -> void:
			if GameState.start_new_contract(c_id):
				_last_completed_banner = ""
				_active_tab = "dala"
				close_sheet()
				switch_scene_requested.emit("dala")
		)
		card.add_child(btn)


# ==============================================================================
# CALLBACKS & STYLE HELPERS
# ==============================================================================

func _on_contract_completed(contract_id: String, payout: float, passive_add: float) -> void:
	var cfg: Dictionary = GameState.get_contract_config(contract_id)
	_last_completed_banner = "TABRIKLAYMIZ! %s bajarildi: +$%s va doimiy +$%s/s qo'shildi!" % [
		str(cfg.get("name", contract_id)),
		GameState.format_number(payout),
		GameState.format_number(passive_add)
	]
	open_contracts_modal()


func _on_quest_pressed() -> void:
	var q: Dictionary = GameState.get_current_quest()
	var tab: String = str(q.get("tab", "dala"))
	var room: String = str(q.get("room", ""))
	if tab == "shartnomalar":
		open_contracts_modal()
		return
	_active_tab = tab
	switch_scene_requested.emit(tab)
	if tab == "sexlar" and room != "":
		open_workshop_room_sheet(room)
	elif tab == "kontora" and room != "":
		open_kontora_room_sheet(room)
	elif tab == "dala":
		open_field_sheet()


func _on_offline_earnings(seconds_away: int, cash_earned: float) -> void:
	if _offline_panel == null or _offline_label == null:
		return
	var mins: int = maxi(1, int(floor(float(seconds_away) / 60.0)))
	_offline_label.text = "Oflayn daromad (%d daq): +$%s yig'ildi!" % [mins, GameState.format_number(cash_earned)]
	_offline_panel.visible = true


func _make_card_box() -> VBoxContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _style_card)
	_sheet_body.add_child(p)
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 10)
	m.add_theme_constant_override("margin_right", 10)
	m.add_theme_constant_override("margin_top", 8)
	m.add_theme_constant_override("margin_bottom", 8)
	p.add_child(m)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	m.add_child(vb)
	return vb


func _make_nav_btn(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", 13)
	b.add_theme_color_override("font_color", Color(0.98, 0.96, 0.90))
	b.add_theme_stylebox_override("normal", _style_btn_nav)
	b.add_theme_stylebox_override("hover", _style_btn)
	b.add_theme_stylebox_override("pressed", _style_btn_gold)
	return b


func _make_action_btn(text: String, style: StyleBoxFlat) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 36)
	b.add_theme_font_size_override("font_size", 14)
	b.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0))
	b.add_theme_stylebox_override("normal", style)
	b.add_theme_stylebox_override("hover", style)
	b.add_theme_stylebox_override("pressed", _style_btn_gold)
	return b


func _make_small_label(text: String, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 11)
	l.add_theme_color_override("font_color", col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	return l


func _make_value_label(text: String, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 16)
	l.add_theme_color_override("font_color", col)
	return l


func _make_info_label(text: String, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	return l


func _make_style(bg: Color, border: Color, border_w: int, radius: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(border_w)
	s.set_corner_radius_all(radius)
	return s
