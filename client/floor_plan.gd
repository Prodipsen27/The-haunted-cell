extends Control

signal tile_tapped(tx: int, ty: int, room_id: int)
signal steer_changed(dx: float, dy: float)
signal sfx_requested(kind: String, volume_db: float)

const TILE := 28.0
const GRID_SIZE := 43
const HUNTER_SEAT := 6
const EXTENT := Vector2.ONE * GRID_SIZE * TILE
const SHELTER_NAMES := ["LAUNDRY", "RADIO", "PUMP", "FIRST AID", "ARCHIVE", "PANTRY"]
const PERK_TAGS := ["STEAM EMP", "RADAR", "+CHARGE", "MEDBAY", "-15% COST", "+SUPPLIES"]
const SEAT_COLORS: Array[Color] = [
	Color("#72e2c3"), Color("#80adff"), Color("#f5c26b"),
	Color("#d79bff"), Color("#7ee081"), Color("#ff9eb5"),
]
const DANGER := Color("#ff6854")
const CYAN := Color("#66e3ff")
const AMBER := Color("#f0b676")
const TEXT := Color("#dce8ec")
const MUTED := Color("#899fab")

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
const TILE_CONCRETE := preload("res://art/tiles/corridor_concrete.png")
const TILE_CRACKED := preload("res://art/tiles/corridor_cracked.png")
const TILE_GRATE := preload("res://art/tiles/corridor_grate.png")
const TILE_WALL := preload("res://art/tiles/wall_straight_bevel.png")
const DOORS := [
	preload("res://art/tiles/door_wooden.png"),
	preload("res://art/tiles/door_steel_shutter.png"),
	preload("res://art/tiles/door_armored_bulkhead.png"),
]
const DAMAGED := preload("res://art/tiles/door_damaged.png")
const BREACHED := preload("res://art/tiles/door_shattered.png")
const TYPE := preload("res://art/InterDisplay-Bold.ttf")

var grid: Array = []
var rooms_on_grid: Array = []
var tile_room_lookup: Dictionary = {}
var entry_tiles: Array[Vector2i] = []

var world: Dictionary = {}
var seat := 0
var armed_item := ""
var tactical_zoom := false

var cam_pos := Vector2(21.5, 34.0) * TILE
var cam_zoom := 1.0
var shake := 0.0

var interp_defenders: Dictionary = {}
var interp_hunter := Vector2(21.5, 1.5)
var hunter_facing := Vector2(0, 1)
var defender_facing: Dictionary = {}

var vis := PackedFloat32Array()
var explored := PackedByteArray()
var last_match_id := ""
var last_event_tick := -1

var tracers: Array[Dictionary] = []
var ripples: Array[Dictionary] = []
var floaters: Array[Dictionary] = []
var damage_ms: Array[int] = []
var transfer_ms := 0

var hover_tile := Vector2i(-1, -1)
var stick_active := false
var stick_touch_id := -1
var stick_center := Vector2.ZERO
var stick_vec := Vector2.ZERO
var last_sent_steer := Vector2.ZERO
var last_steer_ms := 0
var zoom_key_held := false

func _ready() -> void:
	clip_contents = true
	custom_minimum_size.y = 330
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	focus_mode = Control.FOCUS_ALL
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://art/map24_43x43_grid.json"))
	grid = data.grid
	rooms_on_grid = data.rooms
	vis.resize(GRID_SIZE * GRID_SIZE)
	explored.resize(GRID_SIZE * GRID_SIZE)
	for id in rooms_on_grid.size():
		var r: Dictionary = rooms_on_grid[id]
		var door := Vector2i(int(r.door_tile[0]), int(r.door_tile[1]))
		tile_room_lookup[door] = id
		var chosen_entry := Vector2i(int(r.interior_tiles[0][0]), int(r.interior_tiles[0][1]))
		for t in r.interior_tiles:
			var tv := Vector2i(int(t[0]), int(t[1]))
			tile_room_lookup[tv] = id
			if tv.y == door.y and abs(tv.x - door.x) == 1:
				chosen_entry = tv
		entry_tiles.append(chosen_entry)

func toggle_zoom() -> bool:
	tactical_zoom = not tactical_zoom
	queue_redraw()
	return tactical_zoom

func set_armed_item(item_id: String) -> void:
	armed_item = item_id
	queue_redraw()

func present(snapshot: Dictionary, viewer: int) -> void:
	if snapshot.is_empty():
		return
	if last_match_id != String(snapshot.id):
		last_match_id = String(snapshot.id)
		explored.fill(0)
		interp_defenders.clear()
		defender_facing.clear()
		tracers.clear()
		ripples.clear()
		floaters.clear()
		damage_ms.resize(snapshot.rooms.size())
		damage_ms.fill(0)
		last_event_tick = -1
		transfer_ms = 0
		cam_pos = (Vector2(21.5, 2.5) if viewer == HUNTER_SEAT else Vector2(21.5, 38.5)) * TILE
	else:
		for room in snapshot.rooms:
			var id := int(room.id)
			if not world.is_empty() and float(room.integrity) < float(world.rooms[id].integrity):
				damage_ms[id] = Time.get_ticks_msec() + 420
		if snapshot.get("lastTransfer") != null and (world.is_empty() or snapshot.lastTransfer != world.get("lastTransfer")):
			if int(snapshot.tick) - int(snapshot.lastTransfer.tick) <= 3:
				transfer_ms = Time.get_ticks_msec() + 700

	world = snapshot
	seat = viewer
	for d in world.defenders:
		var s := int(d.seat)
		var target := Vector2(float(d.x), float(d.y))
		if not interp_defenders.has(s):
			interp_defenders[s] = target
		defender_facing[s] = Vector2(float(d.fx), float(d.fy))
	if world.get("hunter") != null:
		var h: Dictionary = world.hunter
		if float(h.hp) == float(h.maxHp) and int(world.tick) <= 202:
			interp_hunter = Vector2(float(h.x), float(h.y))
		hunter_facing = Vector2(float(h.fx), float(h.fy))

	_ingest_events()
	_update_visibility()
	queue_redraw()

func _viewer_tile_pos() -> Vector2:
	if seat == HUNTER_SEAT and world.get("hunter") != null:
		return interp_hunter
	if interp_defenders.has(seat) and seat < world.defenders.size() and not bool(world.defenders[seat].eliminated):
		return interp_defenders[seat]
	for d in world.defenders:
		if not bool(d.eliminated) and interp_defenders.has(int(d.seat)):
			return interp_defenders[int(d.seat)]
	if world.get("hunter") != null:
		return interp_hunter
	return Vector2(21.5, 21.5)

func _ingest_events() -> void:
	if not world.has("events"):
		return
	var viewer_pos := _viewer_tile_pos()
	var max_seen := last_event_tick
	for ev in world.events:
		var t := int(ev.tick)
		if t <= last_event_tick:
			continue
		max_seen = maxi(max_seen, t)
		var pos := Vector2(float(ev.x), float(ev.y))
		var dist := viewer_pos.distance_to(pos)
		var vol := clampf(-1.5 - dist * 0.65, -24.0, 1.0)
		match String(ev.kind):
			"shot":
				var to := Vector2(float(ev.get("tx", pos.x)), float(ev.get("ty", pos.y)))
				var sup := bool(ev.get("supercharged", false))
				tracers.append({"from": pos, "to": to, "born": Time.get_ticks_msec(), "super": sup})
				floaters.append({"pos": to + Vector2(randf_range(-0.35, 0.35), -0.4), "text": "-%d%s" % [int(ev.get("value", 4)), "⚡" if sup else ""], "color": CYAN if sup else AMBER, "born": Time.get_ticks_msec()})
				sfx_requested.emit("super_shot" if sup else "shot", vol)
			"slash":
				ripples.append({"pos": pos, "color": DANGER, "max_r": 2.8, "born": Time.get_ticks_msec(), "dur": 550})
				floaters.append({"pos": pos + Vector2(0, -0.4), "text": "-%d" % int(ev.get("value", 8)), "color": DANGER, "born": Time.get_ticks_msec()})
				shake = maxf(shake, clampf(7.5 - dist * 0.35, 1.5, 7.5))
				sfx_requested.emit("slash", vol)
			"body_hit":
				ripples.append({"pos": pos, "color": Color("#ff2e4c"), "max_r": 3.2, "born": Time.get_ticks_msec(), "dur": 600})
				floaters.append({"pos": pos + Vector2(0, -0.6), "text": "-%d HP!" % int(ev.get("value", 38)), "color": Color("#ff4d6a"), "born": Time.get_ticks_msec()})
				shake = maxf(shake, 8.5)
				sfx_requested.emit("slash", vol + 2.0)
			"breach":
				ripples.append({"pos": pos, "color": Color("#ff3b2f"), "max_r": 6.5, "born": Time.get_ticks_msec(), "dur": 950})
				floaters.append({"pos": pos + Vector2(0, -0.7), "text": "BREACHED!", "color": Color("#ff5945"), "born": Time.get_ticks_msec()})
				shake = maxf(shake, 12.0)
				sfx_requested.emit("breach", -1.0)
			"emp":
				ripples.append({"pos": pos, "color": CYAN, "max_r": 4.4, "born": Time.get_ticks_msec(), "dur": 750})
				floaters.append({"pos": pos + Vector2(0, -0.6), "text": "EMP STUN!", "color": CYAN, "born": Time.get_ticks_msec()})
				shake = maxf(shake, 6.0)
				sfx_requested.emit("emp", vol + 2.0)
			"roar":
				ripples.append({"pos": pos, "color": Color("#d94bff"), "max_r": 6.6, "born": Time.get_ticks_msec(), "dur": 820})
				floaters.append({"pos": pos + Vector2(0, -0.8), "text": "JAMMER ROAR!", "color": Color("#eb8cff"), "born": Time.get_ticks_msec()})
				shake = maxf(shake, 9.5)
				sfx_requested.emit("roar", maxf(vol, -6.0))
			"blackout":
				ripples.append({"pos": pos, "color": AMBER, "max_r": 8.0, "born": Time.get_ticks_msec(), "dur": 1000})
				floaters.append({"pos": pos + Vector2(0, -0.7), "text": "BLACKOUT!", "color": AMBER, "born": Time.get_ticks_msec()})
				shake = maxf(shake, 7.0)
				sfx_requested.emit("blackout", -2.0)
			"breaker_fixed":
				ripples.append({"pos": pos, "color": SEAT_COLORS[0], "max_r": 5.5, "born": Time.get_ticks_msec(), "dur": 800})
				floaters.append({"pos": pos + Vector2(0, -0.7), "text": "POWER RESTORED +18S/+10C", "color": SEAT_COLORS[0], "born": Time.get_ticks_msec()})
				sfx_requested.emit("breaker", -1.5)
			"crate":
				floaters.append({"pos": pos + Vector2(0, -0.5), "text": "+22S / +8C", "color": SEAT_COLORS[2], "born": Time.get_ticks_msec()})
				sfx_requested.emit("breaker", vol)
			"evac":
				floaters.append({"pos": pos + Vector2(0, -0.5), "text": "EVACUATING!", "color": AMBER, "born": Time.get_ticks_msec()})
	last_event_tick = max_seen

func _process(delta: float) -> void:
	if world.is_empty():
		return
	var zoom_pressed := Input.is_key_pressed(KEY_TAB) or Input.is_key_pressed(KEY_M)
	if zoom_pressed and not zoom_key_held:
		toggle_zoom()
	zoom_key_held = zoom_pressed

	var key_vec := Vector2.ZERO
	if not (get_viewport().gui_get_focus_owner() is LineEdit):
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
			key_vec.x -= 1.0
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
			key_vec.x += 1.0
		if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
			key_vec.y -= 1.0
		if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
			key_vec.y += 1.0
	var desired := stick_vec if stick_active else (key_vec.normalized() if key_vec.length() > 0.01 else Vector2.ZERO)
	var now := Time.get_ticks_msec()
	if desired.distance_to(last_sent_steer) > 0.08 or (desired.length() > 0.1 and now - last_steer_ms >= 220):
		last_sent_steer = desired
		last_steer_ms = now
		steer_changed.emit(snappedf(desired.x, 0.05), snappedf(desired.y, 0.05))

	var blend := clampf(delta * 13.0, 0.0, 1.0)
	for d in world.defenders:
		var s := int(d.seat)
		var target := Vector2(float(d.x), float(d.y))
		var cur: Vector2 = interp_defenders.get(s, target)
		interp_defenders[s] = target if cur.distance_to(target) > 5.0 else cur.lerp(target, blend)
	if world.get("hunter") != null:
		var ht := Vector2(float(world.hunter.x), float(world.hunter.y))
		interp_hunter = ht if interp_hunter.distance_to(ht) > 6.0 else interp_hunter.lerp(ht, blend)

	var fit_all := minf(size.x / EXTENT.x, size.y / EXTENT.y)
	var follow_scale := minf(size.x / (13.5 * TILE), size.y / (14.5 * TILE))
	var target_zoom := fit_all if tactical_zoom else maxf(fit_all, follow_scale)
	cam_zoom = lerpf(cam_zoom, target_zoom, clampf(delta * 9.0, 0.0, 1.0))
	var focus_world := (EXTENT * 0.5) if tactical_zoom else (_viewer_tile_pos() * TILE)
	cam_pos = cam_pos.lerp(focus_world, clampf(delta * 10.0, 0.0, 1.0))
	shake = maxf(0.0, shake - delta * 24.0)

	_update_visibility()
	queue_redraw()

func _has_los(x0: int, y0: int, x1: int, y1: int) -> bool:
	var dx := absi(x1 - x0)
	var sx := 1 if x0 < x1 else -1
	var dy := -absi(y1 - y0)
	var sy := 1 if y0 < y1 else -1
	var err := dx + dy
	var cx := x0
	var cy := y0
	while true:
		if cx == x1 and cy == y1:
			return true
		if cx != x0 or cy != y0:
			if cx < 0 or cy < 0 or cx >= GRID_SIZE or cy >= GRID_SIZE or int(grid[cy][cx]) == 0:
				return false
		var e2 := 2 * err
		if e2 >= dy:
			err += dy
			cx += sx
		if e2 <= dx:
			err += dx
			cy += sy
	return true

func _reveal_disc(center: Vector2, radius: float, cone_dir: Vector2 = Vector2.ZERO, cone_cos: float = -1.0) -> void:
	var cx := clampi(int(center.x), 0, GRID_SIZE - 1)
	var cy := clampi(int(center.y), 0, GRID_SIZE - 1)
	var r_ceil := ceili(radius)
	for ty in range(maxi(0, cy - r_ceil), mini(GRID_SIZE, cy + r_ceil + 1)):
		for tx in range(maxi(0, cx - r_ceil), mini(GRID_SIZE, cx + r_ceil + 1)):
			var offset := Vector2(tx + 0.5, ty + 0.5) - center
			var dist := offset.length()
			if dist > radius:
				continue
			if cone_cos > -0.9 and dist > 1.2:
				if offset.normalized().dot(cone_dir) < cone_cos:
					continue
			if _has_los(cx, cy, tx, ty):
				var idx := ty * GRID_SIZE + tx
				var strength := clampf(1.15 - (dist / maxf(radius, 0.1)) * 0.55, 0.35, 1.0)
				if strength > vis[idx]:
					vis[idx] = strength
				explored[idx] = 1

func _update_visibility() -> void:
	if world.is_empty() or vis.size() != GRID_SIZE * GRID_SIZE:
		return
	vis.fill(0.0)
	var blackout: bool = world.has("breaker") and int(world.tick) < int(world.breaker.trippedUntil)
	if seat == HUNTER_SEAT:
		if world.get("hunter") != null:
			_reveal_disc(interp_hunter, 8.8)
		else:
			_reveal_disc(Vector2(21.5, 2.5), 9.0)
		for room in world.rooms:
			if room.owner != null and int(room.integrity) > 0:
				var door: Array = rooms_on_grid[int(room.id)].door_tile
				_reveal_disc(Vector2(float(door[0]) + 0.5, float(door[1]) + 0.5), 1.8)
		return

	var has_radio := false
	for room in world.rooms:
		var rid := int(room.id)
		if room.owner != null and int(room.integrity) > 0:
			if int(room.owner) == seat and rid == 1:
				has_radio = true
			for t in rooms_on_grid[rid].interior_tiles:
				var idx := int(t[1]) * GRID_SIZE + int(t[0])
				vis[idx] = 1.0
				explored[idx] = 1
			var door: Array = rooms_on_grid[rid].door_tile
			var dvec := Vector2(float(door[0]) + 0.5, float(door[1]) + 0.5)
			_reveal_disc(dvec, 3.2 if not blackout else 2.2)
			for s in room.get("structures", []):
				if String(s.kind) == "turret":
					_reveal_disc(Vector2(float(s.x) + 0.5, float(s.y) + 0.5), 4.8)

	var viewer := _viewer_tile_pos()
	var bonus := 2.4 if has_radio else 0.0
	var ambient := (3.0 if blackout else 4.8) + bonus
	var beam := (5.4 if blackout else 9.2) + bonus
	var facing: Vector2 = defender_facing.get(seat, Vector2(0, -1))
	if facing.length() < 0.1:
		facing = Vector2(0, -1)
	_reveal_disc(viewer, ambient)
	_reveal_disc(viewer, beam, facing.normalized(), 0.52)

	if world.get("hunter") != null and int(world.tick) < int(world.get("radarUntil", 0)):
		_reveal_disc(interp_hunter, 2.6)

func _camera_origin() -> Vector2:
	var half := size * 0.5
	var scaled_cam := cam_pos * cam_zoom
	var raw := half - scaled_cam
	var min_o := size - EXTENT * cam_zoom
	if EXTENT.x * cam_zoom <= size.x:
		raw.x = (size.x - EXTENT.x * cam_zoom) * 0.5
	else:
		raw.x = clampf(raw.x, min_o.x - 28.0, 28.0)
	if EXTENT.y * cam_zoom <= size.y:
		raw.y = (size.y - EXTENT.y * cam_zoom) * 0.5
	else:
		raw.y = clampf(raw.y, min_o.y - 28.0, 28.0)
	if shake > 0.1:
		raw += Vector2(randf_range(-shake, shake), randf_range(-shake, shake))
	return raw

func _screen_to_tile(screen_pos: Vector2) -> Vector2i:
	var local := (screen_pos - _camera_origin()) / maxf(cam_zoom, 0.01)
	return Vector2i(floori(local.x / TILE), floori(local.y / TILE))

func _stick_zone() -> Rect2:
	return Rect2(8.0, size.y - 104.0, 96.0, 96.0)

func _gui_input(event: InputEvent) -> void:
	if world.is_empty():
		return
	if event is InputEventMouseMotion:
		hover_tile = _screen_to_tile(event.position)
		if stick_active and stick_touch_id == -2:
			_update_stick(event.position)
			accept_event()
		return

	if event is InputEventScreenTouch:
		if event.pressed and not stick_active and _stick_zone().has_point(event.position):
			stick_active = true
			stick_touch_id = event.index
			stick_center = _stick_zone().get_center()
			_update_stick(event.position)
			accept_event()
			return
		elif not event.pressed and stick_active and event.index == stick_touch_id:
			_release_stick()
			accept_event()
			return
		elif event.pressed:
			_handle_tap(event.position)
			accept_event()
			return

	if event is InputEventScreenDrag and stick_active and event.index == stick_touch_id:
		_update_stick(event.position)
		accept_event()
		return

	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			grab_focus()
			if _stick_zone().has_point(event.position):
				stick_active = true
				stick_touch_id = -2
				stick_center = _stick_zone().get_center()
				_update_stick(event.position)
			else:
				_handle_tap(event.position)
			accept_event()
		elif stick_active and stick_touch_id == -2:
			_release_stick()
			accept_event()

func _update_stick(pos: Vector2) -> void:
	var delta := pos - stick_center
	var max_r := 34.0
	if delta.length() > max_r:
		delta = delta.normalized() * max_r
	stick_vec = (delta / max_r) if delta.length() > 5.0 else Vector2.ZERO

func _release_stick() -> void:
	stick_active = false
	stick_touch_id = -1
	stick_vec = Vector2.ZERO
	last_sent_steer = Vector2.ZERO
	steer_changed.emit(0.0, 0.0)

func _handle_tap(screen_pos: Vector2) -> void:
	var tile := _screen_to_tile(screen_pos)
	if tile.x < 0 or tile.y < 0 or tile.x >= GRID_SIZE or tile.y >= GRID_SIZE:
		return
	var room_id: int = int(tile_room_lookup.get(tile, -1))
	tile_tapped.emit(tile.x, tile.y, room_id)

func _label_at(caption: String, center: Vector2, font_size: int, ink: Color) -> void:
	var width := TYPE.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string(TYPE, center - Vector2(width * 0.5, 0), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, ink)

func _shelter_rect(id: int) -> Rect2:
	var origin: Array = rooms_on_grid[id].origin_tile
	return Rect2(Vector2(float(origin[0]), float(origin[1])) * TILE, Vector2(5, 7) * TILE)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#070c10"))
	if world.is_empty() or cam_zoom <= 0.01:
		return
	var now := Time.get_ticks_msec()
	var origin := _camera_origin()
	draw_set_transform(origin, 0.0, Vector2.ONE * cam_zoom)

	var min_t := Vector2i(
		clampi(floori((-origin.x / cam_zoom) / TILE) - 1, 0, GRID_SIZE - 1),
		clampi(floori((-origin.y / cam_zoom) / TILE) - 1, 0, GRID_SIZE - 1),
	)
	var max_t := Vector2i(
		clampi(ceili(((size.x - origin.x) / cam_zoom) / TILE) + 1, 0, GRID_SIZE - 1),
		clampi(ceili(((size.y - origin.y) / cam_zoom) / TILE) + 1, 0, GRID_SIZE - 1),
	)

	for ty in range(min_t.y, max_t.y + 1):
		for tx in range(min_t.x, max_t.x + 1):
			var cell := int(grid[ty][tx])
			var rect := Rect2(Vector2(tx, ty) * TILE, Vector2.ONE * TILE)
			var idx := ty * GRID_SIZE + tx
			var v := vis[idx]
			var seen := explored[idx] == 1
			if cell == 0:
				if v > 0.05 or seen:
					var shade := Color(0.52, 0.62, 0.68) if v > 0.05 else Color(0.18, 0.24, 0.30)
					draw_texture_rect(TILE_WALL, rect, false, shade)
				else:
					draw_rect(rect, Color("#070c10"))
			elif cell == 1 or cell == 4 or cell == 5:
				var tex: Texture2D = TILE_CONCRETE
				var h := (tx * 17 + ty * 31) % 11
				if h == 0:
					tex = TILE_GRATE
				elif h <= 2:
					tex = TILE_CRACKED
				var tint := Color(0.88, 0.94, 0.98) * clampf(v, 0.22 if seen else 0.09, 1.0)
				if cell == 4:
					tint = tint.lerp(Color("#8c3932"), 0.35)
				elif cell == 5:
					tint = tint.lerp(Color("#4c786c"), 0.3)
				draw_texture_rect(tex, rect, false, tint)

	_label_at("HUNTER GATE", Vector2(21.5, 1.85) * TILE, 11, DANGER.lightened(0.15))
	_label_at("SPAWN DESK", Vector2(21.5, 40.35) * TILE, 11, TEXT)

	for room in world.rooms:
		_draw_shelter(room, now)

	_draw_objectives(now)

	if transfer_ms > now and world.get("lastTransfer") != null:
		var ev: Dictionary = world.lastTransfer
		var from_c := _shelter_rect(int(ev.from)).get_center()
		var to_c := _shelter_rect(int(ev.to)).get_center()
		draw_dashed_line(from_c, to_c, CYAN, 2.5, 8.0, true)
		var pulse := from_c.lerp(to_c, 1.0 - float(transfer_ms - now) / 700.0)
		draw_circle(pulse, 7.0, Color("#c7f7ff"))

	_draw_defenders(now)
	_draw_hunter(now)
	_draw_effects(now)

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_draw_overlay_hud(now)

func _draw_shelter(room: Dictionary, now: int) -> void:
	var id := int(room.id)
	var rect := _shelter_rect(id)
	var center := rect.get_center()
	var occupied: bool = room.owner != null
	var owner_seat := int(room.owner) if occupied else -1
	var lost: bool = occupied and int(room.integrity) <= 0
	var own := occupied and owner_seat == seat
	var ink: Color = SEAT_COLORS[owner_seat % SEAT_COLORS.size()] if occupied else MUTED
	if lost:
		ink = DANGER

	var door_arr: Array = rooms_on_grid[id].door_tile
	var door_idx := int(door_arr[1]) * GRID_SIZE + int(door_arr[0])
	var room_lit := own or (seat < HUNTER_SEAT and occupied and not lost) or vis[door_idx] > 0.15

	var flash := clampf(float(damage_ms[id] - now) / 420.0, 0.0, 1.0)
	var base_light := Color.WHITE if (occupied and not lost and room_lit) else (Color("#697682") if room_lit else Color("#2a343d"))
	draw_texture_rect(SHELTER_ART[id], rect, false, base_light.lerp(DANGER, flash))
	if occupied and not lost and room_lit:
		draw_texture_rect(SHELTER_LIGHT, rect, false, Color(1.0, 0.78, 0.48, 0.24))

	if own and not lost and not armed_item.is_empty() and armed_item != "shutter_2" and armed_item != "shutter_3":
		_draw_build_grid(room)

	if room_lit or seat != HUNTER_SEAT:
		for s in room.get("structures", []):
			_draw_structure(room, s, ink, now)

	draw_rect(rect, ink if (occupied or world.phase == "setup") else Color(0.32, 0.4, 0.45, 0.55), false, 2.0 if own else 1.4)
	var title_text := "%02d %s · %s" % [id + 1, SHELTER_NAMES[id], PERK_TAGS[id]]
	_label_at(title_text, Vector2(center.x, rect.position.y - 6.0), 10, ink if occupied else TEXT)

	var threshold := (Vector2(float(door_arr[0]), float(door_arr[1])) + Vector2(0.5, 0.5)) * TILE
	var door_tex: Texture2D = DOORS[clampi(int(room.shutter) - 1, 0, 2)]
	if occupied:
		var max_hp := maxf(1.0, float(room.get("maxIntegrity", 72)))
		var ratio := clampf(float(room.integrity) / max_hp, 0.0, 1.0)
		var bar := Rect2(Vector2(rect.position.x, rect.end.y + 3.0), Vector2(rect.size.x, 6.0))
		draw_rect(bar, Color("#0a1419"))
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * ratio, bar.size.y)), ink)
		if lost:
			door_tex = BREACHED
		elif ratio <= 0.35:
			door_tex = DAMAGED
	draw_texture_rect(door_tex, Rect2(threshold - Vector2(14, 14), Vector2(28, 28)), false)

func _draw_build_grid(room: Dictionary) -> void:
	var id := int(room.id)
	var entry := entry_tiles[id]
	var upgrading := armed_item.ends_with("_2")
	var req_kind := armed_item.split("_")[0]
	var occupied_map: Dictionary = {}
	for s in room.get("structures", []):
		occupied_map[Vector2i(int(s.x), int(s.y))] = s

	for t in rooms_on_grid[id].interior_tiles:
		var tv := Vector2i(int(t[0]), int(t[1]))
		if tv == entry:
			continue
		var r := Rect2(Vector2(tv) * TILE + Vector2(1.5, 1.5), Vector2.ONE * (TILE - 3.0))
		var valid := false
		if upgrading:
			valid = occupied_map.has(tv) and String(occupied_map[tv].kind) == req_kind and int(occupied_map[tv].tier) == 1
		else:
			valid = not occupied_map.has(tv)
		var hovered := tv == hover_tile
		if valid:
			draw_rect(r, Color(0.25, 0.95, 0.72, 0.32 if hovered else 0.13), true)
			draw_rect(r, Color(0.45, 1.0, 0.82, 0.85 if hovered else 0.35), false, 1.2)
			if hovered and req_kind == "turret":
				var range_px := (9.5 if upgrading else 7.5) * TILE
				draw_arc(r.get_center(), range_px, 0, TAU, 48, Color(0.45, 0.95, 1.0, 0.45), 1.5, true)

func _draw_structure(room: Dictionary, s: Dictionary, ink: Color, now: int) -> void:
	var pos := (Vector2(float(s.x), float(s.y)) + Vector2(0.5, 0.5)) * TILE
	var kind := String(s.kind)
	var tier := int(s.tier)
	var jammed := int(world.tick) < int(s.get("jammedUntil", 0))
	match kind:
		"capacitor":
			for other in room.get("structures", []):
				if String(other.kind) == "turret" and absi(int(other.x) - int(s.x)) <= 1 and absi(int(other.y) - int(s.y)) <= 1:
					var tp := (Vector2(float(other.x), float(other.y)) + Vector2(0.5, 0.5)) * TILE
					draw_line(pos, tp, Color(0.4, 0.92, 1.0, 0.55), 2.0, true)
			draw_circle(pos, 9.0, Color("#112936"))
			draw_arc(pos, 9.0, 0, TAU, 20, CYAN, 2.0, true)
			draw_circle(pos, 4.0 + sin(now / 140.0) * 1.2, CYAN)
		"turret":
			var aim_target := interp_hunter * TILE if world.get("hunter") != null else pos + Vector2(TILE, 0)
			var dir := pos.direction_to(aim_target)
			var supercharged := false
			for other in room.get("structures", []):
				if String(other.kind) == "capacitor" and absi(int(other.x) - int(s.x)) <= 1 and absi(int(other.y) - int(s.y)) <= 1:
					supercharged = true
			draw_circle(pos, 10.0, Color("#142026"))
			draw_arc(pos, 10.0, 0, TAU, 20, DANGER if jammed else (CYAN if supercharged else ink), 2.0, true)
			if tier >= 2:
				var perp := Vector2(-dir.y, dir.x) * 3.0
				draw_line(pos + perp, pos + perp + dir * 13.0, CYAN if supercharged else ink.lightened(0.25), 2.6, true)
				draw_line(pos - perp, pos - perp + dir * 13.0, CYAN if supercharged else ink.lightened(0.25), 2.6, true)
			else:
				draw_line(pos, pos + dir * 12.0, CYAN if supercharged else ink, 3.2, true)
			if jammed:
				_label_at("JAM", pos + Vector2(0, -11), 9, DANGER)
		"generator":
			draw_rect(Rect2(pos - Vector2(9, 9), Vector2(18, 18)), Color("#1d261e"))
			draw_rect(Rect2(pos - Vector2(9, 9), Vector2(18, 18)), AMBER, false, 1.8)
			var angle := float(now) / (190.0 if tier >= 2 else 320.0)
			var arm := Vector2.from_angle(angle) * 6.5
			draw_line(pos - arm, pos + arm, AMBER, 2.2, true)
			if tier >= 2:
				var arm2 := Vector2.from_angle(angle + PI * 0.5) * 6.5
				draw_line(pos - arm2, pos + arm2, Color("#ffe29e"), 2.2, true)
		"drone":
			var hover := pos + Vector2(cos(now / 260.0) * 2.5, sin(now / 190.0) * 2.5)
			draw_circle(hover, 7.5, Color("#15302c"))
			draw_arc(hover, 7.5, 0, TAU, 18, Color("#7effb2"), 1.8, true)
			draw_circle(hover, 3.0, Color("#baffd6"))

func _draw_objectives(now: int) -> void:
	if world.has("breaker"):
		var bp := Vector2(float(world.breaker.x), float(world.breaker.y)) * TILE
		var tripped := int(world.tick) < int(world.breaker.trippedUntil)
		var pulse := 13.0 + sin(now / 120.0) * 3.5
		var col: Color = DANGER if tripped else SEAT_COLORS[0]
		draw_rect(Rect2(bp - Vector2(11, 11), Vector2(22, 22)), Color("#171f24"))
		draw_rect(Rect2(bp - Vector2(11, 11), Vector2(22, 22)), col, false, 2.2)
		draw_circle(bp, 4.5, col)
		if tripped:
			draw_arc(bp, pulse + 5.0, 0, TAU, 28, Color(col.r, col.g, col.b, 0.65), 2.0, true)
			_label_at("FIX BREAKER (+18S/+10C)", bp + Vector2(0, -16), 10, AMBER)
		else:
			_label_at("MAIN BREAKER", bp + Vector2(0, -14), 9, MUTED)

	for crate in world.get("crates", []):
		var cp := Vector2(float(crate.x), float(crate.y)) * TILE
		var idx := clampi(int(crate.y), 0, GRID_SIZE - 1) * GRID_SIZE + clampi(int(crate.x), 0, GRID_SIZE - 1)
		if seat != HUNTER_SEAT or vis[idx] > 0.15:
			draw_rect(Rect2(cp - Vector2(8, 8), Vector2(16, 16)), Color("#382b18"))
			draw_rect(Rect2(cp - Vector2(8, 8), Vector2(16, 16)), AMBER, false, 1.8)
			_label_at("+CRATE", cp + Vector2(0, -11), 9, AMBER)

func _draw_defenders(now: int) -> void:
	for d in world.defenders:
		if bool(d.eliminated):
			continue
		var s := int(d.seat)
		var tile_pos: Vector2 = interp_defenders.get(s, Vector2(float(d.x), float(d.y)))
		var tx := clampi(int(tile_pos.x), 0, GRID_SIZE - 1)
		var ty := clampi(int(tile_pos.y), 0, GRID_SIZE - 1)
		if seat == HUNTER_SEAT and vis[ty * GRID_SIZE + tx] <= 0.15:
			continue
		var pos := tile_pos * TILE
		var ink: Color = SEAT_COLORS[s % SEAT_COLORS.size()]
		var own := s == seat
		if own and seat < HUNTER_SEAT:
			var f: Vector2 = defender_facing.get(s, Vector2(0, -1)).normalized()
			var cone_len := (4.8 if (world.has("breaker") and int(world.tick) < int(world.breaker.trippedUntil)) else 7.8) * TILE
			var left := f.rotated(-0.48) * cone_len
			var right := f.rotated(0.48) * cone_len
			draw_colored_polygon(PackedVector2Array([pos, pos + left, pos + right]), Color(0.82, 0.96, 1.0, 0.08))

		draw_circle(pos, 9.5, ink.darkened(0.55))
		draw_arc(pos, 9.5, 0, TAU, 22, Color.WHITE if own else ink, 2.0 if own else 1.4, true)
		var sprite := Rect2(pos - Vector2(16, 26), Vector2(32, 32))
		var moving := Vector2(float(d.vx), float(d.vy)).length() > 0.1 or d.get("goal") != null
		if moving:
			var f: Vector2 = defender_facing.get(s, Vector2(0, 1))
			var row := 0 if f.y >= 0 else 1
			if absf(f.x) > absf(f.y):
				row = 3 if f.x > 0 else 2
			draw_texture_rect_region(MINA_WALK, sprite, Rect2(Vector2(floori(now / 120.0) % 4, row) * 256, Vector2.ONE * 256), ink.lightened(0.45))
		else:
			draw_texture_rect(DEFENDER_ART[s % 2], sprite, false, ink.lightened(0.45))

		_label_at("YOU" if own else "D%d" % (s + 1), pos + Vector2(0, -28), 9, Color.WHITE if own else ink)
		if int(d.hp) < 100:
			var hbar := Rect2(pos - Vector2(12, -13), Vector2(24, 4))
			draw_rect(hbar, Color("#11191d"))
			draw_rect(Rect2(hbar.position, Vector2(hbar.size.x * (float(d.hp) / 100.0), 4)), ink)

func _draw_hunter(now: int) -> void:
	if world.get("hunter") == null or int(world.hunter.hp) <= 0:
		return
	var h: Dictionary = world.hunter
	var hx := clampi(int(interp_hunter.x), 0, GRID_SIZE - 1)
	var hy := clampi(int(interp_hunter.y), 0, GRID_SIZE - 1)
	var radar_on := int(world.tick) < int(world.get("radarUntil", 0))
	var visible_to_viewer := seat == HUNTER_SEAT or radar_on or vis[hy * GRID_SIZE + hx] > 0.16
	var pos := interp_hunter * TILE

	if not visible_to_viewer:
		if _viewer_tile_pos().distance_to(interp_hunter) <= 10.5:
			var pulse_r := 10.0 + fmod(float(now), 700.0) * 0.045
			draw_arc(pos, pulse_r, 0, TAU, 24, Color(1.0, 0.32, 0.24, 0.32), 1.6, true)
		return

	if h.get("target") != null and world.phase == "defense" and seat == HUNTER_SEAT:
		var target_c := _shelter_rect(int(h.target)).get_center()
		draw_dashed_line(pos, target_c, Color(0.98, 0.28, 0.21, 0.65), 2.0, 7.0, true)

	var stunned := int(world.tick) < int(h.stunnedUntil)
	var lunging := int(world.tick) < int(h.get("lungeUntil", 0))
	if lunging:
		draw_circle(pos - hunter_facing * 14.0, 14.0, Color(1.0, 0.25, 0.2, 0.24))
	if stunned:
		var sr := 22.0 + fmod(float(now), 700.0) * 0.03
		draw_arc(pos, sr, 0, TAU, 32, CYAN, 2.2, true)
	var glow := 20.0 + sin(float(now) / 115.0) * 3.5
	draw_circle(pos, glow, Color(1.0, 0.24, 0.16, 0.22))

	var sprite := Rect2(pos - Vector2(22, 36), Vector2(44, 44))
	if stunned:
		draw_texture_rect_region(INSPECTOR_ACTIONS, sprite, Rect2(320, 640, 320, 320))
	elif int(world.tick) < int(h.get("attackReadyTick", 0)):
		var frame := clampi((int(h.attackReadyTick) - int(world.tick)) % 3 + 1, 1, 3)
		draw_texture_rect_region(INSPECTOR_ACTIONS, sprite, Rect2(frame * 320, 320, 320, 320))
	else:
		draw_texture_rect_region(INSPECTOR_ACTIONS, sprite, Rect2((floori(now / 135.0) % 4) * 320, 0, 320, 320))

	var hbar := Rect2(pos - Vector2(20, 42), Vector2(40, 5))
	draw_rect(hbar, Color("#1a0d0d"))
	draw_rect(Rect2(hbar.position, Vector2(hbar.size.x * clampf(float(h.hp) / maxf(1.0, float(h.maxHp)), 0.0, 1.0), 5)), DANGER)
	_label_at("LV%d HUNTER" % int(h.get("level", 1)), pos - Vector2(0, 45), 10, AMBER if radar_on else DANGER)

func _draw_effects(now: int) -> void:
	for i in range(tracers.size() - 1, -1, -1):
		var tr := tracers[i]
		var age := float(now - int(tr.born)) / 150.0
		if age >= 1.0:
			tracers.remove_at(i)
			continue
		var a := Vector2(tr.from) * TILE
		var b := Vector2(tr.to) * TILE
		var head := a.lerp(b, clampf(age * 1.4, 0.0, 1.0))
		var tail := a.lerp(b, clampf(age * 1.4 - 0.45, 0.0, 1.0))
		var col := CYAN if bool(tr.super) else Color("#ffe89c")
		draw_line(tail, head, col, 3.2 if bool(tr.super) else 2.2, true)
		draw_circle(head, 3.5, Color.WHITE)

	for i in range(ripples.size() - 1, -1, -1):
		var rp := ripples[i]
		var age := float(now - int(rp.born)) / float(rp.dur)
		if age >= 1.0:
			ripples.remove_at(i)
			continue
		var c: Color = rp.color
		c.a = (1.0 - age) * 0.8
		draw_arc(Vector2(rp.pos) * TILE, age * float(rp.max_r) * TILE, 0, TAU, 36, c, 2.4, true)

	for i in range(floaters.size() - 1, -1, -1):
		var fl := floaters[i]
		var age := float(now - int(fl.born)) / 850.0
		if age >= 1.0:
			floaters.remove_at(i)
			continue
		var c: Color = fl.color
		c.a = 1.0 - age
		var p := Vector2(fl.pos) * TILE + Vector2(0, -age * 22.0)
		_label_at(String(fl.text), p, 11, c)

func _draw_overlay_hud(_now: int) -> void:
	if world.has("breaker") and int(world.tick) < int(world.breaker.trippedUntil) and seat != HUNTER_SEAT:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.03, 0.06, 0.24))

	if world.phase != "defense_complete":
		var zone := _stick_zone()
		var center := zone.get_center()
		draw_circle(center, 38.0, Color(0.07, 0.11, 0.13, 0.58))
		draw_arc(center, 38.0, 0, TAU, 32, Color(0.55, 0.72, 0.68, 0.45), 1.6, true)
		var knob := center + stick_vec * 26.0
		draw_circle(knob, 15.0, Color(0.45, 0.88, 0.76, 0.78 if stick_active else 0.42))
		_label_at("MOVE", center + Vector2(0, 50), 9, Color(0.75, 0.84, 0.82, 0.65))

	if not armed_item.is_empty():
		var banner := Rect2(8, 8, size.x - 16, 26)
		draw_rect(banner, Color(0.08, 0.18, 0.16, 0.88))
		draw_rect(banner, SEAT_COLORS[0], false, 1.4)
		_label_at("TAP AN INTERIOR TILE TO PLACE: %s" % armed_item.to_upper().replace("_", " "), banner.get_center() + Vector2(0, 4), 11, SEAT_COLORS[0])
