extends CanvasLayer

var HEART_TEX: Texture2D = preload("res://assets/art/Heart.png")
const PHASE2_TEXTURE_PATH := "res://assets/art/PHASE2.png"

# Refs
var _timer_label: Label
var _boss_fill: Panel
var _boss_name: Label

var _heart_row: HBoxContainer
var _max_hearts: int = 0

var _pause_overlay: Control
var _phase_banner: TextureRect


func _sb(bg: Color, border: Color = Color(0,0,0,0), radius := 4, bw := 1) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	
	s.corner_radius_top_left = radius
	s.corner_radius_top_right = radius
	s.corner_radius_bottom_left = radius
	s.corner_radius_bottom_right = radius
	
	s.border_color = border
	s.border_width_top = bw
	s.border_width_bottom = bw
	s.border_width_left = bw
	s.border_width_right = bw
	
	return s


func _mk_heart() -> TextureRect:
	var h := TextureRect.new()
	h.texture = HEART_TEX
	h.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	h.custom_minimum_size = Vector2(20, 20)
	return h


func _ready() -> void:
	var ACCENT_AMBER := Color(1.0, 0.75, 0.1, 0.95)
	var BG_DARK := Color(0.02, 0.04, 0.08, 0.85)
	var BOSS_RED_VIBRANT := Color(1.0, 0.2, 0.2, 0.98)
	var TIMER_GREEN := Color(0.2, 1.0, 0.2, 0.95)

	var top_bar := MarginContainer.new()
	add_child(top_bar)
	top_bar.anchors_preset = Control.PRESET_TOP_WIDE
	
	top_bar.add_theme_stylebox_override("panel", _sb(BG_DARK, ACCENT_AMBER * 0.4, 0, 1))
	top_bar.custom_minimum_size = Vector2(0, 60)
	top_bar.add_theme_constant_override("margin_left", 30)
	top_bar.add_theme_constant_override("margin_right", 30)
	top_bar.add_theme_constant_override("margin_top", 8)
	top_bar.add_theme_constant_override("margin_bottom", 8)
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var row := HBoxContainer.new()
	top_bar.add_child(row)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 25)

	var left := HBoxContainer.new()
	left.add_theme_constant_override("separation", 5) 
	row.add_child(left)
	
	var heart_bg := MarginContainer.new()
	heart_bg.add_theme_stylebox_override("panel", _sb(BG_DARK * 0.5, ACCENT_AMBER * 0.7, 4, 1))
	heart_bg.add_theme_constant_override("margin_left", 4) 
	heart_bg.add_theme_constant_override("margin_right", 4)
	left.add_child(heart_bg)
	
	var heart_row := HBoxContainer.new()
	heart_bg.add_child(heart_row)
	heart_row.add_theme_constant_override("separation", 5) 
	for i in 3:
		heart_row.add_child(_mk_heart())
	left.custom_minimum_size = Vector2(80, 0)

	_heart_row = heart_row
	_max_hearts = _heart_row.get_child_count()

	var center := Control.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(center)

	var bar_root := MarginContainer.new()
	center.add_child(bar_root)
	bar_root.anchor_left = 0.5
	bar_root.anchor_right = 0.5
	bar_root.anchor_top = 0.5
	bar_root.anchor_bottom = 0.5
	bar_root.position = Vector2(-380, -10) 
	bar_root.custom_minimum_size = Vector2(700, 20)
	bar_root.add_theme_constant_override("margin_top", 0)
	bar_root.add_theme_constant_override("margin_bottom", 0)

	var bar_bg := Panel.new()
	bar_bg.add_theme_stylebox_override("panel", _sb(Color(0.08,0.1,0.15,0.9), ACCENT_AMBER, 4, 2)) 
	bar_root.add_child(bar_bg)

	_boss_name = Label.new()
	_boss_name.text = ""
	_boss_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_boss_name.add_theme_font_size_override("font_size", 16)
	_boss_name.add_theme_color_override("font_color", ACCENT_AMBER)
	bar_root.add_child(_boss_name)
	_boss_name.size_flags_vertical = Control.SIZE_SHRINK_BEGIN

	_boss_fill = Panel.new()
	_boss_fill.anchor_left = 0.0
	_boss_fill.anchor_right = 0.8
	_boss_fill.anchor_top = 0.0
	_boss_fill.anchor_bottom = 1.0
	
	var fill_style := _sb(BOSS_RED_VIBRANT, Color(0,0,0,0), 4, 0)
	_boss_fill.add_theme_stylebox_override("panel", fill_style)
	bar_bg.add_child(_boss_fill)

	var glow := Panel.new()
	glow.anchor_left = 0.0
	glow.anchor_right = 1.0
	glow.anchor_top = 0.0
	glow.anchor_bottom = 0.0
	glow.offset_bottom = 10
	glow.add_theme_stylebox_override("panel", _sb(Color(1,1,1,0.15), Color(0,0,0,0), 4, 0))
	_boss_fill.add_child(glow)

	await get_tree().process_frame
	var w := bar_bg.size.x
	var h := bar_bg.size.y
	for x in range(50, int(w), 50):
		var tick := ColorRect.new()
		tick.color = ACCENT_AMBER * 0.3 
		tick.size = Vector2(1, h)
		tick.position = Vector2(x, 0)
		bar_bg.add_child(tick)

	var right := HBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_SHRINK_END
	row.add_child(right)
	
	_timer_label = Label.new()
	_timer_label.text = "00:00"
	_timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_timer_label.add_theme_font_size_override("font_size", 25) 
	_timer_label.add_theme_color_override("font_color", TIMER_GREEN)
	right.add_child(_timer_label)


func set_boss_hp_ratio(ratio: float) -> void:
	_boss_fill.anchor_right = clampf(ratio, 0.0, 1.0)


func set_timer_seconds(total: int) -> void:
	var m := total / 60
	var s := total % 60
	var time_str = "%02d:%02d" % [m, s]
	_timer_label.text = time_str


func set_player_lives(lives: int) -> void:
	if _heart_row == null:
		return

	for i in range(_heart_row.get_child_count()):
		var h := _heart_row.get_child(i)
		if h is TextureRect:
			(h as TextureRect).modulate = Color(1, 1, 1, 1) if i < lives else Color(1, 1, 1, 0.2)


func create_pause_overlay() -> void:
	if _pause_overlay != null:
		return

	_pause_overlay = Control.new()
	_pause_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE  
	_pause_overlay.anchor_left = 0
	_pause_overlay.anchor_top = 0
	_pause_overlay.anchor_right = 1
	_pause_overlay.anchor_bottom = 1
	add_child(_pause_overlay)

	var bg := ColorRect.new()
	bg.color = Color(0,0,0,0.55)
	bg.anchor_left = 0
	bg.anchor_top = 0
	bg.anchor_right = 1
	bg.anchor_bottom = 1
	_pause_overlay.add_child(bg)

	var lbl := Label.new()
	lbl.text = "PAUSA"
	lbl.add_theme_font_size_override("font_size", 64)
	lbl.add_theme_color_override("font_color", Color(1,1,1,0.85))
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.anchor_left = 0
	lbl.anchor_top = 0
	lbl.anchor_right = 1
	lbl.anchor_bottom = 1
	_pause_overlay.add_child(lbl)

	_pause_overlay.visible = false


func set_paused(p: bool) -> void:
	if _pause_overlay == null:
		create_pause_overlay()

	_pause_overlay.visible = p


# ====================== PHASE BANNER ======================

func show_phase_banner(phase: int) -> void:
	# Por ahora solo mostramos algo en PHASE 2
	if phase != 2:
		return

	var tex: Texture2D = load(PHASE2_TEXTURE_PATH)
	if tex == null:
		push_warning("HUD: No se pudo cargar PHASE2.png en " + PHASE2_TEXTURE_PATH)
		return

	if _phase_banner == null:
		_phase_banner = TextureRect.new()
		_phase_banner.name = "PhaseBanner"
		_phase_banner.texture = tex
		_phase_banner.stretch_mode = TextureRect.STRETCH_KEEP
		_phase_banner.modulate = Color(1, 1, 1, 0.0)

		# Centrado en pantalla
		_phase_banner.anchor_left = 0.5
		_phase_banner.anchor_top = 0.5
		_phase_banner.anchor_right = 0.5
		_phase_banner.anchor_bottom = 0.5
		_phase_banner.position = Vector2.ZERO

		add_child(_phase_banner)
	else:
		_phase_banner.texture = tex
		_phase_banner.modulate = Color(1, 1, 1, 0.0)

	_phase_banner.scale = Vector2(0.6, 0.6)

	var tw := create_tween()
	tw.tween_property(_phase_banner, "modulate:a", 1.0, 0.25)
	tw.tween_property(_phase_banner, "scale", Vector2(1.1, 1.1), 0.20)
	tw.tween_property(_phase_banner, "scale", Vector2(1.0, 1.0), 0.10)
	tw.tween_interval(0.6)
	tw.tween_property(_phase_banner, "modulate:a", 0.0, 0.4)
