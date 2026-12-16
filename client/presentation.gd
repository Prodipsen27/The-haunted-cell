extends Control

const BODY := preload("res://art/Inter-Regular.ttf")
const HEADLINE := preload("res://art/InterDisplay-Bold.ttf")
const PAPER := Color("#eae9dd")
const STEEL := Color("#a6b0aa")
const AMBER := Color("#f0b676")
const RUST := Color("#ff8068")
const MENU_IMAGE := "res://art/annex-entrance.webp"

var menu_visible := true
var menu_image: Texture2D

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	if ResourceLoader.exists(MENU_IMAGE):
		menu_image = load(MENU_IMAGE)

func show_menu_art(visible_now: bool) -> void:
	if menu_visible != visible_now:
		menu_visible = visible_now
		queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#101717"))
	if menu_visible and menu_image:
		var width := size.x
		var height := width * menu_image.get_height() / menu_image.get_width()
		draw_texture_rect(menu_image, Rect2(0, 0, width, height), false)
		for row in range(32):
			var position := float(row) / 32
			var shade := smoothstep(0.10, 0.75, position) * 0.98
			draw_rect(Rect2(0, position * size.y, size.x, size.y / 32 + 1), Color(0.048, 0.073, 0.073, shade))
	else:
		for row in range(22):
			var position := float(row) / 22
			draw_rect(Rect2(0, position * size.y, size.x, size.y / 22 + 1),
				Color("#192321").lerp(Color("#101617"), position))
	draw_rect(Rect2(0, 0, size.x, 3), AMBER.darkened(0.16))

static func panel(fill: Color, line: Color, radius: int = 8) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = line
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 12.0
	style.content_margin_right = 12.0
	style.content_margin_top = 6.0
	style.content_margin_bottom = 6.0
	return style

static func make_theme() -> Theme:
	var theme := Theme.new()
	theme.default_font = BODY
	theme.default_font_size = 15
	theme.set_color("font_color", "Label", PAPER)
	theme.set_color("font_color", "Button", PAPER)
	theme.set_color("font_hover_color", "Button", Color.WHITE)
	theme.set_color("font_pressed_color", "Button", PAPER)
	theme.set_color("font_disabled_color", "Button", Color("#929e98"))
	theme.set_font("font", "Button", HEADLINE)
	theme.set_stylebox("normal", "Button", panel(Color("#24322e"), Color("#46584e")))
	theme.set_stylebox("hover", "Button", panel(Color("#34463e"), Color("#728d7b")))
	theme.set_stylebox("pressed", "Button", panel(Color("#423226"), AMBER))
	theme.set_stylebox("disabled", "Button", panel(Color("#1c2523"), Color("#34403a")))
	var focus := panel(Color.TRANSPARENT, AMBER)
	focus.set_border_width_all(2)
	theme.set_stylebox("focus", "Button", focus)
	theme.set_stylebox("normal", "LineEdit", panel(Color("#131d1d"), Color("#52635c")))
	theme.set_stylebox("focus", "LineEdit", focus)
	theme.set_color("font_color", "LineEdit", PAPER)
	theme.set_color("font_placeholder_color", "LineEdit", STEEL)
	return theme

static func primary(button: Button) -> void:
	for state in ["font_color", "font_hover_color", "font_pressed_color"]:
		button.add_theme_color_override(state, Color("#211711"))
	button.add_theme_stylebox_override("normal", panel(AMBER, Color("#ffca93")))
	button.add_theme_stylebox_override("hover", panel(Color("#ffc78c"), Color("#ffdaa8")))
	button.add_theme_stylebox_override("pressed", panel(Color("#cf8f58"), AMBER))
