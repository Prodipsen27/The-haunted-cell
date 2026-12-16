extends Control

const BODY := preload("res://art/Inter-Regular.ttf")
const HEADLINE := preload("res://art/InterDisplay-Bold.ttf")
const PAPER := Color("#eae9dd")
const STEEL := Color("#a6b0aa")
const AMBER := Color("#f0b676")
const RUST := Color("#ff8068")
const CYAN := Color("#66e3ff")
const EMERALD := Color("#72e2c3")
const MENU_IMAGE := "res://art/annex-entrance.webp"

var menu_visible := true
var menu_image: Texture2D
var clips: Dictionary = {}
var players: Array[AudioStreamPlayer] = []
var next_player := 0
var headless := false

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	headless = DisplayServer.get_name() == "headless"
	if ResourceLoader.exists(MENU_IMAGE):
		menu_image = load(MENU_IMAGE)
	if not headless:
		_init_audio()

func _init_audio() -> void:
	for i in 6:
		var p := AudioStreamPlayer.new()
		add_child(p)
		players.append(p)
	clips["shot"] = _synth(0.11, func(t: float) -> float:
		var env := exp(-t * 34.0)
		return (sin(TAU * (620.0 - t * 3400.0) * t) * 0.7 + randf_range(-0.35, 0.35)) * env)
	clips["super_shot"] = _synth(0.15, func(t: float) -> float:
		var env := exp(-t * 26.0)
		return (sin(TAU * (940.0 - t * 4200.0) * t) * 0.65 + sin(TAU * 1480.0 * t) * 0.35) * env)
	clips["slash"] = _synth(0.18, func(t: float) -> float:
		var env := exp(-t * 20.0)
		return (sin(TAU * (135.0 - t * 420.0) * t) * 0.75 + randf_range(-0.45, 0.45) * exp(-t * 35.0)) * env)
	clips["breach"] = _synth(0.45, func(t: float) -> float:
		var env := clampf(1.0 - t / 0.45, 0.0, 1.0)
		var siren := sin(TAU * (310.0 + sin(t * 28.0) * 90.0) * t) * 0.55
		return (siren + randf_range(-0.4, 0.4) * exp(-t * 7.0)) * env)
	clips["emp"] = _synth(0.34, func(t: float) -> float:
		var env := exp(-t * 7.5)
		return (sin(TAU * (520.0 - t * 1100.0) * t) * 0.65 + sin(TAU * 92.0 * t) * 0.35) * env)
	clips["roar"] = _synth(0.38, func(t: float) -> float:
		var env := sin(minf(1.0, t / 0.08) * PI * 0.5) * exp(-t * 5.0)
		var f := 140.0 - t * 150.0 + sin(t * 55.0) * 18.0
		return clampf(sin(TAU * f * t) * 1.6 + randf_range(-0.25, 0.25), -1.0, 1.0) * env)
	clips["blackout"] = _synth(0.32, func(t: float) -> float:
		var env := exp(-t * 6.5)
		return sin(TAU * maxf(45.0, 240.0 - t * 560.0) * t) * env)
	clips["breaker"] = _synth(0.26, func(t: float) -> float:
		var env := exp(-t * 9.0)
		var freq := 360.0 if t < 0.11 else 540.0
		return sin(TAU * freq * t) * env)
	clips["build"] = _synth(0.09, func(t: float) -> float:
		return (sin(TAU * 780.0 * t) * 0.6 + sin(TAU * 1180.0 * t) * 0.4) * exp(-t * 42.0))

func _synth(duration: float, wave: Callable) -> AudioStreamWAV:
	var rate := 22050
	var count := int(duration * rate)
	var pcm := PackedByteArray()
	pcm.resize(count * 2)
	for i in count:
		var sample := clampf(float(wave.call(float(i) / rate)) * 0.42, -1.0, 1.0)
		pcm.encode_s16(i * 2, clampi(int(sample * 32767.0), -32768, 32767))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.stereo = false
	stream.data = pcm
	return stream

func sfx(kind: String, volume_db: float = -3.0) -> void:
	if headless or not clips.has(kind) or players.is_empty():
		return
	var p := players[next_player]
	next_player = (next_player + 1) % players.size()
	p.stream = clips[kind]
	p.volume_db = clampf(volume_db, -28.0, 4.0)
	p.play()

func show_menu_art(visible_now: bool) -> void:
	if menu_visible != visible_now:
		menu_visible = visible_now
		queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#0d1316"))
	if menu_visible and menu_image:
		var width := size.x
		var height := width * menu_image.get_height() / menu_image.get_width()
		draw_texture_rect(menu_image, Rect2(0, 0, width, height), false)
		for row in range(32):
			var position := float(row) / 32
			var shade := smoothstep(0.08, 0.72, position) * 0.98
			draw_rect(Rect2(0, position * size.y, size.x, size.y / 32 + 1), Color(0.038, 0.058, 0.064, shade))
	else:
		for row in range(22):
			var position := float(row) / 22
			draw_rect(Rect2(0, position * size.y, size.x, size.y / 22 + 1),
				Color("#151f20").lerp(Color("#0c1215"), position))
	draw_rect(Rect2(0, 0, size.x, 3), AMBER.darkened(0.16))

static func panel(fill: Color, line: Color, radius: int = 8) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = line
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 10.0
	style.content_margin_right = 10.0
	style.content_margin_top = 5.0
	style.content_margin_bottom = 5.0
	return style

static func make_theme() -> Theme:
	var theme := Theme.new()
	theme.default_font = BODY
	theme.default_font_size = 14
	theme.set_color("font_color", "Label", PAPER)
	theme.set_color("font_color", "Button", PAPER)
	theme.set_color("font_hover_color", "Button", Color.WHITE)
	theme.set_color("font_pressed_color", "Button", PAPER)
	theme.set_color("font_disabled_color", "Button", Color("#7c8a85"))
	theme.set_font("font", "Button", HEADLINE)
	theme.set_stylebox("normal", "Button", panel(Color("#202d2a"), Color("#44574e")))
	theme.set_stylebox("hover", "Button", panel(Color("#2e403a"), Color("#6e8b7a")))
	theme.set_stylebox("pressed", "Button", panel(Color("#3d2f24"), AMBER))
	theme.set_stylebox("disabled", "Button", panel(Color("#171f1e"), Color("#2c3733")))
	var focus := panel(Color.TRANSPARENT, AMBER)
	focus.set_border_width_all(2)
	theme.set_stylebox("focus", "Button", focus)
	theme.set_stylebox("normal", "LineEdit", panel(Color("#111a1b"), Color("#4d5f58")))
	theme.set_stylebox("focus", "LineEdit", focus)
	theme.set_color("font_color", "LineEdit", PAPER)
	theme.set_color("font_placeholder_color", "LineEdit", STEEL)
	return theme

static func primary(button: Button) -> void:
	for state in ["font_color", "font_hover_color", "font_pressed_color"]:
		button.add_theme_color_override(state, Color("#1e150f"))
	button.add_theme_stylebox_override("normal", panel(AMBER, Color("#ffca93")))
	button.add_theme_stylebox_override("hover", panel(Color("#ffc78c"), Color("#ffdaa8")))
	button.add_theme_stylebox_override("pressed", panel(Color("#cf8f58"), AMBER))

static func danger(button: Button) -> void:
	for state in ["font_color", "font_hover_color", "font_pressed_color"]:
		button.add_theme_color_override(state, Color("#fff3ef"))
	button.add_theme_stylebox_override("normal", panel(Color("#6b2620"), Color("#ff7d66")))
	button.add_theme_stylebox_override("hover", panel(Color("#873129"), Color("#ffa18f")))
	button.add_theme_stylebox_override("pressed", panel(Color("#521c17"), RUST))
