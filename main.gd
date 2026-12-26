extends Control

var ui: Control
var user_edit: LineEdit
var pass_edit: LineEdit
var msg_lbl: Label
var map_lbl: Label
var toast_lbl: Label
var cur_user: String = "测试玩家001"
var maps: Array[String] = ["幽冥校园（黑夜）", "沙漠遗迹（黄昏）", "生化实验室（警报）"]
var map_idx: int = 0
var ver: int = 0

var f_ui: SystemFont
var f_brush: SystemFont

var s_click: AudioStreamWAV
var s_ok: AudioStreamWAV
var s_boom: AudioStreamWAV
var s_rise: AudioStreamWAV
var s_wind: AudioStreamWAV
var s_bgm: AudioStreamWAV

var p_wind: AudioStreamPlayer
var p_bgm: AudioStreamPlayer
var p_pool: Array[AudioStreamPlayer] = []
var p_idx: int = 0

var splash_canvas: Control
var splash_alpha: float = 0.0
var splash_mode: int = 0
var splash_sweep: float = -0.3

var load_canvas: Control
var load_t: float = 0.0
var load_active: bool = false

func _ready() -> void:
	DisplayServer.screen_set_orientation(DisplayServer.SCREEN_LANDSCAPE)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	f_ui = SystemFont.new()
	f_ui.font_names = PackedStringArray(["Noto Sans CJK SC", "vivo Sans", "Microsoft YaHei", "sans-serif"])
	f_ui.font_weight = 600

	f_brush = SystemFont.new()
	f_brush.font_names = PackedStringArray(["STXingkai", "华文行楷", "FZShuTi", "方正舒体", "KaiTi", "楷体", "serif"])
	f_brush.font_weight = 700

	var th: Theme = Theme.new()
	th.default_font = f_ui
	th.default_font_size = 20
	theme = th

	_build_audio()
	_init_audio()

	ui = Control.new()
	add_child(ui)
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	show_splash()

func vp_size() -> Vector2:
	var s: Vector2 = get_viewport_rect().size
	if s.x < 100.0 or s.y < 100.0:
		return Vector2(1280, 720)
	return s

# ================= 音频合成 =================
func to_wav(arr: PackedFloat32Array, looped: bool) -> AudioStreamWAV:
	var w: AudioStreamWAV = AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = 16000
	w.stereo = false
	var n: int = arr.size()
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(n * 2)
	for i in range(n):
		var v: int = int(clampf(arr[i], -1.0, 1.0) * 32767.0)
		if v < 0:
			v += 65536
		bytes[i * 2] = v & 255
		bytes[i * 2 + 1] = (v >> 8) & 255
	w.data = bytes
	if looped:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = n
	return w

func mk_click() -> AudioStreamWAV:
	var n: int = 1000
	var a: PackedFloat32Array = PackedFloat32Array()
	a.resize(n)
	var lp: float = 0.0
	for i in range(n):
		var t: float = float(i) / 16000.0
		var u: float = t / 0.06
		var env: float = exp(-u * 16.0)
		lp += (randf_range(-1.0, 1.0) - lp) * 0.14
		a[i] = (lp * 0.35 + sin(t * TAU * lerpf(180.0, 70.0, u)) * 0.6) * env * 0.75
	return to_wav(a, false)

func mk_ok() -> AudioStreamWAV:
	var n: int = 8000
	var a: PackedFloat32Array = PackedFloat32Array()
	a.resize(n)
	var fs: Array[float] = [146.83, 220.0, 293.66, 440.0]
	for i in range(n):
		var t: float = float(i) / 16000.0
		var env: float = minf(t / 0.04, 1.0) * exp(-t * 4.5)
		var s: float = 0.0
		for k in range(fs.size()):
			s += sin(t * TAU * fs[k]) * (0.26 - float(k) * 0.04)
		a[i] = tanh(s * 1.4) * env
	return to_wav(a, false)

func mk_boom() -> AudioStreamWAV:
	var dur: float = 0.72
	var n: int = int(dur * 16000.0)
	var a: PackedFloat32Array = PackedFloat32Array()
	a.resize(n)
	for i in range(n):
		var t: float = float(i) / 16000.0
		var u: float = t / dur
		var f: float = lerpf(62.0, 46.0, u)
		var ph: float = t * TAU * f
		var s: float = sin(ph * 0.5) * 0.7 + asin(sin(ph)) * (2.0 / PI) * 0.45 + sin(ph * 1.5) * 0.25
		var env: float = minf(t / 0.025, 1.0) * minf((dur - t) / 0.18, 1.0)
		a[i] = tanh(s * 2.2) * maxf(env, 0.0) * 0.9
	return to_wav(a, false)

func mk_rise() -> AudioStreamWAV:
	var dur: float = 1.85
	var n: int = int(dur * 16000.0)
	var a: PackedFloat32Array = PackedFloat32Array()
	a.resize(n)
	for i in range(n):
		var t: float = float(i) / 16000.0
		var u: float = t / dur
		var f1: float = lerpf(55.0, 110.0, u)
		var f2: float = lerpf(110.0, 164.81, u)
		var ph1: float = t * TAU * f1
		var ph2: float = t * TAU * f2
		var s: float = sin(ph1 * 0.5) * 0.65 + asin(sin(ph1)) * (2.0 / PI) * 0.42 + asin(sin(ph2)) * (2.0 / PI) * 0.28
		var env: float = minf(t / 0.08, 1.0) * minf((dur - t) / 0.25, 1.0) * (0.7 + 0.3 * sin(u * PI))
		a[i] = tanh(s * 2.1) * maxf(env, 0.0) * 0.9
	return to_wav(a, false)

func mk_wind() -> AudioStreamWAV:
	var n: int = 32000
	var a: PackedFloat32Array = PackedFloat32Array()
	a.resize(n)
	var lp1: float = 0.0
	var lp2: float = 0.0
	for i in range(n):
		var t: float = float(i) / 16000.0
		var gust: float = 0.55 + 0.45 * sin(t * TAU * 0.5) * sin(t * TAU * 1.5)
		lp1 += (randf_range(-1.0, 1.0) - lp1) * 0.08
		lp2 += (lp1 - lp2) * 0.12
		var howl: float = sin(t * TAU * 180.0 + sin(t * TAU * 2.0) * 1.8) * 0.07
		a[i] = clampf((lp2 * 0.9 + howl) * gust * 0.8, -1.0, 1.0)
	var xf: int = 1600
	for i in range(xf):
		var k: float = float(i) / float(xf)
		a[i] = a[i] * k + a[n - xf + i] * (1.0 - k)
	return to_wav(a, true)

func mk_bgm() -> AudioStreamWAV:
	var n: int = 32000
	var a: PackedFloat32Array = PackedFloat32Array()
	a.resize(n)
	var bs: Array[float] = [55.0, 65.41, 49.0, 73.42]
	for i in range(n):
		var t: float = float(i) / 16000.0
		var beat: int = int(t * 2.0) % 4
		var bt: float = fposmod(t, 0.5)
		var bf: float = bs[beat]
		var b_env: float = minf(bt / 0.02, 1.0) * exp(-bt * 4.5)
		var bass: float = tanh((sin(t * TAU * bf) * 0.75 + asin(sin(t * TAU * bf * 2.0)) * (2.0 / PI) * 0.35) * 2.0) * b_env * 0.65
		var drum: float = 0.0
		if bt < 0.09:
			var d_env: float = exp(-bt * 32.0)
			drum = (sin(t * TAU * lerpf(120.0, 40.0, bt / 0.09)) * 0.7 + randf_range(-0.2, 0.2)) * d_env * 0.55
		var pad: float = (sin(t * TAU * 220.0) + sin(t * TAU * 261.63) * 0.7 + sin(t * TAU * 329.63) * 0.4) * 0.08 * (0.65 + 0.35 * sin(t * TAU * 0.5))
		a[i] = clampf(bass + drum + pad, -1.0, 1.0)
	var xf: int = 800
	for i in range(xf):
		var k: float = float(i) / float(xf)
		a[i] = a[i] * k + a[n - xf + i] * (1.0 - k)
	return to_wav(a, true)

func _build_audio() -> void:
	s_click = mk_click()
	s_ok = mk_ok()
	s_boom = mk_boom()
	s_rise = mk_rise()
	s_wind = mk_wind()
	s_bgm = mk_bgm()

func _init_audio() -> void:
	p_wind = AudioStreamPlayer.new()
	p_wind.stream = s_wind
	p_wind.volume_db = -5.0
	add_child(p_wind)

	p_bgm = AudioStreamPlayer.new()
	p_bgm.stream = s_bgm
	p_bgm.volume_db = -3.0
	add_child(p_bgm)

	for i in range(5):
		var p: AudioStreamPlayer = AudioStreamPlayer.new()
		add_child(p)
		p_pool.append(p)

func sfx(stream: AudioStream, db: float = 0.0) -> void:
	if stream == null:
		return
	p_idx = (p_idx + 1) % p_pool.size()
	var p: AudioStreamPlayer = p_pool[p_idx]
	p.stream = stream
	p.volume_db = db
	p.play()

func start_wind(db: float) -> void:
	p_wind.volume_db = db
	if not p_wind.playing:
		p_wind.play()

func start_bgm(db: float) -> void:
	p_bgm.volume_db = db
	if not p_bgm.playing:
		p_bgm.play()

func _process(delta: float) -> void:
	if splash_canvas != null and is_instance_valid(splash_canvas):
		splash_sweep += delta * 0.85
		if splash_sweep > 1.4:
			splash_sweep = -0.3
		splash_canvas.queue_redraw()
	if load_active and load_canvas != null and is_instance_valid(load_canvas):
		load_t += delta
		load_canvas.queue_redraw()

# ================= UI 工具 =================
func clear_ui() -> void:
	splash_canvas = null
	load_canvas = null
	load_active = false
	if ui == null:
		return
	for c in ui.get_children():
		c.queue_free()

func make_bg(col: Color) -> ColorRect:
	var r: ColorRect = ColorRect.new()
	r.color = col
	r.position = Vector2.ZERO
	r.size = vp_size()
	return r

func make_lbl(txt: String, sz: int, col: Color, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l: Label = Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	l.horizontal_alignment = align
	return l

func make_btn(txt: String, col: Color, sz: int = 20) -> Button:
	var b: Button = Button.new()
	b.text = txt
	b.add_theme_font_size_override("font_size", sz)
	b.add_theme_color_override("font_color", Color.WHITE)
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = col
	sb.corner_radius_top_left = 4
	sb.corner_radius_top_right = 4
	sb.corner_radius_bottom_left = 4
	sb.corner_radius_bottom_right = 4
	sb.content_margin_left = 12.0
	sb.content_margin_right = 12.0
	sb.content_margin_top = 8.0
	sb.content_margin_bottom = 8.0
	var sbp: StyleBoxFlat = sb.duplicate()
	sbp.bg_color = col.lightened(0.2)
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", sb)
	b.add_theme_stylebox_override("pressed", sbp)
	b.button_down.connect(func(): sfx(s_click, -2.0))
	return b

# ================= 1. 开场动画 =================
func show_splash() -> void:
	ver += 1
	clear_ui()
	p_bgm.stop()
	start_wind(-3.0)
	ui.add_child(make_bg(Color.BLACK))

	splash_canvas = Control.new()
	splash_canvas.position = Vector2.ZERO
	splash_canvas.size = vp_size()
	splash_canvas.draw.connect(_draw_splash)
	ui.add_child(splash_canvas)

	splash_mode = 0
	splash_alpha = 0.0
	splash_sweep = -0.3

	var tw: Tween = create_tween()
	tw.tween_method(_set_splash_alpha, 0.0, 1.0, 0.7)
	await tw.finished

	sfx(s_boom, 3.0)
	await get_tree().create_timer(0.55).timeout
	sfx(s_boom, 3.0)
	await get_tree().create_timer(0.55).timeout
	sfx(s_boom, 3.2)
	await get_tree().create_timer(0.55).timeout
	sfx(s_boom, 3.4)
	await get_tree().create_timer(0.45).timeout

	splash_mode = 1
	splash_sweep = -0.4
	sfx(s_rise, 3.5)
	await get_tree().create_timer(2.1).timeout

	var tw2: Tween = create_tween()
	tw2.tween_method(_set_splash_alpha, 1.0, 0.0, 0.4)
	await tw2.finished
	show_loading()

func _set_splash_alpha(v: float) -> void:
	splash_alpha = v
	if splash_canvas != null and is_instance_valid(splash_canvas):
		splash_canvas.queue_redraw()

func _draw_splash() -> void:
	if splash_canvas == null or not is_instance_valid(splash_canvas):
		return
	var vp: Vector2 = vp_size()
	var w: float = vp.x
	var h: float = vp.y
	var cx: float = w * 0.5
	var cy: float = h * 0.47

	for i in range(18):
		var fx: float = fposmod(float(i) * 91.0 - splash_sweep * 320.0, w)
		var fy: float = h * 0.22 + fposmod(float(i) * 47.0, h * 0.58)
		splash_canvas.draw_line(Vector2(fx, fy), Vector2(fx + 90.0, fy - 8.0), Color(0.75, 0.85, 0.95, 0.08 * splash_alpha), 1.5)

	splash_canvas.draw_circle(Vector2(cx, cy), w * 0.28, Color(0.15, 0.17, 0.20, 0.25 * splash_alpha))
	var shear: Transform2D = Transform2D(Vector2(1.0, 0.0), Vector2(-0.18, 1.0), Vector2.ZERO)
	splash_canvas.draw_set_transform_matrix(shear)

	var txt: String = "游戏联邦" if splash_mode == 0 else "生化追击"
	var fsize: int = 138 if splash_mode == 0 else 156
	var tw: float = txt.length() * fsize * 0.92
	var pos: Vector2 = Vector2(cx - tw * 0.38, cy + fsize * 0.30)

	for k in range(3):
		splash_canvas.draw_string(f_brush, pos + Vector2(0, (k + 1) * 3.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize + 4, Color(0.75, 0.88, 1.0, 0.12 * splash_alpha))
	splash_canvas.draw_string(f_brush, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color(0.98, 0.98, 0.96, splash_alpha))

	var sx: float = w * (splash_sweep + 0.1)
	splash_canvas.draw_rect(Rect2(sx, cy - 90, 26, 180), Color(1, 1, 1, 0.10 * splash_alpha))
	splash_canvas.draw_set_transform_matrix(Transform2D.IDENTITY)

	splash_canvas.draw_string(f_ui, Vector2(80, h - 62), "GAME FEDERATION // BIOHAZARD PURSUIT", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.68, 0.72, 0.76, splash_alpha * 0.9))
	splash_canvas.draw_string(f_ui, Vector2(80, h - 34), "Godot Mobile Engine · Copyright 2026, Game Federation. All rights reserved.", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.45, 0.48, 0.52, splash_alpha * 0.85))

# ================= 2. 登录前加载（约12秒，无滴声） =================
func show_loading() -> void:
	ver += 1
	var my_ver: int = ver
	clear_ui()
	start_wind(-7.0)
	var vp: Vector2 = vp_size()
	var w: float = vp.x
	var h: float = vp.y

	load_canvas = Control.new()
	load_canvas.position = Vector2.ZERO
	load_canvas.size = vp
	load_canvas.draw.connect(_draw_bio_scene)
	ui.add_child(load_canvas)
	load_active = true
	load_t = 0.0

	var logo: Label = make_lbl("▲ 生化追击", 26, Color(0.15, 0.92, 0.48))
	logo.position = Vector2(36, 24)
	ui.add_child(logo)

	var ver_lb: Label = make_lbl("AppVer1.201.37119.0  ResVer1.201.37119.36", 15, Color(0.85, 0.88, 0.90), HORIZONTAL_ALIGNMENT_RIGHT)
	ver_lb.position = Vector2(w - 450, 28)
	ver_lb.size = Vector2(420, 24)
	ui.add_child(ver_lb)

	var log_bg: ColorRect = ColorRect.new()
	log_bg.color = Color(0.02, 0.03, 0.04, 0.72)
	log_bg.position = Vector2(42, h - 204)
	log_bg.size = Vector2(w * 0.46, 104)
	ui.add_child(log_bg)

	var log_lb: Label = make_lbl("", 15, Color(0.55, 0.90, 0.68))
	log_lb.position = Vector2(54, h - 198)
	log_lb.size = Vector2(w * 0.44, 94)
	ui.add_child(log_lb)

	var st: Label = make_lbl("正在初始化核心引擎...", 19, Color.WHITE)
	st.position = Vector2(42, h - 86)
	ui.add_child(st)

	var pc: Label = make_lbl("0.0%", 24, Color(0.20, 0.95, 0.52), HORIZONTAL_ALIGNMENT_RIGHT)
	pc.position = Vector2(w - 170, h - 90)
	pc.size = Vector2(130, 32)
	ui.add_child(pc)

	var bar_bg: ColorRect = ColorRect.new()
	bar_bg.color = Color(0.16, 0.18, 0.20)
	bar_bg.position = Vector2(42, h - 40)
	bar_bg.size = Vector2(w - 84, 12)
	ui.add_child(bar_bg)

	var bar: ColorRect = ColorRect.new()
	bar.color = Color(0.12, 0.90, 0.46)
	bar.position = Vector2(42, h - 40)
	bar.size = Vector2(0, 12)
	ui.add_child(bar)

	var stages: Array = [
		{"to": 8.0, "title": "正在初始化核心引擎...", "log": "[Boot] Game Federation Core Runtime 4.7.2", "steps": 7, "delay": 0.14},
		{"to": 18.0, "title": "正在检测手机GPU与渲染后端...", "log": "[GPU] Vulkan Mobile / Adreno 650 detected", "steps": 7, "delay": 0.14},
		{"to": 30.0, "title": "正在获取版本信息...", "log": "[Net] Fetching manifest AppVer1.201.37119.0", "steps": 7, "delay": 0.14},
		{"to": 42.0, "title": "正在校验反作弊与签名...", "log": "[Sec] Verifying APK signature & integrity...", "steps": 7, "delay": 0.15},
		{"to": 56.0, "title": "正在挂载游戏资源包...", "log": "[Pak] Mounting pak chunks 01/24 ...", "steps": 8, "delay": 0.14},
		{"to": 72.0, "title": "正在编译着色器与材质管线...", "log": "[Shader] Compiling PBR/Fog/Bloom 0/96", "steps": 9, "delay": 0.16},
		{"to": 84.0, "title": "正在烘焙地图碰撞与导航网格...", "log": "[Map] Baking 幽冥校园(黑夜) navmesh...", "steps": 7, "delay": 0.15},
		{"to": 94.0, "title": "正在解码音效与生化追击BGM...", "log": "[Audio] Decoding SFX banks & chase loop...", "steps": 6, "delay": 0.14},
		{"to": 100.0, "title": "正在连接游戏联邦安全网关...", "log": "[Auth] Secure gateway handshake OK.", "steps": 6, "delay": 0.15}
	]

	var cur_p: float = 0.0
	var logs: Array[String] = []

	for si in range(stages.size()):
		if my_ver != ver:
			return
		var stage: Dictionary = stages[si]
		var target: float = float(stage["to"])
		var steps: int = int(stage["steps"])
		var delay: float = float(stage["delay"])
		st.text = str(stage["title"])
		logs.append(str(stage["log"]))
		if logs.size() > 4:
			logs.pop_front()
		log_lb.text = "\n".join(logs)

		for k in range(steps):
			if my_ver != ver:
				return
			cur_p = lerp(cur_p, target, 0.30)
			bar.size.x = (w - 84.0) * (cur_p / 100.0)
			pc.text = "%.1f%%" % cur_p
			if si == 5:
				var sh_num: int = int((float(k + 1) / float(steps)) * 96.0)
				log_lb.text = "\n".join(logs.slice(0, logs.size() - 1)) + "\n[Shader] Compiling PBR/Fog/Bloom " + str(sh_num) + "/96"
			if si == 4:
				var pk_num: int = int((float(k + 1) / float(steps)) * 24.0)
				log_lb.text = "\n".join(logs.slice(0, logs.size() - 1)) + "\n[Pak] Mounting pak chunks " + str(pk_num) + "/24 ..."
			await get_tree().create_timer(delay).timeout

	if my_ver != ver:
		return
	bar.size.x = w - 84.0
	pc.text = "100.0%"
	sfx(s_ok, 0.0)
	await get_tree().create_timer(0.4).timeout
	show_login()

func _draw_bio_scene() -> void:
	if load_canvas == null or not is_instance_valid(load_canvas):
		return
	var vp: Vector2 = vp_size()
	var w: float = vp.x
	var h: float = vp.y
	var t: float = load_t
	var horizon: float = h * 0.58

	load_canvas.draw_rect(Rect2(0, 0, w, horizon * 0.45), Color(0.05, 0.07, 0.13))
	load_canvas.draw_rect(Rect2(0, horizon * 0.45, w, horizon * 0.30), Color(0.16, 0.14, 0.22))
	load_canvas.draw_rect(Rect2(0, horizon * 0.75, w, horizon * 0.25), Color(0.62, 0.28, 0.16))
	load_canvas.draw_circle(Vector2(w * 0.62, h * 0.26), h * 0.11, Color(0.95, 0.38, 0.18, 0.25))
	load_canvas.draw_circle(Vector2(w * 0.62, h * 0.26), h * 0.075, Color(1.0, 0.72, 0.38, 0.85))

	var ba: float = sin(t * 0.9) * 0.6
	var bo: Vector2 = Vector2(w * 0.28, horizon + 10.0)
	var bp1: Vector2 = bo + Vector2(sin(ba - 0.08), -cos(ba - 0.08)) * h * 0.75
	var bp2: Vector2 = bo + Vector2(sin(ba + 0.08), -cos(ba + 0.08)) * h * 0.75
	load_canvas.draw_colored_polygon(PackedVector2Array([bo, bp1, bp2]), Color(0.75, 0.92, 1.0, 0.10))

	var tx: float = w * 0.46
	var tw2: float = w * 0.032
	load_canvas.draw_rect(Rect2(tx, horizon * 0.25, tw2, horizon * 0.75), Color(0.10, 0.11, 0.15, 0.92))
	if int(t * 2.5) % 2 == 0:
		load_canvas.draw_circle(Vector2(tx + tw2 * 0.5, horizon * 0.14), 4.0, Color(1.0, 0.15, 0.12, 0.95))

	for i in range(10):
		var bw: float = w * (0.055 + (i % 3) * 0.02)
		var bh: float = h * (0.14 + ((i * 37) % 11) * 0.022)
		var bx: float = fposmod(float(i) * w * 0.12 - t * 14.0, w * 1.2) - w * 0.1
		load_canvas.draw_rect(Rect2(bx, horizon - bh, bw, bh), Color(0.06, 0.07, 0.10, 0.95))

	load_canvas.draw_rect(Rect2(0, horizon, w, h - horizon), Color(0.035, 0.04, 0.055))

	var vx: float = w * 0.55
	for i in range(-12, 13):
		var btx: float = vx + float(i) * (w * 0.09)
		var ttx: float = vx + float(i) * (w * 0.008)
		var cl: Color = Color(0.18, 0.85, 0.48, 0.22) if abs(i) % 3 == 0 else Color(0.45, 0.50, 0.58, 0.14)
		load_canvas.draw_line(Vector2(ttx, horizon), Vector2(btx, h), cl, 2.0)

	for j in range(10):
		var ph: float = fposmod(float(j) / 10.0 + t * 0.65, 1.0)
		var y: float = horizon + pow(ph, 2.2) * (h - horizon)
		var al: float = clamp(ph * 0.45, 0.05, 0.45)
		var cb: Color = Color(0.15, 0.95, 0.55, al) if j % 2 == 0 else Color(0.95, 0.25, 0.18, al)
		load_canvas.draw_line(Vector2(0, y), Vector2(w, y), cb, 2.0 + ph * 3.0)

	var cx: float = w * 0.50 + sin(t * 0.8) * w * 0.04
	var cy: float = horizon + h * 0.12
	var bob: float = abs(sin(t * 12.0)) * 6.0
	load_canvas.draw_circle(Vector2(cx - 30, cy - 26 - bob), 7.0, Color(0.15, 0.92, 0.50))
	load_canvas.draw_rect(Rect2(cx - 36, cy - 18 - bob, 12, 22), Color(0.12, 0.18, 0.16))
	for z in range(4):
		var zx: float = cx - 110 - float(z) * 28.0 + sin(t * 4.0 + z) * 6.0
		var zy: float = cy + 6.0 - abs(sin(t * 9.0 + z)) * 5.0
		load_canvas.draw_circle(Vector2(zx, zy - 20), 6.5, Color(0.95, 0.20, 0.16, 0.88))
		load_canvas.draw_rect(Rect2(zx - 5, zy - 13, 10, 20), Color(0.28, 0.08, 0.08, 0.90))

	for ri in range(55):
		var rx: float = fposmod(float(ri) * 137.5 - t * 420.0, w)
		var ry: float = fposmod(float(ri) * 83.3 + t * 680.0, h)
		load_canvas.draw_line(Vector2(rx, ry), Vector2(rx - 10, ry + 24), Color(0.65, 0.85, 0.95, 0.22), 1.5)

	var rp: Vector2 = Vector2(w * 0.84, h * 0.26)
	var rr: float = h * 0.11
	load_canvas.draw_circle(rp, rr, Color(0.03, 0.08, 0.06, 0.55))
	load_canvas.draw_arc(rp, rr, 0.0, TAU, 36, Color(0.18, 0.92, 0.50, 0.65), 2.0)
	var sa: float = t * 2.6
	load_canvas.draw_line(rp, rp + Vector2(cos(sa), sin(sa)) * rr, Color(0.25, 1.0, 0.55, 0.85), 2.5)

	var aa: float = (0.5 + 0.5 * sin(t * 5.0)) * 0.08
	load_canvas.draw_rect(Rect2(0, 0, w, h), Color(0.95, 0.12, 0.10, aa))
	load_canvas.draw_rect(Rect2(0, h - 230, w, 230), Color(0, 0, 0, 0.42))
	load_canvas.draw_string(f_ui, Vector2(w - 560, h - 220), "BIOHAZARD PURSUIT // 生化追击 · 真人联机追击模式", HORIZONTAL_ALIGNMENT_RIGHT, -1, 16, Color(0.95, 0.42, 0.25, 0.75))

# ================= 3. 登录/注册 =================
func show_login() -> void:
	ver += 1
	clear_ui()
	start_wind(-22.0)
	start_bgm(-10.0)
	var vp: Vector2 = vp_size()
	var w: float = vp.x
	var h: float = vp.y

	ui.add_child(make_bg(Color(0.06, 0.07, 0.09)))

	var left: VBoxContainer = VBoxContainer.new()
	left.position = Vector2(w * 0.07, h * 0.21)
	left.add_theme_constant_override("separation", 14)
	ui.add_child(left)

	var tlb: Label = make_lbl("游戏联邦 · 生化追击", 44, Color.WHITE)
	tlb.add_theme_font_override("font", f_brush)
	left.add_child(tlb)
	left.add_child(make_lbl("CF生化追击玩法 · 3D真人联机", 20, Color(0.15, 0.90, 0.48)))
	left.add_child(make_lbl("人类阵营：守住撤离点 / 拖延时间\n丧尸阵营：感染所有人类 / 追击到底", 18, Color(0.7, 0.75, 0.80)))

	var panel: ColorRect = ColorRect.new()
	panel.color = Color(0.11, 0.12, 0.15, 0.95)
	panel.position = Vector2(w * 0.52, h * 0.15)
	panel.size = Vector2(w * 0.41, h * 0.70)
	ui.add_child(panel)

	var form: VBoxContainer = VBoxContainer.new()
	form.position = Vector2(w * 0.54, h * 0.19)
	form.size = Vector2(w * 0.37, h * 0.62)
	form.add_theme_constant_override("separation", 14)
	ui.add_child(form)

	form.add_child(make_lbl("账号登录 / 注册", 28, Color.WHITE))
	user_edit = LineEdit.new()
	user_edit.placeholder_text = "输入账号（3-16位）"
	user_edit.custom_minimum_size = Vector2(0, 50)
	form.add_child(user_edit)

	pass_edit = LineEdit.new()
	pass_edit.placeholder_text = "输入密码（6-20位）"
	pass_edit.secret = true
	pass_edit.custom_minimum_size = Vector2(0, 50)
	form.add_child(pass_edit)

	msg_lbl = make_lbl("", 18, Color(1, 0.45, 0.45))
	form.add_child(msg_lbl)

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	form.add_child(row)

	var b_login: Button = make_btn("登录", Color(0.82, 0.08, 0.12), 22)
	b_login.custom_minimum_size = Vector2(165, 54)
	b_login.pressed.connect(_on_login)
	row.add_child(b_login)

	var b_reg: Button = make_btn("注册账号", Color(0.12, 0.64, 0.38), 22)
	b_reg.custom_minimum_size = Vector2(165, 54)
	b_reg.pressed.connect(_on_reg)
	row.add_child(b_reg)

	var b_test: Button = make_btn("本地测试登录", Color(0.2, 0.22, 0.27), 18)
	b_test.custom_minimum_size = Vector2(0, 46)
	b_test.pressed.connect(_on_test)
	form.add_child(b_test)

func _on_test() -> void:
	cur_user = user_edit.text.strip_edges()
	if cur_user == "":
		cur_user = "测试玩家001"
	sfx(s_ok, 0.0)
	show_enter_loading()

func _on_reg() -> void:
	var u: String = user_edit.text.strip_edges()
	var p: String = pass_edit.text
	if u.length() < 3 or p.length() < 6:
		msg_lbl.text = "账号至少3位，密码至少6位"
		return
	var cfg: ConfigFile = ConfigFile.new()
	cfg.load("user://accounts.cfg")
	var key: String = "acc_" + u
	if cfg.has_section_key("users", key):
		msg_lbl.text = "该账号已存在，请直接登录"
		return
	cfg.set_value("users", key, p)
	cfg.save("user://accounts.cfg")
	msg_lbl.add_theme_color_override("font_color", Color(0.2, 0.90, 0.48))
	msg_lbl.text = "注册成功，正在自动登录..."
	cur_user = u
	sfx(s_ok, 0.0)
	await get_tree().create_timer(0.5).timeout
	show_enter_loading()

func _on_login() -> void:
	var u: String = user_edit.text.strip_edges()
	var p: String = pass_edit.text
	if u.length() < 3 or p.length() < 6:
		msg_lbl.text = "账号至少3位，密码至少6位"
		return
	var cfg: ConfigFile = ConfigFile.new()
	cfg.load("user://accounts.cfg")
	var key: String = "acc_" + u
	if not cfg.has_section_key("users", key) or cfg.get_value("users", key) != p:
		msg_lbl.text = "账号或密码错误（可先注册或本地测试）"
		return
	cur_user = u
	sfx(s_ok, 0.0)
	show_enter_loading()

# ================= 4. 二次加载 =================
func show_enter_loading() -> void:
	ver += 1
	var my_ver: int = ver
	clear_ui()
	p_wind.stop()
	start_bgm(-5.0)
	var vp: Vector2 = vp_size()
	var w: float = vp.x
	var h: float = vp.y
	ui.add_child(make_bg(Color(0.03, 0.04, 0.05)))

	var logo: Label = make_lbl("▲ 生化追击", 36, Color(0.15, 0.92, 0.48), HORIZONTAL_ALIGNMENT_CENTER)
	logo.position = Vector2(w * 0.5 - 160, h * 0.20)
	logo.size = Vector2(320, 44)
	ui.add_child(logo)

	var tlb: Label = make_lbl("正在进入游戏...", 40, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	tlb.position = Vector2(w * 0.5 - 220, h * 0.40)
	tlb.size = Vector2(440, 50)
	ui.add_child(tlb)

	var slb: Label = make_lbl("欢迎回来，" + cur_user, 22, Color(0.68, 0.74, 0.80), HORIZONTAL_ALIGNMENT_CENTER)
	slb.position = Vector2(w * 0.5 - 220, h * 0.48)
	slb.size = Vector2(440, 32)
	ui.add_child(slb)

	var stp: Label = make_lbl("正在验证玩家身份凭证...", 18, Color(0.25, 0.90, 0.52), HORIZONTAL_ALIGNMENT_CENTER)
	stp.position = Vector2(w * 0.5 - 220, h * 0.56)
	stp.size = Vector2(440, 28)
	ui.add_child(stp)

	var bbg: ColorRect = ColorRect.new()
	bbg.color = Color(0.16, 0.18, 0.20)
	bbg.position = Vector2(w * 0.30, h * 0.66)
	bbg.size = Vector2(w * 0.40, 10)
	ui.add_child(bbg)

	var bar: ColorRect = ColorRect.new()
	bar.color = Color(0.12, 0.90, 0.46)
	bar.position = Vector2(w * 0.30, h * 0.66)
	bar.size = Vector2(0, 10)
	ui.add_child(bar)

	var steps: Array[String] = ["正在验证玩家身份凭证...", "正在同步玩家云端档案与段位...", "正在加载仓库与武器配置...", "正在构建3D大厅场景..."]
	for i in range(1, 41):
		if my_ver != ver:
			return
		var r: float = float(i) / 40.0
		bar.size.x = w * 0.40 * r
		stp.text = steps[min(int(r * 4.0), 3)]
		await get_tree().create_timer(0.075).timeout

	if my_ver != ver:
		return
	sfx(s_ok, 0.0)
	await get_tree().create_timer(0.25).timeout
	show_lobby()

# ================= 5. 主界面（完整恢复图2） =================
func show_lobby() -> void:
	ver += 1
	clear_ui()
	p_wind.stop()
	start_bgm(-2.0)

	var vp: Vector2 = vp_size()
	var w: float = vp.x
	var h: float = vp.y

	ui.add_child(make_bg(Color(0.055, 0.06, 0.07)))

	var top: ColorRect = ColorRect.new()
	top.color = Color(0.08, 0.09, 0.11)
	top.position = Vector2(0, 0)
	top.size = Vector2(w, 56)
	ui.add_child(top)

	var nav: HBoxContainer = HBoxContainer.new()
	nav.position = Vector2(24, 12)
	nav.size = Vector2(w - 48, 36)
	nav.add_theme_constant_override("separation", 26)
	top.add_child(nav)
	nav.add_child(make_lbl("游戏联邦", 24, Color(0.92, 0.14, 0.16)))
	var nav_items: Array[String] = ["商店", "通行证", "活动", "好友", "邮件", "设置"]
	for item in nav_items:
		nav.add_child(make_lbl(item, 20, Color(0.88, 0.90, 0.93)))

	var mid: ColorRect = ColorRect.new()
	mid.color = Color(0.09, 0.11, 0.13)
	mid.position = Vector2(w * 0.24, 84)
	mid.size = Vector2(w * 0.43, h * 0.58)
	ui.add_child(mid)

	var mid_lb: Label = make_lbl("【3D大厅 / 动态背景展示区】\n下一步接入：3D生化追击地图与角色", 22, Color(0.65, 0.70, 0.76), HORIZONTAL_ALIGNMENT_CENTER)
	mid_lb.position = Vector2(0, mid.size.y * 0.40)
	mid_lb.size = Vector2(mid.size.x, 80)
	mid.add_child(mid_lb)

	var left: VBoxContainer = VBoxContainer.new()
	left.position = Vector2(32, 88)
	left.add_theme_constant_override("separation", 10)
	ui.add_child(left)
	left.add_child(make_lbl("丧尸追人类", 28, Color.WHITE))
	left.add_child(make_lbl("段位分 1200", 18, Color(0.16, 0.88, 0.48)))

	var b_start: Button = make_btn("开始游戏", Color(0.84, 0.08, 0.12), 26)
	b_start.custom_minimum_size = Vector2(190, 60)
	b_start.pressed.connect(_on_start)
	left.add_child(b_start)

	var b_avatar: Button = make_btn("头像", Color(0.12, 0.13, 0.16), 20)
	b_avatar.custom_minimum_size = Vector2(160, 46)
	b_avatar.pressed.connect(_on_tip_avatar)
	left.add_child(b_avatar)

	var b_map: Button = make_btn("选择地图", Color(0.12, 0.13, 0.16), 20)
	b_map.custom_minimum_size = Vector2(160, 46)
	b_map.pressed.connect(_on_map)
	left.add_child(b_map)

	var b_friend: Button = make_btn("好友", Color(0.12, 0.13, 0.16), 20)
	b_friend.custom_minimum_size = Vector2(160, 46)
	b_friend.pressed.connect(_on_tip_friend)
	left.add_child(b_friend)

	var b_rank: Button = make_btn("段位", Color(0.12, 0.13, 0.16), 20)
	b_rank.custom_minimum_size = Vector2(160, 46)
	b_rank.pressed.connect(_on_tip_rank)
	left.add_child(b_rank)

	var b_chat: Button = make_btn("聊天频道", Color(0.08, 0.10, 0.12), 18)
	b_chat.position = Vector2(32, h - 126)
	b_chat.size = Vector2(160, 44)
	b_chat.pressed.connect(_on_tip_chat)
	ui.add_child(b_chat)

	var small: HBoxContainer = HBoxContainer.new()
	small.position = Vector2(32, h - 72)
	small.add_theme_constant_override("separation", 8)
	ui.add_child(small)
	var small_items: Array[String] = ["仓库", "交易", "图鉴"]
	for item2 in small_items:
		var b2: Button = make_btn(item2, Color(0.10, 0.11, 0.14), 16)
		b2.custom_minimum_size = Vector2(72, 38)
		b2.pressed.connect(_on_tip_small)
		small.add_child(b2)

	var right: VBoxContainer = VBoxContainer.new()
	right.position = Vector2(w - 350, h - 190)
	right.size = Vector2(320, 160)
	right.alignment = BoxContainer.ALIGNMENT_END
	right.add_theme_constant_override("separation", 8)
	ui.add_child(right)
	right.add_child(make_lbl("当前地图", 16, Color(0.55, 0.60, 0.65), HORIZONTAL_ALIGNMENT_RIGHT))
	map_lbl = make_lbl(maps[0], 24, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT)
	right.add_child(map_lbl)
	var b_match: Button = make_btn("开始匹配", Color(0.14, 0.80, 0.44), 24)
	b_match.custom_minimum_size = Vector2(220, 58)
	b_match.pressed.connect(_on_match)
	right.add_child(b_match)
	right.add_child(make_lbl("房间模式（开发中）", 14, Color(0.5, 0.54, 0.58), HORIZONTAL_ALIGNMENT_RIGHT))

	toast_lbl = make_lbl("已登录：" + cur_user, 16, Color(0.45, 0.50, 0.55))
	toast_lbl.position = Vector2(w * 0.40, h - 34)
	ui.add_child(toast_lbl)

func _on_tip_avatar() -> void:
	toast_lbl.text = "头像界面开发中"

func _on_tip_friend() -> void:
	toast_lbl.text = "好友列表开发中"

func _on_tip_rank() -> void:
	toast_lbl.text = "段位详情开发中"

func _on_tip_chat() -> void:
	toast_lbl.text = "聊天频道开发中"

func _on_tip_small() -> void:
	toast_lbl.text = "仓库 / 交易 / 图鉴开发中"

func _on_map() -> void:
	map_idx = (map_idx + 1) % maps.size()
	map_lbl.text = maps[map_idx]
	toast_lbl.text = "已切换地图：" + maps[map_idx]
	sfx(s_ok, -4.0)

func _on_start() -> void:
	sfx(s_ok, -2.0)
	toast_lbl.text = "准备进入：" + maps[map_idx] + "（下一步接入3D玩法）"

func _on_match() -> void:
	sfx(s_ok, -2.0)
	toast_lbl.text = "匹配请求已发送，正在搜索房间..."
