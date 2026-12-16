extends Control

signal room_selected(room_id: int)

const TILE := 10.0
const GRID_SIZE := 43
const SHELTER_NAMES := ["LAUNDRY", "RADIO", "PUMP", "FIRST AID", "ARCHIVE", "PANTRY"]
const SHELTER_ART := [
	preload("res://art/shelters/shelter_01_laundry.png"),
	preload("res://art/shelters/shelter_02_radio.png"),
	preload("res://art/shelters/shelter_03_pump.png"),
	preload("res://art/shelters/shelter_04_first_aid.png"),
	preload("res://art/shelters/shelter_05_archive.png"),
	preload("res://art/shelters/shelter_06_pantry.png"),
]
const DEFENDER_ART := [
	preload("res://art/characters/child_mina_sprite.png"),
	preload("res://art/characters/child_dev_sprite.png"),
]
const HUNTER_ART := preload("res://art/characters/inspector_board_sprite.png")
const MINA_WALK := preload("res://art/animations/mina_walk_4dir_sheet.png")
const INSPECTOR_ACTIONS := preload("res://art/animations/inspector_actions_4x4_sheet.png")
const SHELTER_LIGHT := preload("res://art/lighting/light_warm_shelter_512.png")
var points := {
	"Desk": Vector2i(21, 39), "Entrance": Vector2i(21, 1),
	"N": Vector2i(11, 12), "E": Vector2i(31, 12),
	"M": Vector2i(11, 20), "Q": Vector2i(31, 20),
	"W": Vector2i(11, 33), "S": Vector2i(31, 32),
}
var floor_texture: Texture2D
var rooms_on_grid: Array = []
var navigation := AStarGrid2D.new()
var routes := {}
const JUNCTIONS := ["N", "E", "M", "Q", "W", "S"]
const MAX_HP := [0, 72, 108, 152]
const ME := Color("#72e2c3")
const ALLY := Color("#80adff")
const DANGER := Color("#ff6854")
const TEXT := Color("#dce8ec")
const MUTED := Color("#899fab")
const EXTENT := Vector2.ONE * GRID_SIZE * TILE
const DOORS := [
	preload("res://art/tiles/door_wooden.png"),
	preload("res://art/tiles/door_steel_shutter.png"),
	preload("res://art/tiles/door_armored_bulkhead.png"),
]
const DAMAGED := preload("res://art/tiles/door_damaged.png")
const BREACHED := preload("res://art/tiles/door_shattered.png")
const TYPE := preload("res://art/InterDisplay-Bold.ttf")

var world: Dictionary = {}
var seat := 0
var can_claim := false
var received_ms := 0
var damage_ms: Array[int] = []
var shot_ms := 0
var shot_room := -1
var transfer_ms := 0

func _ready() -> void:
	custom_minimum_size.y = 310
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://art/map24_43x43_grid.json"))
	rooms_on_grid = data.rooms
	navigation.region = Rect2i(0, 0, GRID_SIZE, GRID_SIZE)
	navigation.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	navigation.update()
	var palettes := ["#131d28", "#394955", "#786452", "#6a9d8d", "#8c493f", "#8b754f"]
	var image := Image.create_empty(int(EXTENT.x), int(EXTENT.y), false, Image.FORMAT_RGB8)
	for y in GRID_SIZE:
		for x in GRID_SIZE:
			var cell := int(data.grid[y][x])
			var tile := Vector2i(x, y)
			var ink := Color(palettes[cell]).darkened(float((x * 7 + y * 13) % 5) * 0.025)
			var rect := Rect2i(tile * int(TILE), Vector2i.ONE * int(TILE))
			image.fill_rect(rect, ink.darkened(0.22))
			image.fill_rect(rect.grow(-1), ink)
			navigation.set_point_solid(tile, cell == 0)
	floor_texture = ImageTexture.create_from_image(image)
	for id in rooms_on_grid.size():
		var tile: Array = rooms_on_grid[id].interior_tiles[0]
		var center := Vector2i((shelter_rect(id).get_center() / TILE).floor())
		points["R%d" % id] = center if not navigation.is_point_solid(center) else Vector2i(int(tile[0]), int(tile[1]))

func point(key: String) -> Vector2:
	return (Vector2(points[key]) + Vector2(0.5, 0.5)) * TILE

func present(snapshot: Dictionary, viewer: int, claiming: bool) -> void:
	if world.is_empty() or world.id != snapshot.id:
		damage_ms.resize(snapshot.rooms.size())
		damage_ms.fill(0)
		shot_ms = 0
		shot_room = -1
		transfer_ms = 0
	else:
		for room in snapshot.rooms:
			var id := int(room.id)
			if room.integrity < world.rooms[id].integrity:
				damage_ms[id] = Time.get_ticks_msec() + 450
		if snapshot.lastTransfer != null and snapshot.lastTransfer != world.lastTransfer:
			if snapshot.tick - snapshot.lastTransfer.tick <= 2:
				transfer_ms = Time.get_ticks_msec() + 650
		if snapshot.hunter != null and world.hunter != null and snapshot.hunter.hp < world.hunter.hp:
			shot_room = JUNCTIONS.find(snapshot.hunter.node)
			shot_ms = Time.get_ticks_msec() + 320
	if world.is_empty() or world.id != snapshot.id or world.tick != snapshot.tick:
		received_ms = Time.get_ticks_msec()
	world = snapshot
	seat = viewer
	can_claim = claiming
	queue_redraw()

func _process(_delta: float) -> void:
	if is_visible_in_tree() and not world.is_empty():
		queue_redraw()

func board_scale() -> float:
	return minf(size.x / EXTENT.x, size.y / EXTENT.y)

func board_origin() -> Vector2:
	return (size - EXTENT * board_scale()) / 2.0

func shelter_rect(id: int) -> Rect2:
	var origin: Array = rooms_on_grid[id].origin_tile
	return Rect2(Vector2(origin[0], origin[1]) * TILE, Vector2(5, 7) * TILE)

func _gui_input(event: InputEvent) -> void:
	if not can_claim or not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT or not event.pressed:
		return
	var local: Vector2 = (event.position - board_origin()) / board_scale()
	for room in world.rooms:
		var id := int(room.id)
		if room.owner == null and shelter_rect(id).has_point(local):
			room_selected.emit(id)
			accept_event()
			return

func label_at(caption: String, center: Vector2, font_size: int, ink: Color) -> void:
	var font := TYPE
	var width := font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string(font, center - Vector2(width / 2, 0), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, ink)

func position_on_edge(from: String, to: String, arrive: float, duration: float) -> Vector2:
	var key := from + ":" + to
	if not routes.has(key):
		routes[key] = navigation.get_id_path(points[from], points[to])
	var path: Array[Vector2i] = routes[key]
	if path.size() < 2:
		return point(to)
	var tick := float(world.tick) + minf(2.0, (Time.get_ticks_msec() - received_ms) / 100.0)
	var progress := clampf(1.0 - (arrive - tick) / duration, 0, 1) * (path.size() - 1)
	var step := mini(floori(progress), path.size() - 2)
	return (Vector2(path[step]).lerp(Vector2(path[step + 1]), progress - step) + Vector2(0.5, 0.5)) * TILE

func _draw() -> void:
	if world.is_empty() or board_scale() <= 0:
		return
	draw_set_transform(board_origin(), 0, Vector2.ONE * board_scale())
	draw_texture_rect(floor_texture, Rect2(Vector2.ZERO, EXTENT), false)
	label_at("ENTRY", point("Entrance") + Vector2(0, 19), 12, TEXT)
	label_at("DESK", point("Desk") + Vector2(0, 24), 12, TEXT)
	var now := Time.get_ticks_msec()
	for room in world.rooms:
		draw_shelter(room, now)
	if transfer_ms > now:
		var event: Dictionary = world.lastTransfer
		var from: Vector2 = point("R%d" % int(event.from))
		var to: Vector2 = point("R%d" % int(event.to))
		draw_dashed_line(from, to, Color("#44c7f5"), 2, 7, true, true)
		var pulse := from.lerp(to, 1.0 - float(transfer_ms - now) / 650.0)
		draw_circle(pulse, 6, Color("#a9f1ff"), true, -1, true)
	for defender in world.defenders:
		if defender.roomId != null and world.rooms[int(defender.roomId)].integrity <= 0:
			continue
		var position: Vector2 = point(defender.node)
		if defender.travel != null:
			position = position_on_edge(defender.travel.route[0], defender.travel.route[1], defender.travel.arrivalTick, 10.0)
		if defender.roomId == null:
			position.x += -6 if int(defender.seat) == 0 else 6
		else:
			position += Vector2(-9, 5)
		var own := int(defender.seat) == seat
		var ink := ME if own else ALLY
		draw_circle(position, 7, ink.darkened(0.45), true, -1, true)
		draw_arc(position, 7, 0, TAU, 20, ink, 1.25, true)
		var sprite := Rect2(position - Vector2(13, 23), Vector2(26, 26))
		if int(defender.seat) == 0 and defender.travel != null:
			var ahead := position_on_edge(defender.travel.route[0], defender.travel.route[1], defender.travel.arrivalTick - 0.5, 10.0)
			var motion := ahead - position
			var row := 0 if motion.y >= 0 else 1
			if absf(motion.x) > absf(motion.y):
				row = 3 if motion.x > 0 else 2
			draw_texture_rect_region(MINA_WALK, sprite, Rect2(Vector2(floori(now / 125.0) % 4, row) * 256, Vector2.ONE * 256))
		else:
			draw_texture_rect(DEFENDER_ART[int(defender.seat)], sprite, false)

	if world.hunter != null and world.hunter.hp > 0:
		draw_hunter(world.hunter, now)

func draw_shelter(room: Dictionary, now: int) -> void:
	var id := int(room.id)
	var rect := shelter_rect(id)
	var center := rect.get_center()
	var occupied: bool = room.owner != null
	var lost: bool = occupied and room.integrity <= 0
	var ink := MUTED
	if occupied:
		ink = ME if int(room.owner) == seat else ALLY
	if lost:
		ink = DANGER
	var flash := clampf((damage_ms[id] - now) / 450.0, 0, 1)
	var light := Color.WHITE if occupied and not lost else Color("#7b8792")
	draw_texture_rect(SHELTER_ART[id], rect, false, light.lerp(DANGER, flash))
	if occupied and not lost:
		draw_texture_rect(SHELTER_LIGHT, rect, false, Color(1.0, 0.77, 0.46, 0.23))
	if occupied or can_claim:
		draw_rect(rect, ink, false, 1.5)
	var caption: String = "%02d  %s" % [id + 1, SHELTER_NAMES[id]]
	label_at(caption, Vector2(center.x, rect.position.y - 5), 13, ink if occupied else TEXT)
	var door_tile: Array = rooms_on_grid[id].door_tile
	var threshold := (Vector2(door_tile[0], door_tile[1]) + Vector2(0.5, 0.5)) * TILE
	var door: Texture2D = DOORS[int(room.shutter) - 1]
	if occupied:
		var ratio := clampf(float(room.integrity) / MAX_HP[int(room.shutter)], 0, 1)
		var bar := Rect2(Vector2(rect.position.x, rect.end.y + 3), Vector2(rect.size.x, 5))
		draw_rect(bar, Color("#0d1a20"))
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * ratio, bar.size.y)), ink)
		if lost:
			door = BREACHED
		elif ratio <= 0.3:
			door = DAMAGED
		if room.turret > 0 and not lost:
			var turret := center + Vector2(16, 8)
			draw_circle(turret, 5, ink)
			draw_line(turret, turret + turret.direction_to(threshold) * 8, ink, 3)
	draw_texture_rect(door, Rect2(threshold - Vector2(6, 6), Vector2(12, 12)), false)

func draw_hunter(hunter: Dictionary, now: int) -> void:
	var position: Vector2 = point(hunter.node)
	if hunter.travel != null:
		position = position_on_edge(hunter.node, hunter.travel.to, hunter.travel.arrivalTick, 15.0)
	if hunter.target != null and world.phase == "defense":
		var target: Vector2 = point("R%d" % int(hunter.target))
		draw_dashed_line(position, target, Color(0.98, 0.28, 0.21, 0.65), 2, 6, true, true)
	var stunned: bool = world.tick < hunter.stunnedUntil
	if stunned:
		var radius := 18.0 + fmod(float(now), 800.0) * 0.034
		draw_arc(position, radius, 0, TAU, 36, Color(0.58, 0.91, 1.0, 0.58), 2, true)
		draw_arc(position, radius * 0.72, 0.3, PI + 0.3, 22, Color("#c4faff"), 1.5, true)
	var glow := 17.0 + sin(float(now) / 110.0) * 3.0
	draw_circle(position, glow, Color(1, 0.27, 0.16, 0.19), true, -1, true)
	var sprite := Rect2(position - Vector2(18, 32), Vector2(36, 36))
	if stunned:
		draw_texture_rect_region(INSPECTOR_ACTIONS, sprite, Rect2(320, 640, 320, 320))
	elif hunter.target != null and hunter.travel == null and damage_ms[int(hunter.target)] > now:
		var frame := clampi(floori((now - damage_ms[int(hunter.target)] + 450) / 150.0) + 1, 1, 3)
		draw_texture_rect_region(INSPECTOR_ACTIONS, sprite, Rect2(frame * 320, 320, 320, 320))
	elif hunter.travel != null and hunter.state == "hunting":
		draw_texture_rect_region(INSPECTOR_ACTIONS, sprite, Rect2((floori(now / 143.0) % 4) * 320, 0, 320, 320))
	else:
		draw_texture_rect(HUNTER_ART, sprite, false)
	if shot_ms > now and shot_room >= 0:
		var muzzle: Vector2 = shelter_rect(shot_room).get_center() + Vector2(16, 8)
		draw_line(muzzle, position, Color("#ffe8a2"), 2, true)
