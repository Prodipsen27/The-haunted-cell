extends MarginContainer

const VERSION := "annex-10"
const HUNTER_SEAT := 6
const SEAT_COUNT := 7
const Presentation := preload("res://presentation.gd")

const SHELTER_NAMES := ["01 LAUNDRY", "02 RADIO", "03 PUMP", "04 FIRST AID", "05 ARCHIVE", "06 PANTRY"]
const PERK_INFO := [
	"Steam Vents · EMP costs 4C & slows Hunter",
	"Radar Array · +Sight & reveals Hunter attacks",
	"Hydro Turbine · +1 bonus Charge/sec",
	"Med-Station · Repair +24 HP & heals crew",
	"Blueprints · 15% Supply discount on builds",
	"Supply Cache · +14 start Supplies & +1S/sec",
]
const SPATIAL_ITEMS := [
	["turret_1", "Sentry Mk1", true],
	["turret_2", "Upgrade Mk2", true],
	["generator_1", "Aux Gen", true],
	["capacitor_1", "Capacitor", true],
	["drone_1", "Repair Drone", true],
	["generator_2", "Upgrade Gen", true],
	["shutter_2", "Shutter Mk2", false],
	["shutter_3", "Shutter Mk3", false],
]
const HUNTER_XP_CAPS := [0, 80, 180, 300, 300]

var backdrop := Presentation.new()
var preview_url := OS.get_environment("NIGHT_SHIFT_PREVIEW_URL")
var socket := WebSocketPeer.new()
var connecting := false
var sent_join := false
var connection_kind := "create"
var requested_role := "either"
var asking_history := false
var guest_key := ""
var profile := ConfigFile.new()
const PROFILE_PATH := "user://night-shift.cfg"

var seat := -1
var sequence := 1
var match_id := ""
var pending := false
var ready_state := false
var room_code := ""
var resume_token := ""
var reconnect_until := 0
var retry_at := 0
var last_message_at := 0
var armed_item := ""

var layout := VBoxContainer.new()
var header_row := HBoxContainer.new()
var title := Label.new()
var cam_button: Button
var menu_space := Control.new()
var address := LineEdit.new()
var code := LineEdit.new()
var status := Label.new()

var entry := VBoxContainer.new()
var history_panel := VBoxContainer.new()
var history_text := Label.new()

var lobby := VBoxContainer.new()
var roster_label := Label.new()
var role_row := HBoxContainer.new()
var ready_button: Button
var start_button: Button
var start_now_button: Button

var board := VBoxContainer.new()
var metrics := HBoxContainer.new()
var metric_captions: Dictionary = {}
var numbers: Dictionary = {}
var board_status := Label.new()
var floor_plan := preload("res://floor_plan.gd").new()
var threat := Label.new()

var defender_tray := VBoxContainer.new()
var build_grid := GridContainer.new()
var build_buttons: Dictionary = {}
var utility_grid := GridContainer.new()
var repair_button: Button
var emp_button: Button
var unlatch_button: Button
var evac_button: Button
var transfer_button: Button
var transfer_popup := PopupPanel.new()
var transfer_list := VBoxContainer.new()

var hunter_tray := HBoxContainer.new()
var skill_buttons: Dictionary = {}

var end_row := HBoxContainer.new()
var rematch_button: Button
var return_button: Button

var current_room: Dictionary = {}
var last_match: Dictionary = {}
var last_roster: Dictionary = {}

func _ready() -> void:
	theme = Presentation.make_theme()
	var background_layer := CanvasLayer.new()
	background_layer.layer = -1
	add_child(background_layer)
	background_layer.add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	if preview_url.is_empty():
		profile.load(PROFILE_PATH)
	guest_key = String(profile.get_value("guest", "key", ""))
	if guest_key.length() != 64:
		guest_key = Crypto.new().generate_random_bytes(32).hex_encode()
		profile.set_value("guest", "key", guest_key)
		if preview_url.is_empty():
			profile.save(PROFILE_PATH)

	add_child(layout)
	layout.add_theme_constant_override("separation", 6)
	layout.add_child(menu_space)

	header_row.add_theme_constant_override("separation", 8)
	layout.add_child(header_row)
	title.text = "NIGHT\nSHIFT"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_override("font", Presentation.HEADLINE)
	title.add_theme_font_size_override("font_size", 58)
	title.add_theme_constant_override("line_spacing", -14)
	header_row.add_child(title)
	cam_button = make_button(header_row, "Cam: Follow", func():
		var overview := floor_plan.toggle_zoom()
		cam_button.text = "Cam: Map" if overview else "Cam: Follow"
	, 34)
	cam_button.custom_minimum_size.x = 104
	cam_button.hide()

	layout.add_child(status)
	status.add_theme_color_override("font_color", Presentation.STEEL)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.text = "1v6 Asymmetric Shelter Survival · Host, join, or play solo."

	_build_entry_menu()
	_build_history_panel()
	_build_lobby_panel()
	_build_match_board()
	update_chrome()

func _build_entry_menu() -> void:
	layout.add_child(entry)
	entry.add_theme_constant_override("separation", 10)
	address.text = String(profile.get_value("connection", "address", "ws://127.0.0.1:8080"))
	address.placeholder_text = "Server address (ws://...)"
	address.custom_minimum_size.y = 44
	entry.add_child(address)
	code.placeholder_text = "Six-digit room code"
	code.max_length = 6
	code.custom_minimum_size.y = 44
	entry.add_child(code)

	var menu_actions := HBoxContainer.new()
	menu_actions.add_theme_constant_override("separation", 8)
	entry.add_child(menu_actions)
	Presentation.primary(make_button(menu_actions, "Host 1v6 Match", connect_to_server.bind("create", "either")))
	make_button(menu_actions, "Join Match", connect_to_server.bind("join", "either"))

	var solo_row := HBoxContainer.new()
	solo_row.add_theme_constant_override("separation", 8)
	entry.add_child(solo_row)
	make_button(solo_row, "Solo Defender", connect_to_server.bind("solo", "child"))
	Presentation.danger(make_button(solo_row, "Solo Hunter", connect_to_server.bind("solo", "hunter")))

	make_button(entry, "Match History", request_history, 42)

	if not preview_url.is_empty():
		address.text = preview_url
		status.text = "Local preview ready · Choose Defender or Hunter against 6 AI."
		for child in entry.get_children():
			child.hide()
		var preview_row := HBoxContainer.new()
		preview_row.add_theme_constant_override("separation", 8)
		entry.add_child(preview_row)
		Presentation.primary(make_button(preview_row, "Play as Defender", func():
			address.text = preview_url
			connect_to_server("solo", "child")
		))
		Presentation.danger(make_button(preview_row, "Play as Hunter", func():
			address.text = preview_url
			connect_to_server("solo", "hunter")
		))

func _build_history_panel() -> void:
	layout.add_child(history_panel)
	history_panel.add_theme_constant_override("separation", 8)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = 360
	history_panel.add_child(scroll)
	history_text.add_theme_constant_override("line_spacing", 6)
	scroll.add_child(history_text)
	make_button(history_panel, "Back to main menu", func():
		history_panel.hide()
		entry.show()
		update_chrome()
		status.text = "1v6 Asymmetric Shelter Survival · Host, join, or play solo."
	)
	history_panel.hide()

func _build_lobby_panel() -> void:
	layout.add_child(lobby)
	lobby.add_theme_constant_override("separation", 8)
	roster_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lobby.add_child(roster_label)

	role_row.add_theme_constant_override("separation", 6)
	lobby.add_child(role_row)
	make_button(role_row, "Play Defender", func(): send({"type": "role", "role": "child"}), 40)
	make_button(role_row, "Play Hunter", func(): send({"type": "role", "role": "hunter"}), 40)
	make_button(role_row, "Either Role", func(): send({"type": "role", "role": "either"}), 40)

	ready_button = make_button(lobby, "Ready", func(): send({"type": "ready", "value": not ready_state}), 46)
	Presentation.primary(ready_button)

	var host_row := HBoxContainer.new()
	host_row.add_theme_constant_override("separation", 8)
	lobby.add_child(host_row)
	start_now_button = make_button(host_row, "Start Now (Fill Bots)", func(): send({"type": "start", "immediate": true}), 44)
	start_button = make_button(host_row, "Start 2m Countdown", func(): send({"type": "start"}), 44)
	make_button(lobby, "Leave Lobby", _leave_to_menu, 40)
	lobby.hide()

func _build_match_board() -> void:
	layout.add_child(board)
	board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board.add_theme_constant_override("separation", 4)

	metrics.add_theme_constant_override("separation", 4)
	board.add_child(metrics)
	for key in ["A", "B", "C", "D"]:
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", Presentation.panel(Color("#192523"), Color("#3c5047"), 6))
		metrics.add_child(card)
		var stack := VBoxContainer.new()
		stack.add_theme_constant_override("separation", -1)
		card.add_child(stack)
		var cap := Label.new()
		cap.add_theme_font_size_override("font_size", 9)
		cap.add_theme_color_override("font_color", Presentation.STEEL)
		stack.add_child(cap)
		metric_captions[key] = cap
		var num := Label.new()
		num.add_theme_font_override("font", Presentation.HEADLINE)
		num.add_theme_font_size_override("font_size", 18)
		stack.add_child(num)
		numbers[key] = num

	board_status.add_theme_font_override("font", Presentation.HEADLINE)
	board_status.add_theme_font_size_override("font_size", 13)
	board_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	board.add_child(board_status)

	board.add_child(floor_plan)
	floor_plan.tile_tapped.connect(_on_tile_tapped)
	floor_plan.steer_changed.connect(_on_steer_changed)
	floor_plan.sfx_requested.connect(backdrop.sfx)

	threat.add_theme_font_size_override("font_size", 11)
	threat.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	board.add_child(threat)

	defender_tray.add_theme_constant_override("separation", 4)
	board.add_child(defender_tray)
	build_grid.columns = 4
	build_grid.add_theme_constant_override("h_separation", 4)
	build_grid.add_theme_constant_override("v_separation", 4)
	defender_tray.add_child(build_grid)
	for entry_def in SPATIAL_ITEMS:
		var id: String = entry_def[0]
		var label: String = entry_def[1]
		var spatial: bool = entry_def[2]
		var btn := make_button(build_grid, label, _on_build_button.bind(id, spatial), 38)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.add_theme_font_size_override("font_size", 11)
		build_buttons[id] = btn

	utility_grid.columns = 5
	utility_grid.add_theme_constant_override("h_separation", 4)
	defender_tray.add_child(utility_grid)
	repair_button = make_button(utility_grid, "Repair", func(): send_action({"type": "repair"}), 38)
	emp_button = make_button(utility_grid, "EMP", func(): send_action({"type": "emp"}), 38)
	Presentation.primary(emp_button)
	unlatch_button = make_button(utility_grid, "Unlatch", func(): send_action({"type": "unlatch", "evacuate": false}), 38)
	evac_button = make_button(utility_grid, "Evac!", func(): send_action({"type": "unlatch", "evacuate": true}), 38)
	Presentation.danger(evac_button)
	transfer_button = make_button(utility_grid, "Send 5C", _open_transfer_picker, 38)
	for b in [repair_button, emp_button, unlatch_button, evac_button, transfer_button]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 11)

	transfer_popup.add_theme_stylebox_override("panel", Presentation.panel(Color("#162120"), Presentation.CYAN, 8))
	transfer_list.add_theme_constant_override("separation", 6)
	transfer_popup.add_child(transfer_list)
	add_child(transfer_popup)

	hunter_tray.add_theme_constant_override("separation", 6)
	board.add_child(hunter_tray)
	for sk in [["lunge", "Lunge (Lv1)"], ["roar", "Jam Roar (Lv2)"], ["blackout", "Blackout (Lv3)"]]:
		var btn := make_button(hunter_tray, sk[1], func(): send_action({"type": "skill", "skill": sk[0]}), 44)
		btn.add_theme_font_size_override("font_size", 12)
		if sk[0] == "lunge":
			Presentation.primary(btn)
		else:
			Presentation.danger(btn)
		skill_buttons[sk[0]] = btn
	hunter_tray.hide()

	end_row.add_theme_constant_override("separation", 8)
	board.add_child(end_row)
	rematch_button = make_button(end_row, "Play Again", func():
		rematch_button.disabled = true
		send({"type": "rematch", "matchId": match_id})
	, 42)
	Presentation.primary(rematch_button)
	return_button = make_button(end_row, "Main Menu", _leave_to_menu, 42)
	end_row.hide()
	defender_tray.hide()
	board.hide()

func make_button(parent: Control, caption: String, action: Callable, min_h: int = 46) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size.y = min_h
	if parent is HBoxContainer:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(action)
	parent.add_child(button)
	return button

func update_chrome() -> void:
	var menu := entry.visible
	var in_board := board.visible
	var pad := 10 if in_board else 22
	for side in ["margin_left", "margin_top", "margin_right", "margin_bottom"]:
		add_theme_constant_override(side, pad)
	backdrop.show_menu_art(menu)
	menu_space.visible = menu
	menu_space.custom_minimum_size.y = 110.0 if preview_url.is_empty() else 145.0
	title.text = "NIGHT\nSHIFT" if menu else "NIGHT SHIFT"
	title.add_theme_font_size_override("font_size", 58 if menu else 20)
	title.add_theme_constant_override("line_spacing", -14 if menu else 0)
	cam_button.visible = in_board
	status.visible = not in_board or reconnect_until > 0

func _leave_to_menu() -> void:
	if socket.get_ready_state() == WebSocketPeer.STATE_OPEN:
		send({"type": "leave"})
	socket.close()
	socket = WebSocketPeer.new()
	connecting = false
	sent_join = false
	resume_token = ""
	reconnect_until = 0
	seat = -1
	_set_armed_item("")
	status.text = "1v6 Asymmetric Shelter Survival · Host, join, or play solo." if preview_url.is_empty() else "Local preview ready · Choose Defender or Hunter against 6 AI."
	show_main_menu()

func connect_to_server(kind: String, role: String = "either") -> void:
	if connecting:
		return
	if kind == "join" and (code.text.length() != 6 or not code.text.is_valid_int()):
		status.text = "Enter the six-digit room code."
		return
	connection_kind = kind
	requested_role = role
	asking_history = false
	resume_token = ""
	reconnect_until = 0
	seat = -1
	sequence = 1
	match_id = ""
	pending = false
	_set_armed_item("")
	open_socket()
	status.text = "Connecting…" if connecting else "Check the server address."

func request_history() -> void:
	if connecting:
		return
	asking_history = true
	open_socket()
	status.text = "Loading match history…" if connecting else "Check the server address."

func open_socket() -> void:
	socket = WebSocketPeer.new()
	sent_join = false
	last_message_at = Time.get_ticks_msec()
	connecting = socket.connect_to_url(address.text.strip_edges()) == OK

func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	if reconnect_until > 0 and now >= reconnect_until:
		resume_failed()
		return
	if not connecting:
		if reconnect_until > 0 and now >= retry_at:
			retry_at = now + 1000
			open_socket()
		return
	socket.poll()
	match socket.get_ready_state():
		WebSocketPeer.STATE_OPEN:
			if not sent_join:
				sent_join = true
				if reconnect_until > 0:
					send({"type": "resume", "version": VERSION, "code": room_code, "token": resume_token})
				else:
					var operation := "history" if asking_history else connection_kind
					send({"type": operation, "version": VERSION, "code": code.text, "role": requested_role, "guestKey": guest_key})
			while socket.get_available_packet_count() > 0:
				var message: Variant = JSON.parse_string(socket.get_packet().get_string_from_utf8())
				if message is Dictionary:
					last_message_at = now
					handle(message)
		WebSocketPeer.STATE_CLOSED:
			if socket.get_close_code() == 4001:
				resume_failed()
			else:
				connection_lost(now)
	if connecting and now - last_message_at >= 7500:
		connection_lost(now)

func connection_lost(now: int) -> void:
	socket = WebSocketPeer.new()
	connecting = false
	if not resume_token.is_empty() and not match_id.is_empty():
		if reconnect_until == 0:
			reconnect_until = now + 60000
		retry_at = now + 650
		pending = false
		status.text = "Connection lost. Reconnecting…"
		update_chrome()
		if not last_match.is_empty():
			render_match(last_match)
		return
	if seat >= 0 or not sent_join:
		status.text = "Disconnected. Host or join again."
	show_main_menu()

func resume_failed() -> void:
	connecting = false
	socket = WebSocketPeer.new()
	reconnect_until = 0
	status.text = "Seat reservation expired. Start or join a new match."
	show_main_menu()

func show_main_menu() -> void:
	transfer_popup.hide()
	seat = -1
	resume_token = ""
	match_id = ""
	_set_armed_item("")
	lobby.hide()
	board.hide()
	entry.show()
	update_chrome()

func send(payload: Dictionary) -> void:
	if socket.get_ready_state() == WebSocketPeer.STATE_OPEN:
		socket.send_text(JSON.stringify(payload))

func _set_armed_item(item_id: String) -> void:
	armed_item = item_id
	floor_plan.set_armed_item(item_id)

func _on_steer_changed(dx: float, dy: float) -> void:
	if match_id.is_empty() or reconnect_until > 0:
		return
	send({"type": "steer", "matchId": match_id, "dx": dx, "dy": dy})

func _on_build_button(item_id: String, spatial: bool) -> void:
	if current_room.is_empty():
		return
	if not spatial:
		_set_armed_item("")
		send_action({"type": "build", "itemId": item_id, "revision": current_room.revision})
		backdrop.sfx("build")
		return
	if armed_item == item_id:
		_set_armed_item("")
		send_action({"type": "build", "itemId": item_id, "revision": current_room.revision})
		backdrop.sfx("build")
	else:
		_set_armed_item(item_id)

func _on_tile_tapped(tx: int, ty: int, room_id: int) -> void:
	if last_match.is_empty() or last_match.phase == "defense_complete" or reconnect_until > 0:
		return
	if seat == HUNTER_SEAT:
		if last_match.phase != "defense":
			return
		if room_id >= 0 and int(last_match.rooms[room_id].integrity) > 0:
			send_action({"type": "hunt", "roomId": room_id})
		else:
			send_action({"type": "move", "x": float(tx) + 0.5, "y": float(ty) + 0.5})
		return

	var defender: Dictionary = last_match.defenders[seat]
	if bool(defender.eliminated):
		return

	if not armed_item.is_empty() and defender.roomId != null and room_id == int(defender.roomId):
		var chosen := armed_item
		_set_armed_item("")
		send_action({"type": "build", "itemId": chosen, "revision": current_room.revision, "tileX": tx, "tileY": ty})
		backdrop.sfx("build")
		return

	var homeless: bool = defender.roomId == null or int(last_match.rooms[int(defender.roomId)].integrity) <= 0
	if room_id >= 0 and last_match.rooms[room_id].owner == null and int(last_match.rooms[room_id].revision) == 0 and homeless:
		send_action({"type": "claim", "roomId": room_id})
		return

	if last_match.phase == "defense" and defender.roomId != null and room_id == int(defender.roomId):
		for s in current_room.get("structures", []):
			if int(s.x) == tx and int(s.y) == ty and int(s.tier) == 1:
				var upg := "turret_2" if String(s.kind) == "turret" else ("generator_2" if String(s.kind) == "generator" else "")
				if not upg.is_empty():
					send_action({"type": "build", "itemId": upg, "revision": current_room.revision, "tileX": tx, "tileY": ty})
					backdrop.sfx("build")
					return

	send_action({"type": "move", "x": float(tx) + 0.5, "y": float(ty) + 0.5})

func _open_transfer_picker() -> void:
	if last_match.is_empty():
		return
	for c in transfer_list.get_children():
		c.queue_free()
	var heading := Label.new()
	heading.text = "Send 5 Charge to Teammate:"
	heading.add_theme_font_override("font", Presentation.HEADLINE)
	transfer_list.add_child(heading)
	var count := 0
	for d in last_match.defenders:
		var s := int(d.seat)
		if s == seat or bool(d.eliminated) or d.roomId == null:
			continue
		var r: Dictionary = last_match.rooms[int(d.roomId)]
		if int(r.integrity) <= 0:
			continue
		count += 1
		var cap := int(r.get("chargeCap", 40))
		var btn := make_button(transfer_list, "D%d · %s (%d/%dC · %d HP)" % [
			s + 1, SHELTER_NAMES[int(r.id)], int(r.charge), cap, int(r.integrity)
		], func():
			transfer_popup.hide()
			send_action({"type": "transfer", "recipient": s})
		, 38)
		btn.disabled = int(r.charge) > cap - 5
	if count == 0:
		var none := Label.new()
		none.text = "No active teammates available."
		transfer_list.add_child(none)
	make_button(transfer_list, "Cancel", func(): transfer_popup.hide(), 34)
	transfer_popup.popup_centered(Vector2i(290, 0))

func send_action(payload: Dictionary) -> void:
	if pending or reconnect_until > 0 or match_id.is_empty():
		return
	pending = true
	payload.matchId = match_id
	payload.seq = sequence
	send(payload)
	if not last_match.is_empty():
		render_match(last_match)

func handle(message: Dictionary) -> void:
	match String(message.get("type", "")):
		"heartbeat":
			return
		"history":
			asking_history = false
			connecting = false
			socket.close()
			save_address()
			entry.hide()
			history_panel.show()
			update_chrome()
			status.text = "Recent matches"
			var lines: PackedStringArray = []
			for round_data in message.rounds:
				var date := Time.get_datetime_string_from_unix_time(int(round_data.finished_at) / 1000, true)
				var duration := "" if round_data.final_tick == null else " · %ds" % (int(round_data.final_tick) / 10)
				lines.append("%s%s\n%s UTC" % [result_name(round_data.outcome), duration, date])
			history_text.text = "\n\n".join(lines) if not lines.is_empty() else "No rounds recorded on this server yet."
		"joined":
			save_address()
			seat = int(message.seat)
			room_code = String(message.code)
			resume_token = String(message.token)
			entry.hide()
			lobby.show()
			update_chrome()
		"seat":
			seat = int(message.seat)
			ready_state = false
			if not last_roster.is_empty():
				_render_roster(last_roster)
		"resumed":
			reconnect_until = 0
			seat = int(message.seat)
			sequence = int(message.nextSeq)
			pending = false
			status.text = "Reconnected."
			render_match(message.match)
		"roster":
			last_roster = message
			if bool(message.inMatch):
				if not last_match.is_empty():
					render_match(last_match)
				return
			match_id = ""
			last_match = {}
			pending = false
			sequence = 1
			_set_armed_item("")
			board.hide()
			lobby.show()
			update_chrome()
			_render_roster(message)
		"state":
			render_match(message.match)
		"receipt":
			pending = false
			sequence = int(message.seq) + 1
			if message.result != "ACCEPTED":
				board_status.text = String(message.result).replace("_", " ").capitalize()
			if not last_match.is_empty():
				render_match(last_match)
		"error":
			status.text = String(message.reason).replace("_", " ").capitalize()
			pending = false
			if reconnect_until > 0:
				resume_failed()
			elif seat < 0:
				socket.close()
			elif not last_match.is_empty():
				render_match(last_match)

func _render_roster(msg: Dictionary) -> void:
	ready_state = bool(msg.ready[seat]) if seat >= 0 and seat < msg.ready.size() else false
	var timer_txt := ""
	if msg.get("remainingMs") != null:
		var sec := ceili(float(msg.remainingMs) / 1000.0)
		timer_txt = " · Auto-start in %d:%02d" % [sec / 60, sec % 60]
	status.text = "Room Code: %s%s" % [String(msg.code), timer_txt]

	var lines: PackedStringArray = []
	for i in SEAT_COUNT:
		var role_title := "HUNTER" if i == HUNTER_SEAT else "Defender %d" % (i + 1)
		var tag := "Bot fill"
		if bool(msg.occupied[i]):
			tag = "Ready" if bool(msg.ready[i]) else "Joined"
			if not bool(msg.connected[i]):
				tag = "Disconnected"
		if i == seat:
			tag = "YOU · " + tag
		lines.append("%s — %s" % [role_title, tag])
	roster_label.text = "\n".join(lines)
	ready_button.text = "Cancel Ready" if ready_state else "Ready Up"
	var is_host := int(msg.host) == seat
	start_button.visible = is_host
	start_now_button.visible = is_host
	var any_ready := false
	for r in msg.ready:
		if bool(r):
			any_ready = true
	start_now_button.disabled = not any_ready
	start_button.disabled = msg.get("remainingMs") != null

func save_address() -> void:
	if not preview_url.is_empty():
		return
	profile.set_value("connection", "address", address.text.strip_edges())
	profile.save(PROFILE_PATH)

func result_name(outcome: Variant) -> String:
	return {
		"hunter_defeated": "VICTORY · Hunter Defeated",
		"defenders_lost": "DEFEAT · All Defenders Eliminated",
		"extracted": "VICTORY · Extraction Complete",
		"interrupted": "Interrupted · Server Restarted",
	}.get(outcome, "")

func render_match(state: Dictionary) -> void:
	if not match_id.is_empty() and match_id != state.id:
		sequence = 1
		pending = false
		_set_armed_item("")
	last_match = state
	match_id = String(state.id)
	entry.hide()
	lobby.hide()
	board.show()
	update_chrome()

	floor_plan.present(state, seat)
	var ended := String(state.phase) == "defense_complete"
	end_row.visible = ended and reconnect_until == 0
	rematch_button.disabled = not end_row.visible
	if ended:
		transfer_popup.hide()
		_set_armed_item("")

	if seat == HUNTER_SEAT:
		_render_hunter_hud(state)
	else:
		_render_defender_hud(state)

func _render_hunter_hud(state: Dictionary) -> void:
	defender_tray.hide()
	var setup := String(state.phase) == "setup"
	var playing := String(state.phase) == "defense"
	hunter_tray.visible = playing and reconnect_until == 0

	var secs := maxi(0, ceili(((200.0 if setup else 3200.0) - float(state.tick)) / 10.0))
	var alive := 0
	for d in state.defenders:
		if not bool(d.eliminated):
			alive += 1

	metric_captions["A"].text = "TIME"
	numbers["A"].text = "%d:%02d" % [secs / 60, secs % 60]
	metric_captions["D"].text = "PREY ALIVE"
	numbers["D"].text = "%d / %d" % [alive, state.defenders.size()]

	if setup or state.get("hunter") == null:
		metric_captions["B"].text = "STATUS"
		numbers["B"].text = "LOCKED"
		metric_captions["C"].text = "LEVEL"
		numbers["C"].text = "LV 1"
		board_status.text = "Containment opens in %ds · Defenders are claiming shelters." % secs
		threat.text = "Steer with WASD / Stick or tap occupied shelters to hunt."
		return

	var h: Dictionary = state.hunter
	var lv := int(h.get("level", 1))
	var next_xp: int = HUNTER_XP_CAPS[mini(lv, 4)]
	metric_captions["B"].text = "HUNTER HP"
	numbers["B"].text = "%d/%d" % [int(h.hp), int(h.maxHp)]
	metric_captions["C"].text = "EVOLUTION"
	numbers["C"].text = "LV%d · %d/%d" % [lv, int(h.get("xp", 0)), next_xp] if lv < 4 else "LV4 MAX"

	if String(state.phase) == "defense_complete":
		board_status.text = result_name(state.result)
	elif int(state.tick) < int(h.stunnedUntil):
		board_status.text = "STUNNED BY DOOR EMP!"
	else:
		board_status.text = "HUNTING · Steer with WASD/Stick or tap a room. Return to North Gate to heal."

	var blackout := state.has("breaker") and int(state.tick) < int(state.breaker.trippedUntil)
	threat.text = "Main Breaker: %s · Slash doors & runners to gain XP and unlock skills." % ("BLACKOUT ACTIVE" if blackout else "Online")

	var lunge_cd := maxi(0, ceili((float(h.get("lungeReadyTick", 0)) - float(state.tick)) / 10.0))
	skill_buttons["lunge"].disabled = pending or lunge_cd > 0 or int(state.tick) < int(h.stunnedUntil)
	skill_buttons["lunge"].text = "Feral Lunge\n%ds" % lunge_cd if lunge_cd > 0 else "Feral Lunge\n+65% Speed"

	var roar_cd := maxi(0, ceili((float(h.get("roarReadyTick", 0)) - float(state.tick)) / 10.0))
	skill_buttons["roar"].disabled = pending or lv < 2 or roar_cd > 0 or int(state.tick) < int(h.stunnedUntil)
	skill_buttons["roar"].text = "Jam Roar\nUnlock Lv2" if lv < 2 else ("Jam Roar\n%ds" % roar_cd if roar_cd > 0 else "Jam Roar\nJam Turrets")

	var blk_cd := maxi(0, ceili((float(h.get("blackoutReadyTick", 0)) - float(state.tick)) / 10.0))
	skill_buttons["blackout"].disabled = pending or lv < 3 or blk_cd > 0 or int(state.tick) < int(h.stunnedUntil)
	skill_buttons["blackout"].text = "Blackout\nUnlock Lv3" if lv < 3 else ("Blackout\n%ds" % blk_cd if blk_cd > 0 else "Blackout\nCut Power")

func _render_defender_hud(state: Dictionary) -> void:
	hunter_tray.hide()
	var defender: Dictionary = state.defenders[seat]
	var setup := String(state.phase) == "setup"
	var playing := String(state.phase) == "defense"
	var eliminated := bool(defender.eliminated)
	var has_room: bool = defender.roomId != null and int(state.rooms[int(defender.roomId)].integrity) > 0
	var secs := maxi(0, ceili(((200.0 if setup else 3200.0) - float(state.tick)) / 10.0))

	metric_captions["A"].text = "TIME"
	numbers["A"].text = "%d:%02d" % [secs / 60, secs % 60]
	metric_captions["B"].text = "SUIT / DOOR"

	if setup:
		defender_tray.hide()
		numbers["B"].text = "%d HP" % int(defender.hp)
		metric_captions["C"].text = "SUPPLIES"
		numbers["C"].text = str(int(state.rooms[int(defender.roomId)].supplies)) if defender.roomId != null else "--"
		metric_captions["D"].text = "CHARGE"
		numbers["D"].text = str(int(state.rooms[int(defender.roomId)].charge)) if defender.roomId != null else "--"
		if defender.roomId != null:
			var rid := int(defender.roomId)
			board_status.text = "%s Secured · %ds\n%s" % [SHELTER_NAMES[rid], secs, PERK_INFO[rid]]
		else:
			board_status.text = "CLAIM A SHELTER · %ds\nSteer with WASD / Thumbstick or tap an open room!" % secs
		threat.text = "Tip: Press Tab/M or [Cam] to peek the full annex map."
		return

	if not has_room:
		current_room = {}
		_set_armed_item("")
		defender_tray.hide()
		numbers["B"].text = "OUT" if eliminated else "%d HP" % int(defender.hp)
		metric_captions["C"].text = "CARRY SUP"
		numbers["C"].text = str(int(defender.get("carrySupplies", 0)))
		metric_captions["D"].text = "CARRY CHG"
		numbers["D"].text = str(int(defender.get("carryCharge", 0)))
		if String(state.phase) == "defense_complete":
			board_status.text = result_name(state.result)
		elif eliminated:
			board_status.text = "ELIMINATED · Spectating surviving teammates"
		else:
			board_status.text = "ON FOOT IN CORRIDOR! Sprint to an open shelter or unlatched ally door!"
		_update_threat_line(state, -1, eliminated)
		return

	current_room = state.rooms[int(defender.roomId)]
	var rid := int(current_room.id)
	var max_hp := int(current_room.get("maxIntegrity", 72))
	numbers["B"].text = "%d/%d" % [int(current_room.integrity), max_hp]
	metric_captions["C"].text = "SUPPLIES"
	numbers["C"].text = str(int(current_room.supplies))
	metric_captions["D"].text = "CHARGE"
	numbers["D"].text = "%d/%d" % [int(current_room.charge), int(current_room.get("chargeCap", 40))]

	var blackout := state.has("breaker") and int(state.tick) < int(state.breaker.trippedUntil)
	if String(state.phase) == "defense_complete":
		board_status.text = result_name(state.result)
	elif blackout:
		board_status.text = "⚡ BLACKOUT (-50% Charge) · Unlatch & fix Central Breaker (+18S/+10C)!"
	else:
		board_status.text = "%s · %s" % [SHELTER_NAMES[rid], PERK_INFO[rid]]

	_update_threat_line(state, rid, eliminated)
	defender_tray.visible = playing and not eliminated and reconnect_until == 0

	var discount := rid == 4
	for entry_def in SPATIAL_ITEMS:
		var id: String = entry_def[0]
		var label: String = entry_def[1]
		var item: Dictionary = state.catalog[id]
		var btn: Button = build_buttons[id]
		var sup_cost := maxi(1, floori(float(item.supplies) * 0.85)) if discount else int(item.supplies)
		var chg_cost := int(item.charge)
		var prereq_ok := _check_build_prereq(current_room, id, item)
		btn.disabled = pending or not prereq_ok or int(current_room.supplies) < sup_cost or int(current_room.charge) < chg_cost
		var prefix := "▶ " if armed_item == id else ""
		btn.text = "%s%s\n%dS / %dC" % [prefix, label, sup_cost, chg_cost]

	var rep_cd := maxi(0, ceili((float(current_room.repairReadyTick) - float(state.tick)) / 10.0))
	repair_button.disabled = pending or rep_cd > 0 or int(current_room.integrity) >= max_hp or int(current_room.supplies) < 6
	repair_button.text = "Repair\n%ds" % rep_cd if rep_cd > 0 else "Repair\n6S"

	var emp_cost := 4 if rid == 0 else 6
	var emp_cd := maxi(0, ceili((float(current_room.empReadyTick) - float(state.tick)) / 10.0))
	var hunter_near := _hunter_near_room(state, rid)
	emp_button.disabled = pending or not hunter_near or emp_cd > 0 or int(current_room.charge) < emp_cost
	emp_button.text = "EMP\n%ds" % emp_cd if emp_cd > 0 else ("EMP NOW!\n%dC" % emp_cost if hunter_near else "Door EMP\n%dC" % emp_cost)

	var unlatched := bool(defender.get("unlatched", false))
	unlatch_button.disabled = pending
	unlatch_button.text = "Bolt\nDoor" if unlatched else "Unlatch\nDoor"
	evac_button.disabled = pending
	evac_button.text = "EVAC\nOUT"

	var tr_cd := maxi(0, ceili((float(current_room.transferReadyTick) - float(state.tick)) / 10.0))
	transfer_button.disabled = pending or tr_cd > 0 or int(current_room.charge) < 5
	transfer_button.text = "Send 5C\n%ds" % tr_cd if tr_cd > 0 else "Send 5C\nAllies"

func _check_build_prereq(room: Dictionary, id: String, item: Dictionary) -> bool:
	var kind := String(item.kind)
	if kind == "shutter":
		return int(room.shutter) == int(item.requires)
	var structs: Array = room.get("structures", [])
	if int(item.requires) > 0:
		for s in structs:
			if String(s.kind) == kind and int(s.tier) == int(item.requires):
				return true
		return kind == "generator" and int(room.generator) == 1
	var count := 0
	for s in structs:
		if String(s.kind) == kind:
			count += 1
	return count < int(item.maxCount)

func _hunter_near_room(state: Dictionary, rid: int) -> bool:
	if state.get("hunter") == null or rid < 0:
		return false
	var h: Dictionary = state.hunter
	if int(state.tick) < int(h.stunnedUntil) or String(h.state) == "recovering":
		return false
	var door: Array = floor_plan.rooms_on_grid[rid].door_tile
	return Vector2(float(h.x), float(h.y)).distance_to(Vector2(float(door[0]) + 0.5, float(door[1]) + 0.5)) <= 3.6

func _update_threat_line(state: Dictionary, own_rid: int, _eliminated: bool) -> void:
	if state.get("hunter") == null:
		threat.text = ""
		return
	var h: Dictionary = state.hunter
	var alive_allies := 0
	for d in state.defenders:
		if not bool(d.eliminated):
			alive_allies += 1
	var near := _hunter_near_room(state, own_rid)
	threat.add_theme_color_override("font_color", Presentation.RUST if near else Presentation.STEEL)
	var alert := " · ⚠ HUNTER AT YOUR DOOR!" if near else ""
	var crates_cnt: int = state.get("crates", []).size()
	var crate_hint := (" · %d Corridor Crate(s) active" % crates_cnt) if crates_cnt > 0 else ""
	threat.text = "Hunter Lv%d (%d/%d HP) · %d Defenders alive%s%s" % [
		int(h.get("level", 1)), int(h.hp), int(h.maxHp), alive_allies, crate_hint, alert
	]
