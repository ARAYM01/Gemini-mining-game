extends CanvasLayer

signal request_panel(panel_name: String)

var _cash_lbl: Label
var _bag_lbl: Label
var _combo_lbl: Label
var _profit_lbl: Label
var _joy_drag_id: int = -1
var _joy_origin: Vector2 = Vector2.ZERO
var _joy_knob: ColorRect
var _joy_base: ColorRect
var _cam_drag_ids: Dictionary = {}

func _ready() -> void:
	layout_direction = Control.LAYOUT_DIRECTION_RTL
	_build_ui()
	GameState.state_changed.connect(_refresh)
	_refresh()

func _build_ui() -> void:
	var top := HBoxContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 16
	top.offset_right = -16
	top.offset_top = 12
	add_child(top)

	_cash_lbl = _make_badge(top, "المال: 0")
	_bag_lbl = _make_badge(top, "الحقيبة: 0/18")
	_profit_lbl = _make_badge(top, "الربح/د: 0")
	_combo_lbl = _make_badge(top, "Combo: x1")

	var mute_btn := Button.new()
	mute_btn.text = "🔊"
	mute_btn.pressed.connect(func():
		var m := AudioSynth.toggle_mute()
		mute_btn.text = "🔇" if m else "🔊"
	)
	top.add_child(mute_btn)

	_joy_base = ColorRect.new()
	_joy_base.color = Color(1, 1, 1, 0.16)
	_joy_base.size = Vector2(150, 150)
	_joy_base.position = Vector2(36, 520)
	add_child(_joy_base)

	_joy_knob = ColorRect.new()
	_joy_knob.color = Color(1, 0.85, 0.2, 0.72)
	_joy_knob.size = Vector2(64, 64)
	_joy_knob.position = _joy_base.position + Vector2(43, 43)
	add_child(_joy_knob)

	var mine_btn := _make_action_btn("حفر", Vector2(1110, 460), Color(0.92, 0.55, 0.12))
	mine_btn.button_down.connect(func(): _set_player_mining(true))
	mine_btn.button_up.connect(func(): _set_player_mining(false))

	var dash_btn := _make_action_btn("Dash", Vector2(1000, 560), Color(0.18, 0.65, 0.95))
	dash_btn.pressed.connect(func():
		var p := _get_player()
		if p: p.trigger_dash()
	)

	var jump_btn := _make_action_btn("قفز", Vector2(1130, 585), Color(0.24, 0.78, 0.42))
	jump_btn.pressed.connect(func():
		var p := _get_player()
		if p: p.trigger_jump()
	)

	var bottom := HBoxContainer.new()
	bottom.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.offset_top = -64
	bottom.offset_left = 120
	bottom.offset_right = -120
	add_child(bottom)

	for pair in [["بيع الكل", "sell_all"], ["المتجر", "shop"], ["الأفران", "furnace"], ["ترقيات", "upgrades"], ["العمال", "workers"]]:
		var b := Button.new()
		b.text = ArabicShaper.prepare_rtl(pair[0])
		b.pressed.connect(func():
			if pair[1] == "sell_all":
				GameState.sell_all_bag()
			else:
				request_panel.emit(pair[1])
		)
		bottom.add_child(b)

func _make_badge(parent: Control, txt: String) -> Label:
	var l := Label.new()
	l.text = ArabicShaper.prepare_rtl(txt)
	l.add_theme_color_override("font_color", Color.WHITE)
	parent.add_child(l)
	return l

func _make_action_btn(txt: String, pos: Vector2, col: Color) -> Button:
	var b := Button.new()
	b.text = ArabicShaper.prepare_rtl(txt)
	b.position = pos
	b.size = Vector2(118, 72)
	b.modulate = col
	add_child(b)
	return b

func _unhandled_input(event: InputEvent) -> void:
	var p := _get_player()
	if p == null:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			if event.position.x < 340 and _joy_drag_id == -1:
				_joy_drag_id = event.index
				_joy_origin = event.position
			else:
				_cam_drag_ids[event.index] = event.position
		else:
			if event.index == _joy_drag_id:
				_joy_drag_id = -1
				p.move_vec = Vector2.ZERO
				_joy_knob.position = _joy_base.position + Vector2(43, 43)
			_cam_drag_ids.erase(event.index)
	elif event is InputEventScreenDrag:
		if event.index == _joy_drag_id:
			var delta := event.position - _joy_origin
			var clamped := delta.limit_length(55.0)
			p.move_vec = Vector2(clamped.x / 55.0, -clamped.y / 55.0)
			_joy_knob.position = _joy_base.position + Vector2(43, 43) + clamped
		elif _cam_drag_ids.has(event.index):
			var prev: Vector2 = _cam_drag_ids[event.index]
			p.rotate_camera(event.position - prev)
			_cam_drag_ids[event.index] = event.position

func _set_player_mining(active: bool) -> void:
	var p := _get_player()
	if p:
		p.is_mining = active

func _get_player():
	return get_tree().get_first_node_in_group("player")

func _refresh() -> void:
	_cash_lbl.text = ArabicShaper.prepare_rtl("المال: %d" % GameState.cash)
	_bag_lbl.text = ArabicShaper.prepare_rtl("الحقيبة: %d/%d" % [GameState.get_bag_used(), GameState.get_bag_capacity()])
	_profit_lbl.text = ArabicShaper.prepare_rtl("الربح/د: %d" % GameState.get_net_profit_per_min())
	_combo_lbl.text = ArabicShaper.prepare_rtl("Combo: x%d" % max(1, GameState.combo))
