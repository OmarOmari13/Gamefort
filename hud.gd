class_name Hud
extends CanvasLayer

signal fire_pressed
signal upgrade_pressed(kind)
signal next_pressed
signal retry_pressed

class Joy extends Control:
	var vec := Vector2.ZERO
	var touch_id := -1
	var center := Vector2.ZERO
	var knob := Vector2.ZERO
	var radius := 90.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _input(e: InputEvent) -> void:
		var vs := get_viewport_rect().size
		if e is InputEventScreenTouch:
			if e.pressed and touch_id == -1 and e.position.x < vs.x * 0.6 and e.position.y > vs.y * 0.4:
				touch_id = e.index
				center = e.position
				knob = center
				queue_redraw()
			elif not e.pressed and e.index == touch_id:
				touch_id = -1
				vec = Vector2.ZERO
				queue_redraw()
		elif e is InputEventScreenDrag and e.index == touch_id:
			var d: Vector2 = e.position - center
			if d.length() > radius:
				d = d.normalized() * radius
			knob = center + d
			vec = d / radius
			queue_redraw()

	func _draw() -> void:
		if touch_id != -1:
			draw_circle(center, radius, Color(1, 1, 1, 0.2))
			draw_circle(knob, 40.0, Color(1, 1, 1, 0.55))

var joy: Joy
var info: Label
var level_label: Label
var bar: ProgressBar
var bar_label: Label
var hp_bar: ProgressBar
var banner: Label
var fire_btn: Button
var upg_buttons := {}
var end_panel: PanelContainer
var end_label: Label
var end_btn: Button
var end_win := true
var pause_btn: Button

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	joy = Joy.new()
	add_child(joy)
	joy.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	level_label = _label("", 34, 0.0, 0.0, 20, 16, 400, 60)
	info = _label("", 22, 0.0, 0.0, 20, 62, 420, 96)

	bar = ProgressBar.new()
	bar.show_percentage = false
	_place(bar, 0.0, 0.0, 20, 102, 400, 128)
	add_child(bar)
	bar_label = _label("", 20, 0.0, 0.0, 28, 100, 400, 130)

	hp_bar = ProgressBar.new()
	hp_bar.show_percentage = false
	hp_bar.modulate = Color(1.0, 0.35, 0.35)
	hp_bar.max_value = 1.0
	hp_bar.value = 1.0
	_place(hp_bar, 0.0, 0.0, 20, 138, 400, 160)
	add_child(hp_bar)
	hp_bar.visible = false

	pause_btn = Button.new()
	pause_btn.text = "II"
	pause_btn.add_theme_font_size_override("font_size", 28)
	_place(pause_btn, 1.0, 0.0, -100, 16, -20, 86)
	pause_btn.pressed.connect(_on_pause)
	add_child(pause_btn)

	var names := {"cap": "Carry +1", "dmg": "Cannon +1", "spd": "Speed +10%"}
	var i := 0
	for k in names:
		var b := Button.new()
		b.text = names[k]
		b.add_theme_font_size_override("font_size", 20)
		_place(b, 1.0, 0.0, -290, 110 + i * 62, -20, 166 + i * 62)
		b.pressed.connect(func(): upgrade_pressed.emit(k))
		add_child(b)
		upg_buttons[k] = b
		i += 1

	fire_btn = Button.new()
	fire_btn.text = "FIRE"
	fire_btn.add_theme_font_size_override("font_size", 40)
	fire_btn.modulate = Color(1.0, 0.5, 0.4)
	_place(fire_btn, 1.0, 1.0, -230, -270, -30, -70)
	fire_btn.pressed.connect(func(): fire_pressed.emit())
	add_child(fire_btn)
	fire_btn.visible = false

	banner = _label("", 34, 0.5, 0.28, -320, 0, 320, 120)
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	banner.modulate.a = 0.0

	end_panel = PanelContainer.new()
	_place(end_panel, 0.5, 0.5, -280, -160, 280, 160)
	add_child(end_panel)
	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	end_panel.add_child(vb)
	end_label = Label.new()
	end_label.add_theme_font_size_override("font_size", 36)
	end_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(end_label)
	end_btn = Button.new()
	end_btn.add_theme_font_size_override("font_size", 34)
	end_btn.custom_minimum_size = Vector2(0, 80)
	end_btn.pressed.connect(func():
		end_panel.visible = false
		if end_win:
			next_pressed.emit()
		else:
			retry_pressed.emit())
	vb.add_child(end_btn)
	end_panel.visible = false

func _place(c: Control, ax: float, ay: float, l: float, t: float, r: float, b: float) -> void:
	c.anchor_left = ax
	c.anchor_right = ax
	c.anchor_top = ay
	c.anchor_bottom = ay
	c.offset_left = l
	c.offset_top = t
	c.offset_right = r
	c.offset_bottom = b

func _label(text: String, size: int, ax: float, ay: float, l: float, t: float, r: float, b: float) -> Label:
	var lb := Label.new()
	lb.text = text
	lb.add_theme_font_size_override("font_size", size)
	lb.add_theme_constant_override("outline_size", 8)
	lb.add_theme_color_override("font_outline_color", Color.BLACK)
	_place(lb, ax, ay, l, t, r, b)
	lb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(lb)
	return lb

func _on_pause() -> void:
	get_tree().paused = not get_tree().paused
	pause_btn.text = ">" if get_tree().paused else "II"

func set_info(level_text: String, text: String) -> void:
	level_label.text = level_text
	info.text = text

func set_progress(f: float, text: String) -> void:
	bar.max_value = 1.0
	bar.value = f
	bar_label.text = text

func set_hp(f: float, shown: bool) -> void:
	hp_bar.visible = shown
	hp_bar.value = f

func set_fire_visible(v: bool) -> void:
	fire_btn.visible = v

func set_upgrades(texts: Dictionary) -> void:
	for k in upg_buttons:
		upg_buttons[k].text = texts[k]

func show_banner(text: String) -> void:
	banner.text = text
	banner.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_interval(2.2)
	tw.tween_property(banner, "modulate:a", 0.0, 0.6)

func show_end(win: bool, text: String) -> void:
	end_win = win
	end_label.text = text
	end_btn.text = "NEXT LEVEL" if win else "RETRY"
	end_panel.visible = true
