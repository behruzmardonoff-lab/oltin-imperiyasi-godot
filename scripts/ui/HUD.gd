extends CanvasLayer

## Oltin Imperiyasi - 9:16 Mobile Dark-Slate & Gold HUD (Uzbek UI)
## Top resource bar, Quest strip, Bottom quick-jump bar + Menejerlar (Managers) tab,
## and interactive bottom sheets. Empty areas ignore mouse so 3D clicks pass through.

signal jump_to_map
signal jump_to_hub(hub_id: String)
signal jump_to_site(site_id: String)

var _active_sheet_type: String = "" # "", "site", "hub", "managers"
var _active_sheet_id: String = ""

var _lbl_level: Label
var _lbl_gold: Label
var _lbl_cash: Label
var _lbl_income: Label
var _btn_quest: Button
var _btn_boost: Button

var _offline_panel: PanelContainer
var _offline_label: Label

var _sheet_panel: PanelContainer
var _sheet_title: Label
var _sheet_scroll: ScrollContainer
var _sheet_body: VBoxContainer
var _last_sheet_refresh_ms: int = 0

var _style_card: StyleBoxFlat
var _style_panel: StyleBoxFlat
var _style_btn: StyleBoxFlat
var _style_btn_gold: StyleBoxFlat
var _style_btn_warn: StyleBoxFlat
var _style_btn_green: StyleBoxFlat
var _style_btn_nav: StyleBoxFlat


func _ready() -> void:
	layer = 10
	_init_styles()
	_build_ui()
	GameState.state_changed.connect(_refresh_hud)
	GameState.offline_earnings_calculated.connect(_on_offline_earnings)
	_refresh_hud()


func open_site_sheet(site_id: String) -> void:
	_active_sheet_type = "site"
	_active_sheet_id = site_id
	_sheet_panel.visible = true
	_rebuild_sheet()


func open_hub_sheet(hub_id: String) -> void:
	_active_sheet_type = "hub"
	_active_sheet_id = hub_id
	_sheet_panel.visible = true
	_rebuild_sheet()


func open_managers_sheet() -> void:
	_active_sheet_type = "managers"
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
	_style_panel = _make_style(Color(0.07, 0.10, 0.16, 0.94), Color(0.88, 0.70, 0.18, 0.88), 2, 14)
	_style_card = _make_style(Color(0.12, 0.16, 0.24, 0.95), Color(0.28, 0.36, 0.48, 0.82), 1, 10)
	_style_btn = _make_style(Color(0.17, 0.24, 0.36, 1.0), Color(0.36, 0.46, 0.60, 1.0), 1, 8)
	_style_btn_gold = _make_style(Color(0.76, 0.56, 0.08, 1.0), Color(0.98, 0.82, 0.24, 1.0), 2, 8)
	_style_btn_warn = _make_style(Color(0.78, 0.32, 0.08, 1.0), Color(1.0, 0.62, 0.20, 1.0), 2, 8)
	_style_btn_green = _make_style(Color(0.12, 0.52, 0.32, 1.0), Color(0.32, 0.88, 0.56, 1.0), 2, 8)
	_style_btn_nav = _make_style(Color(0.10, 0.14, 0.22, 0.96), Color(0.82, 0.64, 0.16, 0.78), 1, 10)


func _build_ui() -> void:
	var root: Control = $Root
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE

	# --- TOP BAR + QUEST STRIP ---
	var top_vbox := VBoxContainer.new()
	top_vbox.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_vbox.offset_left = 10
	top_vbox.offset_top = 10
	top_vbox.offset_right = -10
	top_vbox.offset_bottom = 136
	top_vbox.add_theme_constant_override("separation", 6)
	top_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top_vbox)

	var res_panel := PanelContainer.new()
	res_panel.add_theme_stylebox_override("panel", _style_panel)
	top_vbox.add_child(res_panel)

	var res_margin := MarginContainer.new()
	res_margin.add_theme_constant_override("margin_left", 12)
	res_margin.add_theme_constant_override("margin_right", 12)
	res_margin.add_theme_constant_override("margin_top", 8)
	res_margin.add_theme_constant_override("margin_bottom", 8)
	res_panel.add_child(res_margin)

	var res_hbox := HBoxContainer.new()
	res_hbox.add_theme_constant_override("separation", 10)
	res_margin.add_child(res_hbox)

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

	_btn_quest = Button.new()
	_btn_quest.text = "Topshiriq yuklanmoqda..."
	_btn_quest.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_btn_quest.add_theme_font_size_override("font_size", 13)
	_btn_quest.add_theme_color_override("font_color", Color(1.0, 0.93, 0.65))
	_btn_quest.add_theme_stylebox_override("normal", _style_card)
	_btn_quest.add_theme_stylebox_override("hover", _style_btn)
	_btn_quest.add_theme_stylebox_override("pressed", _style_btn_gold)
	_btn_quest.custom_minimum_size = Vector2(0, 38)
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

	# --- BOTTOM SHEET PANEL ---
	_sheet_panel = PanelContainer.new()
	_sheet_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_sheet_panel.offset_left = 10
	_sheet_panel.offset_right = -10
	_sheet_panel.offset_bottom = -82
	_sheet_panel.offset_top = -476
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

	# --- BOTTOM QUICK-JUMP BAR (6 compact buttons for 540px width) ---
	var nav_bar := HBoxContainer.new()
	nav_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	nav_bar.offset_left = 6
	nav_bar.offset_right = -6
	nav_bar.offset_top = -72
	nav_bar.offset_bottom = -10
	nav_bar.add_theme_constant_override("separation", 5)
	root.add_child(nav_bar)

	var btn_map := _make_nav_btn("Xarita")
	btn_map.pressed.connect(func() -> void: jump_to_map.emit())
	nav_bar.add_child(btn_map)

	var btn_baza := _make_nav_btn("1. Baza")
	btn_baza.pressed.connect(func() -> void: jump_to_hub.emit("baza"))
	nav_bar.add_child(btn_baza)

	var btn_lab := _make_nav_btn("2. Lab")
	btn_lab.pressed.connect(func() -> void: jump_to_hub.emit("lab"))
	nav_bar.add_child(btn_lab)

	var btn_kontora := _make_nav_btn("3. Kontora")
	btn_kontora.pressed.connect(func() -> void: jump_to_hub.emit("kontora"))
	nav_bar.add_child(btn_kontora)

	var btn_managers := _make_nav_btn("Menejer")
	btn_managers.pressed.connect(open_managers_sheet)
	nav_bar.add_child(btn_managers)

	_btn_boost = _make_nav_btn("2x Boost")
	_btn_boost.add_theme_stylebox_override("normal", _style_btn_gold)
	_btn_boost.pressed.connect(func() -> void: GameState.activate_boost())
	nav_bar.add_child(_btn_boost)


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

	var quest: Dictionary = GameState.get_current_quest()
	_btn_quest.text = "  " + str(quest.get("title", ""))

	if GameState.boost_time_left > 0.0:
		_btn_boost.text = "2x (%ds)" % int(ceil(GameState.boost_time_left))
	else:
		_btn_boost.text = "2x Boost"

	if _sheet_panel != null and _sheet_panel.visible and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		var now_ms: int = Time.get_ticks_msec()
		if now_ms - _last_sheet_refresh_ms >= 500:
			_rebuild_sheet()


func _rebuild_sheet() -> void:
	_last_sheet_refresh_ms = Time.get_ticks_msec()
	var prev_scroll: int = _sheet_scroll.scroll_vertical if _sheet_scroll != null else 0
	for child in _sheet_body.get_children():
		child.queue_free()

	if _active_sheet_type == "site":
		_build_site_sheet(_active_sheet_id)
	elif _active_sheet_type == "managers":
		_build_managers_sheet()
	elif _active_sheet_type == "hub":
		match _active_sheet_id:
			"baza":
				_build_baza_sheet()
			"lab":
				_build_lab_sheet()
			"kontora":
				_build_kontora_sheet()

	if _sheet_scroll != null:
		_sheet_scroll.call_deferred("set", "scroll_vertical", prev_scroll)


func _build_site_sheet(site_id: String) -> void:
	var cfg: Dictionary = GameState.get_site_config(site_id)
	var st: Dictionary = GameState.sites_state.get(site_id, {})
	if cfg.is_empty() or st.is_empty():
		return

	_sheet_title.text = str(cfg.get("name", site_id))
	var region_lbl := _make_info_label("Hudud: %s | Oltin tarkibi: %.1f - %.1f g/t" % [
		str(cfg.get("region", "")),
		float(cfg.get("grade_min_gt", 1.0)),
		float(cfg.get("grade_max_gt", 2.0))
	], Color(0.76, 0.83, 0.92))
	_sheet_body.add_child(region_lbl)

	if not bool(st["unlocked"]):
		var u_cost: float = float(cfg.get("unlock_cost", 0.0))
		var card := _make_card_box()
		card.add_child(_make_info_label("Bu geologik maydon hali ochilmagan.\nMaqsad chuqurligi: %.0f m" % float(cfg.get("target_depth_m", 120.0)), Color(0.92, 0.94, 0.98)))
		var btn_unlock := _make_action_btn("Maydonni Ochish ($%s)" % GameState.format_number(u_cost), _style_btn_gold)
		btn_unlock.disabled = GameState.cash < u_cost
		btn_unlock.pressed.connect(func() -> void: GameState.unlock_site(site_id))
		card.add_child(btn_unlock)
		return

	if not bool(st["survey_done"]):
		var card := _make_card_box()
		var pct: int = int(float(st["survey_progress"]) * 100.0)
		card.add_child(_make_info_label("1-Bosqich: Geologik Qidiruv (%d%%)" % pct, Color(0.55, 0.90, 1.0)))
		var pb := ProgressBar.new()
		pb.max_value = 100.0
		pb.value = float(pct)
		card.add_child(pb)
		return

	var target_d: float = float(cfg.get("target_depth_m", 120.0))
	var cur_d: float = float(st["depth_m"])
	var info_card := _make_card_box()
	info_card.add_child(_make_info_label("Burg'ulash chuqurligi: %.0f / %.0f m | Dala kernlari: %d" % [cur_d, target_d, int(st["field_cores"])], Color(0.95, 0.96, 0.98)))
	var d_bar := ProgressBar.new()
	d_bar.max_value = target_d
	d_bar.value = cur_d
	info_card.add_child(d_bar)

	var assay_text: String = "Tahlil natijasi: %.2f g/t (Tasdiqlangan)" % float(st["assay_grade_gt"]) if bool(st["assay_done"]) else "Tahlil natijasi: Kutilmoqda (2. Laboratoriyaga yuboring)"
	info_card.add_child(_make_info_label(assay_text, Color(1.0, 0.86, 0.30) if bool(st["assay_done"]) else Color(0.95, 0.65, 0.35)))

	if bool(st["quarry_open"]):
		var q_card := _make_card_box()
		var q_inc: float = GameState.get_site_quarry_income(site_id)
		var q_lvl: int = int(st["quarry_level"])
		var q_cost: float = GameState.get_quarry_upgrade_cost(site_id)
		q_card.add_child(_make_info_label("Oltin Karyeri (Lv.%d)  •  +$%s/s passiv daromad" % [q_lvl, GameState.format_number(q_inc)], Color(0.45, 0.98, 0.62)))
		var btn_up_q := _make_action_btn("Karyerni Kuchaytirish ($%s)" % GameState.format_number(q_cost), _style_btn_gold)
		btn_up_q.disabled = GameState.cash < q_cost
		btn_up_q.pressed.connect(func() -> void: GameState.upgrade_quarry(site_id))
		q_card.add_child(btn_up_q)
	else:
		var q_card := _make_card_box()
		var open_cost: float = float(cfg.get("quarry_open_cost", 1500.0))
		var can_open: bool = GameState.can_open_quarry(site_id)
		q_card.add_child(_make_info_label("Oltin Karyeri ochish uchun %.0fm burg'ulash va Lab tahlili zarur." % target_d, Color(0.84, 0.88, 0.94)))
		var btn_open := _make_action_btn("Oltin Karyerini Ochish ($%s)" % GameState.format_number(open_cost), _style_btn_green if can_open else _style_btn)
		btn_open.disabled = (not can_open) or (GameState.cash < open_cost)
		btn_open.pressed.connect(func() -> void: GameState.open_quarry(site_id))
		q_card.add_child(btn_open)

	var rig_card := _make_card_box()
	var assigned: int = int(st["assigned_rigs"])
	var free_rigs: int = GameState.get_free_rigs()
	rig_card.add_child(_make_info_label("Burg'ulash uskunalari: %d ta biriktirilgan | Bo'sh: %d ta (Lv.%d)" % [assigned, free_rigs, GameState.rig_upgrade_level], Color(0.95, 0.95, 0.98)))

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	rig_card.add_child(row)

	var btn_rem := _make_action_btn("-1 Burg'u", _style_btn)
	btn_rem.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_rem.disabled = assigned <= 0
	btn_rem.pressed.connect(func() -> void: GameState.assign_rig_to_site(site_id, -1))
	row.add_child(btn_rem)

	var btn_add := _make_action_btn("+1 Burg'u", _style_btn_green)
	btn_add.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_add.disabled = free_rigs <= 0
	btn_add.pressed.connect(func() -> void: GameState.assign_rig_to_site(site_id, 1))
	row.add_child(btn_add)

	var buy_cost: float = GameState.get_buy_rig_cost()
	var btn_buy_rig := _make_action_btn("Yangi Burg'u Sotib Olish ($%s)" % GameState.format_number(buy_cost), _style_btn_gold)
	btn_buy_rig.disabled = GameState.cash < buy_cost
	btn_buy_rig.pressed.connect(func() -> void: GameState.buy_drilling_rig())
	rig_card.add_child(btn_buy_rig)

	var up_rig_cost: float = GameState.get_upgrade_rig_cost()
	var btn_up_rig := _make_action_btn("Burg'u Tezligini Oshirish ($%s)" % GameState.format_number(up_rig_cost), _style_btn)
	btn_up_rig.disabled = GameState.cash < up_rig_cost
	btn_up_rig.pressed.connect(func() -> void: GameState.upgrade_drilling_rigs())
	rig_card.add_child(btn_up_rig)


func _build_baza_sheet() -> void:
	_sheet_title.text = "1. Baza (Qayta Ishlash Zanjiri)"

	var pipe := _make_card_box()
	pipe.add_child(_make_info_label("Konveyer: Ombor (%d/%d) -> Kesilgan (%d) -> Maydalangan (%d)" % [
		GameState.warehouse_cores,
		GameState.get_warehouse_capacity(),
		GameState.cut_cores,
		GameState.crushed_samples
	], Color(1.0, 0.90, 0.45)))

	var wh_card := _make_card_box()
	var wh_cost: float = GameState.get_warehouse_upgrade_cost()
	wh_card.add_child(_make_info_label("Markaziy Kern Ombori (Lv.%d) • Sig'im: %d kern" % [GameState.warehouse_level, GameState.get_warehouse_capacity()], Color(0.95, 0.96, 0.98)))
	var btn_wh := _make_action_btn("Omborni Kengaytirish ($%s)" % GameState.format_number(wh_cost), _style_btn)
	btn_wh.disabled = GameState.cash < wh_cost
	btn_wh.pressed.connect(func() -> void: GameState.upgrade_warehouse())
	wh_card.add_child(btn_wh)

	var cut_card := _make_card_box()
	var cut_cost: float = GameState.get_cutting_upgrade_cost()
	if GameState.core_cutting_broken:
		cut_card.add_child(_make_info_label("Kern Kesish Sexi • HOLATI: BUZUK!", Color(1.0, 0.52, 0.25)))
		var btn_rep_cut := _make_action_btn("Ta'mirlash ($%s)" % GameState.format_number(cut_cost), _style_btn_warn)
		btn_rep_cut.disabled = GameState.cash < cut_cost
		btn_rep_cut.pressed.connect(func() -> void: GameState.repair_core_cutting())
		cut_card.add_child(btn_rep_cut)
	else:
		cut_card.add_child(_make_info_label("Kern Kesish Sexi (Lv.%d) • %.2f kern/s" % [GameState.core_cutting_level, GameState.get_cutting_speed()], Color(0.50, 0.95, 0.68)))
		var btn_up_cut := _make_action_btn("Kuchaytirish ($%s)" % GameState.format_number(cut_cost), _style_btn)
		btn_up_cut.disabled = GameState.cash < cut_cost
		btn_up_cut.pressed.connect(func() -> void: GameState.upgrade_core_cutting())
		cut_card.add_child(btn_up_cut)

	var cr_card := _make_card_box()
	var cr_cost: float = GameState.get_crushing_upgrade_cost()
	if GameState.crushing_broken:
		cr_card.add_child(_make_info_label("2-Bosqichli Maydalash (Jag' + Pulverizator) • BUZUK!", Color(1.0, 0.52, 0.25)))
		var btn_rep_cr := _make_action_btn("Ta'mirlash ($%s)" % GameState.format_number(cr_cost), _style_btn_warn)
		btn_rep_cr.disabled = GameState.cash < cr_cost
		btn_rep_cr.pressed.connect(func() -> void: GameState.repair_crushing())
		cr_card.add_child(btn_rep_cr)
	else:
		cr_card.add_child(_make_info_label("2-Bosqichli Maydalash (Lv.%d) • %.2f namuna/s" % [GameState.crushing_level, GameState.get_crushing_speed()], Color(0.50, 0.95, 0.68)))
		var btn_up_cr := _make_action_btn("Kuchaytirish ($%s)" % GameState.format_number(cr_cost), _style_btn)
		btn_up_cr.disabled = GameState.cash < cr_cost
		btn_up_cr.pressed.connect(func() -> void: GameState.upgrade_crushing())
		cr_card.add_child(btn_up_cr)

	var tr_card := _make_card_box()
	var tr_cost: float = GameState.get_transport_upgrade_cost()
	tr_card.add_child(_make_info_label("Kern Tashish Pikapi (Lv.%d) • Sig'im: %d kern" % [GameState.transport_level, GameState.get_transport_capacity()], Color(0.95, 0.96, 0.98)))
	var btn_tr := _make_action_btn("Avtoparkni Kuchaytirish ($%s)" % GameState.format_number(tr_cost), _style_btn)
	btn_tr.disabled = GameState.cash < tr_cost
	btn_tr.pressed.connect(func() -> void: GameState.upgrade_transport())
	tr_card.add_child(btn_tr)


func _build_lab_sheet() -> void:
	_sheet_title.text = "2. Laboratoriya (Oltin Tahlili)"

	var status_card := _make_card_box()
	status_card.add_child(_make_info_label("Maydalangan tayyor namunalar: %d | Jami tahlillar: %d" % [GameState.crushed_samples, GameState.total_assays_completed], Color(0.95, 0.96, 0.98)))
	if GameState.lab_in_progress:
		var pct: int = int((GameState.lab_progress / maxf(0.1, GameState.lab_duration)) * 100.0)
		status_card.add_child(_make_info_label("Tahlil ketmoqda (%d namuna): %d%%" % [GameState.lab_batch_count, pct], Color(0.55, 0.92, 1.0)))
		var pb := ProgressBar.new()
		pb.max_value = 100.0
		pb.value = float(pct)
		status_card.add_child(pb)

	if GameState.own_lab_owned:
		var own_card := _make_card_box()
		var up_cost: float = GameState.get_own_lab_upgrade_cost()
		own_card.add_child(_make_info_label("SHAXSIY LABORATORIYA (Lv.%d) • BEPUL AVTO-TAHLIL FAOL!" % GameState.own_lab_level, Color(1.0, 0.86, 0.26)))
		var btn_up := _make_action_btn("Laboratoriyani Kuchaytirish ($%s)" % GameState.format_number(up_cost), _style_btn_gold)
		btn_up.disabled = GameState.cash < up_cost
		btn_up.pressed.connect(func() -> void: GameState.upgrade_own_lab())
		own_card.add_child(btn_up)
		return

	var active_c: Dictionary = GameState.get_active_lab_contract()
	var send_cost: float = float(active_c.get("cost_per_batch", 220.0))
	var send_btn := _make_action_btn("Namunalarni Tahlilga Yuborish ($%s)" % GameState.format_number(send_cost), _style_btn_green)
	send_btn.disabled = GameState.lab_in_progress or GameState.crushed_samples <= 0 or GameState.cash < send_cost
	send_btn.pressed.connect(func() -> void: GameState.start_lab_batch())
	status_card.add_child(send_btn)

	var auto_active: bool = GameState.auto_send_lab or GameState.is_manager_hired("bosh_laborant")
	var auto_btn := _make_action_btn("Avto-yuborish: %s" % ("YOQILGAN" if auto_active else "O'CHIQ"), _style_btn_gold if auto_active else _style_btn)
	auto_btn.pressed.connect(func() -> void:
		GameState.auto_send_lab = not GameState.auto_send_lab
		GameState.state_changed.emit()
	)
	status_card.add_child(auto_btn)

	for c in GameState.balance.get("lab_contracts", []):
		var c_id: String = str(c.get("id", ""))
		var is_sel: bool = c_id == GameState.active_lab_contract_id
		var c_card := _make_card_box()
		c_card.add_child(_make_info_label("%s • $%s | %.0fs | +%d%% aniqlik" % [
			str(c.get("name", "")),
			GameState.format_number(float(c.get("cost_per_batch", 0.0))),
			float(c.get("duration_sec", 10.0)),
			int((float(c.get("grade_bonus", 1.0)) - 1.0) * 100.0)
		], Color(1.0, 0.88, 0.35) if is_sel else Color(0.90, 0.93, 0.98)))
		c_card.add_child(_make_small_label(str(c.get("description", "")), Color(0.70, 0.78, 0.86)))
		var sel_btn := _make_action_btn("Tanlangan" if is_sel else "Shartnomani Tanlash", _style_btn_gold if is_sel else _style_btn)
		sel_btn.disabled = is_sel
		sel_btn.pressed.connect(func() -> void: GameState.select_lab_contract(c_id))
		c_card.add_child(sel_btn)

	var own_cost: float = float(GameState.balance.get("own_lab", {}).get("purchase_cost", 16000.0))
	var buy_card := _make_card_box()
	buy_card.add_child(_make_info_label("Shaxsiy Laboratoriya sotib olsangiz tahlillar BEPUL va AVTO bo'ladi!", Color(0.55, 0.92, 1.0)))
	var btn_buy := _make_action_btn("Shaxsiy Lab Sotib Olish ($%s)" % GameState.format_number(own_cost), _style_btn_gold)
	btn_buy.disabled = GameState.cash < own_cost
	btn_buy.pressed.connect(func() -> void: GameState.buy_own_lab())
	buy_card.add_child(btn_buy)


func _build_kontora_sheet() -> void:
	_sheet_title.text = "3. Kontora (Boshqaruv Xonalari)"
	for room in GameState.balance.get("kontora_rooms", []):
		var r_id: String = str(room.get("id", ""))
		var lvl: int = int(GameState.kontora_levels.get(r_id, 0))
		var max_lvl: int = int(room.get("max_level", 15))
		var bonus_pct: int = int(roundf(GameState.get_kontora_bonus(r_id) * 100.0))
		var cost: float = GameState.get_kontora_upgrade_cost(r_id)

		var card := _make_card_box()
		card.add_child(_make_info_label("%s (Lv.%d/%d) • Bonus: +%d%%" % [str(room.get("name", r_id)), lvl, max_lvl, bonus_pct], Color(1.0, 0.88, 0.35)))
		card.add_child(_make_small_label(str(room.get("role", "")), Color(0.75, 0.82, 0.90)))
		var btn := _make_action_btn("MAX DARAJA" if lvl >= max_lvl else "Kuchaytirish ($%s)" % GameState.format_number(cost), _style_btn_gold if lvl < max_lvl else _style_btn)
		btn.disabled = lvl >= max_lvl or GameState.cash < cost
		btn.pressed.connect(func() -> void: GameState.upgrade_kontora_room(r_id))
		card.add_child(btn)


func _build_managers_sheet() -> void:
	_sheet_title.text = "Menejerlar (Mutaxassislar)"
	for mgr in GameState.balance.get("managers", []):
		var m_id: String = str(mgr.get("id", ""))
		var lvl: int = GameState.get_manager_level(m_id)
		var max_lvl: int = int(mgr.get("max_level", 10))
		var bonus_pct: int = int(roundf(GameState.get_manager_bonus(m_id) * 100.0))
		var cost: float = GameState.get_manager_cost(m_id)

		var card := _make_card_box()
		var status_tag: String = "Yollanmagan" if lvl == 0 else "Lv.%d/%d • +%d%%" % [lvl, max_lvl, bonus_pct]
		card.add_child(_make_info_label("%s — %s (%s)" % [str(mgr.get("title", "")), str(mgr.get("name", "")), status_tag], Color(1.0, 0.88, 0.34) if lvl > 0 else Color(0.92, 0.95, 1.0)))
		card.add_child(_make_small_label("%s: %s" % [str(mgr.get("station", "")), str(mgr.get("description", ""))], Color(0.74, 0.82, 0.90)))

		var btn_label: String = "MAX DARAJA"
		var btn_style: StyleBoxFlat = _style_btn
		if lvl == 0:
			btn_label = "Ishga Olish ($%s)" % GameState.format_number(cost)
			btn_style = _style_btn_green
		elif lvl < max_lvl:
			btn_label = "Darajani Oshirish ($%s)" % GameState.format_number(cost)
			btn_style = _style_btn_gold

		var btn := _make_action_btn(btn_label, btn_style)
		btn.disabled = lvl >= max_lvl or GameState.cash < cost
		btn.pressed.connect(func() -> void: GameState.hire_or_upgrade_manager(m_id))
		card.add_child(btn)


# ==============================================================================
# CALLBACKS & STYLE HELPERS
# ==============================================================================

func _on_quest_pressed() -> void:
	var q: Dictionary = GameState.get_current_quest()
	var t_type: String = str(q.get("target_type", "map"))
	var t_id: String = str(q.get("target_id", ""))
	if t_type == "hub":
		jump_to_hub.emit(t_id)
	elif t_type == "site":
		jump_to_site.emit(t_id)
	elif t_type == "managers":
		open_managers_sheet()
	else:
		jump_to_map.emit()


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
	b.add_theme_font_size_override("font_size", 12)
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
