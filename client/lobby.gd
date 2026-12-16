extends MarginContainer

const VERSION := "annex-8"
const Presentation := preload("res://presentation.gd")
var backdrop := Presentation.new()
var title := Label.new()
var menu_space := Control.new()
var metrics := HBoxContainer.new()
var numbers: Dictionary = {}
var preview_url := OS.get_environment("NIGHT_SHIFT_PREVIEW_URL")
var socket := WebSocketPeer.new()
var connecting := false
var sent_join := false
var connection_kind := "create"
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
var teammate_connected := true

var layout := VBoxContainer.new()
var address := LineEdit.new()
var code := LineEdit.new()
var status := Label.new()
var entry := VBoxContainer.new()
var history_panel := VBoxContainer.new()
var history_text := Label.new()
var lobby := VBoxContainer.new()
var roster_label := Label.new()
var ready_button: Button
var start_button: Button
var board := VBoxContainer.new()
var board_status := Label.new()
var threat := Label.new()
var floor_plan := preload("res://floor_plan.gd").new()
var actions := GridContainer.new()
var build_buttons: Dictionary = {}
var repair_button: Button
var transfer_button: Button
var emp_button: Button
var transfer_prompt := ConfirmationDialog.new()
var return_button: Button
var rematch_button: Button
var current_room: Dictionary = {}
var last_match: Dictionary = {}
const ITEMS := {
 "turret_1": "Build turret", "turret_2": "Upgrade turret",
 "shutter_2": "Reinforce shutter", "shutter_3": "Fortify shutter",
 "generator_2": "Upgrade generator",
}
const MAX_HP := [0, 72, 108, 152]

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
	layout.add_theme_constant_override("separation", 8)
	layout.add_child(menu_space)
	title.text = "NIGHT\nSHIFT"
	title.add_theme_font_override("font", Presentation.HEADLINE)
	title.add_theme_font_size_override("font_size", 66)
	title.add_theme_constant_override("line_spacing", -16)
	layout.add_child(title)
	layout.add_child(status)
	status.add_theme_color_override("font_color", Presentation.STEEL)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.text = "Host or join a private match."
	layout.add_child(entry)
	entry.add_theme_constant_override("separation", 12)
	address.text = String(profile.get_value("connection", "address", "ws://127.0.0.1:8080"))
	address.placeholder_text = "Server address"
	address.custom_minimum_size.y = 48
	entry.add_child(address)
	code.placeholder_text = "Six-digit room code"
	code.max_length = 6
	code.custom_minimum_size.y = 48
	entry.add_child(code)
	var menu_actions := HBoxContainer.new()
	menu_actions.add_theme_constant_override("separation", 8)
	entry.add_child(menu_actions)
	Presentation.primary(make_button(menu_actions, "Host match", connect_to_server.bind("create")))
	make_button(menu_actions, "Join match", connect_to_server.bind("join"))
	var options := HBoxContainer.new()
	options.add_theme_constant_override("separation", 8)
	entry.add_child(options)
	make_button(options, "Play solo", connect_to_server.bind("solo"))
	make_button(options, "Match history", request_history)
	if not preview_url.is_empty():
		status.text = "Play a local round with an automated teammate."
		for child in entry.get_children():
			child.hide()
		Presentation.primary(make_button(entry, "Play preview", func():
			address.text = preview_url
			connect_to_server("solo")
		))
	layout.add_child(history_panel)
	var history_scroll := ScrollContainer.new()
	history_scroll.custom_minimum_size.y = 380
	history_panel.add_child(history_scroll)
	history_text.add_theme_constant_override("line_spacing", 8)
	history_scroll.add_child(history_text)
	make_button(history_panel, "Back to main menu", func():
		history_panel.hide()
		entry.show()
		update_chrome()
		status.text = "Host or join a private match."
	)
	history_panel.hide()
	layout.add_child(lobby)
	lobby.add_child(roster_label)
	ready_button = make_button(lobby, "Ready", func(): send({"type": "ready", "value": not ready_state}))
	start_button = make_button(lobby, "Start", func(): send({"type": "start"}))
	lobby.hide()
	layout.add_child(board)
	board.add_theme_constant_override("separation", 7)
	metrics.add_theme_constant_override("separation", 6)
	board.add_child(metrics)
	for label in ["Time", "Supplies", "Charge"]:
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", Presentation.panel(Color("#202d29"), Color("#42564a")))
		metrics.add_child(card)
		var stack := VBoxContainer.new()
		stack.add_theme_constant_override("separation", 0)
		card.add_child(stack)
		var caption := Label.new()
		caption.text = label.to_upper()
		caption.add_theme_font_size_override("font_size", 10)
		caption.add_theme_color_override("font_color", Presentation.STEEL)
		stack.add_child(caption)
		var number := Label.new()
		number.add_theme_font_override("font", Presentation.HEADLINE)
		number.add_theme_font_size_override("font_size", 25)
		stack.add_child(number)
		numbers[label] = number
	board.add_child(board_status)
	board_status.add_theme_font_override("font", Presentation.HEADLINE)
	board_status.add_theme_font_size_override("font_size", 19)
	board.add_child(floor_plan)
	floor_plan.room_selected.connect(request_claim)
	threat.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	board.add_child(threat)
	threat.hide()
	actions.columns = 2
	actions.add_theme_constant_override("h_separation", 8)
	actions.add_theme_constant_override("v_separation", 6)
	board.add_child(actions)
	for item in ITEMS:
		var button := make_button(actions, ITEMS[item], request_build.bind(item))
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_font_size_override("font_size", 14)
		build_buttons[item] = button
	repair_button = make_button(actions, "Repair shutter", func(): send_action({"type": "repair"}))
	repair_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	repair_button.add_theme_font_size_override("font_size", 14)
	transfer_button = make_button(actions, "Send charge", func(): transfer_prompt.popup_centered())
	transfer_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	transfer_button.add_theme_font_size_override("font_size", 14)
	transfer_prompt.title = "Send 5 charge?"
	transfer_prompt.dialog_text = "Your teammate receives 5 charge immediately."
	transfer_prompt.ok_button_text = "Send charge"
	transfer_prompt.confirmed.connect(func():
		if actions.visible and not transfer_button.disabled:
			send_action({"type": "transfer"})
	)
	add_child(transfer_prompt)
	emp_button = make_button(actions, "Door EMP", func(): send_action({"type": "emp"}))
	emp_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	emp_button.add_theme_font_size_override("font_size", 14)
	Presentation.primary(emp_button)
	rematch_button = make_button(board, "Play again", func():
		rematch_button.disabled = true
		send({"type": "rematch", "matchId": match_id})
	)
	rematch_button.hide()
	return_button = make_button(board, "Back to main menu", func():
		send({"type": "leave"})
		resume_token = ""
		reconnect_until = 0
		seat = -1
		status.text = "Host or join a private match." if preview_url.is_empty() else "Play a local round with an automated teammate."
		socket.close()
	)
	return_button.hide()
	actions.hide()
	board.hide()
	update_chrome()

func make_button(parent: Control, caption: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size.y = 48
	if parent is HBoxContainer:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(action)
	parent.add_child(button)
	return button

func update_chrome() -> void:
	var menu := entry.visible
	backdrop.show_menu_art(menu)
	menu_space.visible = menu
	menu_space.custom_minimum_size.y = 154.0 if preview_url.is_empty() else 180.0
	title.text = "NIGHT\nSHIFT" if menu else "NIGHT SHIFT"
	title.add_theme_font_size_override("font_size", 66 if menu else 25)
	title.add_theme_constant_override("line_spacing", -14 if menu else 0)

func connect_to_server(kind: String) -> void:
	if connecting:
		return
	if kind == "join" and (code.text.length() != 6 or not code.text.is_valid_int()):
		status.text = "Enter the six-digit room code."
		return
	connection_kind = kind
	asking_history = false
	resume_token = ""
	reconnect_until = 0
	seat = -1
	sequence = 1
	match_id = ""
	pending = false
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
					send({"type": operation, "version": VERSION, "code": code.text, "guestKey": guest_key})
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
		render_match(last_match)
		return
	if seat >= 0 or not sent_join:
		status.text = "Disconnected. Host or join again."
	show_main_menu()

func resume_failed() -> void:
	connecting = false
	socket = WebSocketPeer.new()
	reconnect_until = 0
	status.text = "Your seat reservation expired. Host or join a new match."
	show_main_menu()

func show_main_menu() -> void:
	transfer_prompt.hide()
	seat = -1
	resume_token = ""
	match_id = ""
	lobby.hide()
	board.hide()
	entry.show()
	update_chrome()

func send(payload: Dictionary) -> void:
	socket.send_text(JSON.stringify(payload))

func request_claim(room: int) -> void:
	send_action({"type": "claim", "roomId": room})

func request_build(item: String) -> void:
	send_action({"type": "build", "itemId": item, "revision": current_room.revision})

func send_action(payload: Dictionary) -> void:
	if pending or reconnect_until > 0:
		return
	pending = true
	payload.matchId = match_id
	payload.seq = sequence
	send(payload)
	render_match(last_match)

func handle(message: Dictionary) -> void:
	match message.type:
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
			room_code = message.code
			resume_token = message.token
			entry.hide()
			lobby.show()
			update_chrome()
		"resumed":
			reconnect_until = 0
			seat = int(message.seat)
			sequence = int(message.nextSeq)
			pending = false
			status.text = "Reconnected."
			if message.get("lastReceipt", {}).get("action") == "build" and message.lastReceipt.result == "ACCEPTED":
				status.text = "Reconnected. Your last purchase was saved."
			render_match(message.match)
		"roster":
			var other: int = 1 - seat
			teammate_connected = message.connected[other]
			if message.inMatch:
				if not last_match.is_empty():
					render_match(last_match)
				return
			match_id = ""
			last_match = {}
			pending = false
			sequence = 1
			board.hide()
			lobby.show()
			ready_state = message.ready[seat]
			status.text = "Room code  %s" % message.code
			roster_label.text = "You are Defender %d\n%s" % [seat + 1,
				("Teammate ready" if message.ready[other] else "Teammate joined") if message.occupied[other] else "Waiting for teammate"]
			ready_button.text = "Cancel ready" if ready_state else "Ready"
			start_button.visible = int(message.host) == seat
			start_button.disabled = not (ready_state and message.ready[other])
		"state":
			render_match(message.match)
		"receipt":
			pending = false
			sequence = int(message.seq) + 1
			if message.result == "ACCEPTED":
				status.text = {"claim": "Shelter route confirmed.", "build": "Construction complete.", "repair": "Shutter repaired.", "transfer": "Sent 5 charge to your teammate.", "emp": "Hunter stunned. Make those seconds count."}.get(message.action, "Action complete.")
			else:
				status.text = String(message.result).replace("_", " ").capitalize()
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

func save_address() -> void:
	if not preview_url.is_empty():
		return
	profile.set_value("connection", "address", address.text.strip_edges())
	profile.save(PROFILE_PATH)

func result_name(outcome: Variant) -> String:
	return {
		"hunter_defeated": "Victory · hunter defeated",
		"defenders_lost": "Defeat · all shelters breached",
		"extracted": "Victory · extraction complete",
		"interrupted": "Interrupted · server restarted",
	}.get(outcome, "")

func render_match(state: Dictionary) -> void:
	if not match_id.is_empty() and match_id != state.id:
		sequence = 1
		pending = false
	if not last_match.is_empty() and last_match.phase == "setup" and state.phase == "defense" and reconnect_until == 0:
		status.text = "Build a turret. Use Door EMP when the hunter reaches you."
	if match_id != state.id or state.phase != "defense" or reconnect_until > 0:
		transfer_prompt.hide()
	if seat >= 0 and state.lastTransfer != null and not last_match.is_empty() and last_match.id == state.id:
		var event: Dictionary = state.lastTransfer
		if last_match.lastTransfer != event and state.tick - event.tick <= 2 and event.to == state.defenders[seat].roomId:
			status.text = "Teammate sent you 5 charge."
	last_match = state
	match_id = state.id
	entry.hide()
	lobby.hide()
	board.show()
	update_chrome()
	var defender: Dictionary = state.defenders[seat]
	var setup: bool = state.phase == "setup"
	floor_plan.present(state, seat, setup and not pending and reconnect_until == 0 and defender.travel == null and defender.roomId == null)
	var seconds := maxi(0, ceili((200 - float(state.tick)) / 10))
	var location := "Tap an open shelter on the map."
	if defender.travel != null:
		location = "Returning to the desk. Choose another shelter on arrival." if defender.travel.returning else "Moving to shelter."
	elif defender.roomId != null:
		location = "Shelter %d secured" % (int(defender.roomId) + 1)
	board_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	metrics.hide()
	board_status.text = "Claim a shelter · %ds\n%s" % [seconds, location]
	return_button.visible = state.phase == "defense_complete" and reconnect_until == 0
	rematch_button.visible = return_button.visible
	rematch_button.disabled = not return_button.visible
	if not setup:
		render_defense(state, defender)
		return
	actions.hide()
	threat.hide()


func render_defense(state: Dictionary, defender: Dictionary) -> void:
	current_room = state.rooms[int(defender.roomId)]
	var playing: bool = state.phase == "defense"
	var seconds := maxi(0, ceili((3200 - float(state.tick)) / 10))
	var maximum: int = MAX_HP[int(current_room.shutter)]
	var own := "Shelter %d · %d/%d integrity" % [int(current_room.id) + 1, current_room.integrity, maximum]
	var outcome := result_name(state.result)
	var breached: bool = current_room.integrity <= 0
	if breached:
		own = "Shelter %d breached · Spectating" % (int(current_room.id) + 1)
	metrics.visible = playing
	numbers["Time"].text = "%d:%02d" % [seconds / 60, seconds % 60]
	numbers["Supplies"].text = str(int(current_room.supplies))
	numbers["Charge"].text = str(int(current_room.charge))
	board_status.text = own if playing else outcome + "\n" + own
	var hunter: Dictionary = state.hunter
	var location := {"Entrance": "Service entrance", "N": "North", "E": "East", "S": "South", "W": "West", "M": "West passage", "Q": "East passage"}
	var whereabouts: String = location[hunter.node]
	if hunter.travel != null:
		whereabouts += " → %s" % location[hunter.travel.to]
	var intent := String(hunter.state).capitalize()
	if hunter.target != null:
		intent = "Targeting Shelter %d" % (int(hunter.target) + 1)
		if hunter.travel == null:
			intent = "Attacking Shelter %d" % (int(hunter.target) + 1)
	var stunned: bool = state.tick < hunter.stunnedUntil
	if stunned:
		intent = "Stunned"
	var under_attack: bool = hunter.state == "hunting" and hunter.travel == null and hunter.target == current_room.id and not stunned and not breached
	threat.add_theme_color_override("font_color", Presentation.RUST if under_attack else Presentation.PAPER)
	threat.text = "Hunter · %d/180 HP\n%s · %s" % [hunter.hp, whereabouts, intent] if playing else ""
	if under_attack:
		threat.text += " · YOUR DOOR"
	var teammate: Dictionary = state.rooms[int(state.defenders[1 - seat].roomId)]
	threat.text += ("\n" if playing else "") + "%s · Shelter %d · %s" % [
		"Bot teammate" if state.solo else "Teammate", int(teammate.id) + 1,
		"%d HP · %d charge" % [teammate.integrity, teammate.charge] if teammate.integrity > 0 else "Breached"]
	threat.show()
	if not state.solo and not teammate_connected:
		threat.text += " · Disconnected"
	actions.visible = playing and not breached and reconnect_until == 0
	for id in ITEMS:
		var item: Dictionary = state.catalog[id]
		var button: Button = build_buttons[id]
		button.visible = int(current_room[item.slot]) == int(item.requires)
		button.disabled = pending or current_room.supplies < item.supplies or current_room.charge < item.charge
		button.text = "%s\n%d supplies / %d charge" % [ITEMS[id], item.supplies, item.charge]
	var cooldown := maxi(0, ceili((float(current_room.repairReadyTick) - float(state.tick)) / 10))
	repair_button.disabled = pending or cooldown > 0 or current_room.integrity >= maximum or current_room.supplies < 6
	repair_button.text = "Repair shutter\n%ds cooldown" % cooldown if cooldown > 0 else "Repair shutter\n6 supplies"
	var transfer_cooldown := maxi(0, ceili((float(current_room.transferReadyTick) - float(state.tick)) / 10))
	var transfer_detail := "5 charge to teammate"
	if teammate.integrity <= 0:
		transfer_detail = "Teammate breached"
	elif transfer_cooldown > 0:
		transfer_detail = "%ds cooldown" % transfer_cooldown
	elif teammate.charge > 35:
		transfer_detail = "Teammate at capacity"
	transfer_button.disabled = pending or transfer_cooldown > 0 or teammate.integrity <= 0 or current_room.charge < 5 or teammate.charge > 35
	transfer_button.text = "Send charge\n%s" % transfer_detail
	var emp_cooldown := maxi(0, ceili((float(current_room.empReadyTick) - float(state.tick)) / 10))
	var emp_hint := "6 charge · Wait for attack"
	if emp_cooldown > 0:
		emp_hint = "%ds cooldown" % emp_cooldown
	elif under_attack:
		emp_hint = "6 charge · Stun hunter"
	emp_button.disabled = pending or not under_attack or emp_cooldown > 0 or current_room.charge < 6
	emp_button.text = "Door EMP\n%s" % emp_hint
