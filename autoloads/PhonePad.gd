## One extra input source for a human. Keep it separate from Input.action_press:
## a phone release must never cancel a held key, pad button or screen touch.
extends Node
class_name PhonePad

signal changed
signal view_requested(view: Dictionary)

enum State { OPENING, INVITING, PAIRED, RESERVED, FAILED }
## Controller+ positional buttons, independent of the phone's letter preference.
enum KeyPosition { SOUTH, EAST, WEST, NORTH, LB, RB, LT, RT, SELECT, START, L3, R3, UP, DOWN, LEFT, RIGHT }
const BUTTONS: Dictionary = {
	KeyPosition.SOUTH: "item_2", KeyPosition.EAST: "item_3", KeyPosition.WEST: "item_1",
	KeyPosition.NORTH: "super", KeyPosition.LB: "toggle_view", KeyPosition.RB: "jump",
	KeyPosition.RT: "jump", KeyPosition.SELECT: "toggle_view",
}
const DIRECTIONS: Array[String] = ["ui_up", "ui_down", "ui_left", "ui_right"]
const PRESS: float = 0.5
const COLORS: Array[String] = ["PHONE_RED", "PHONE_BLUE", "PHONE_GREEN", "PHONE_YELLOW"]

var player_id: int
var state: State = State.OPENING
var invitation: Texture2D
var move: Vector2
var look: Vector2
var _held: Array[int] = []
var _edges: Dictionary[String, int] = {}


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	GameManager.state_changed.connect(func(_state: int) -> void: refresh())
	LocalizationManager.language_changed.connect(func(_language: int) -> void: refresh())


func set_state(next: State) -> void:
	state = next
	if state != State.INVITING:
		invitation = null
	refresh()
	changed.emit()


func refresh() -> void:
	move = Vector2.ZERO
	look = Vector2.ZERO
	_edges.clear()
	if state == State.PAIRED:
		view_requested.emit(_view())


func just_pressed(action: String) -> bool:
	return _edges.get(action, -1) == Engine.get_physics_frames()


## Buffer taps between physics ticks. Navigation uses press edges too, so the
## button that chose a hunter cannot also fire an item when the match starts.
func sample(input: Dictionary) -> void:
	if state != State.PAIRED or GameManager.is_bot(player_id) and not _in_menu():
		return
	var axes: Array = input.axes
	var buttons: Array = input.buttons
	var left: Vector2 = Vector2(axes[0], axes[1]) + Vector2(
		buttons[KeyPosition.RIGHT] - buttons[KeyPosition.LEFT],
		buttons[KeyPosition.DOWN] - buttons[KeyPosition.UP])
	var down: Array[int] = []
	for i: int in KeyPosition.UP:
		if buttons[i] >= PRESS:
			down.append(i)
	if GameManager.is_playing():
		move = left.limit_length()
		look = Vector2(axes[2], axes[3]).limit_length()
	else:
		if left.y < -PRESS: down.append(KeyPosition.UP)
		if left.y > PRESS: down.append(KeyPosition.DOWN)
		if left.x < -PRESS: down.append(KeyPosition.LEFT)
		if left.x > PRESS: down.append(KeyPosition.RIGHT)
	var previous: Array[int] = _held
	_held = down
	for key: int in down:
		if key in previous:
			continue
		if GameManager.is_playing() and BUTTONS.has(key):
			_edges[BUTTONS[key]] = Engine.get_physics_frames() + 1
		elif key == KeyPosition.START and (GameManager.is_playing() or get_tree().paused):
			InputManager.pause_by_phone()
			return
		elif _choosing():
			InputManager.choose_by_phone(player_id, key)
			return
		elif _in_menu():
			_navigate(key)
			return


func _choosing() -> bool:
	return GameManager.get_state() == Constants.GameState.LOBBY and InputManager.choosing_hunters


func _in_menu() -> bool:
	return not _choosing() and GameManager.get_state() in [
		Constants.GameState.LOBBY, Constants.GameState.PAUSED, Constants.GameState.GAME_OVER]


func _navigate(key: int) -> void:
	var action: String = ""
	if key >= KeyPosition.UP:
		action = DIRECTIONS[key - KeyPosition.UP]
	elif key == KeyPosition.SOUTH:
		action = "ui_accept"
	elif key == KeyPosition.EAST:
		action = "ui_cancel"
	if action.is_empty():
		return
	for pressed: bool in [true, false]:
		var event: InputEventAction = InputEventAction.new()
		event.action = action
		event.pressed = pressed
		get_viewport().push_input(event)


func seat_name() -> String:
	return "%s %s" % [tr("UI_PLAYER_SHORT").format([player_id + 1]), tr(COLORS[player_id])]


func device_name() -> String:
	return tr("PHONE_DEVICE").format([player_id + 1])


func _view() -> Dictionary:
	var title: String = tr("UI_TITLE")
	var label: String = "UI_TITLE"
	var view: Dictionary = {"kind": "gamepad", "title": title, "modes": ["gamepad"]}
	if _in_menu() or _choosing():
		label = "UI_SELECT_HERO" if _choosing() else "UI_MAIN_MENU"
		if GameManager.get_state() == Constants.GameState.PAUSED:
			label = "MSG_PAUSED"
		elif GameManager.get_state() == Constants.GameState.GAME_OVER:
			label = "MSG_MATCH_END"
		var confirm: String = tr("UI_CHOOSE") if _choosing() else tr("PHONE_OK")
		var buttons: Array[Dictionary] = [{"id": "face.south", "label": confirm}]
		if GameManager.get_state() != Constants.GameState.GAME_OVER:
			var back: String = tr("UI_RESUME") if get_tree().paused else tr("UI_BACK")
			buttons.append({"id": "face.east", "label": back})
		view.merge({"layout": "compact", "move": "dpad", "buttons": buttons})
	else:
		view.merge({"completeControls": true,
			"parts": {"left": "stick", "right": "stick-buttons", "shoulders": "lr"},
			"faceLabels": {"face.west": "1", "face.south": "2", "face.east": "3",
				"face.north": tr("PHONE_SUPER")},
			"captions": {"stick.left": tr("ACTION_MOVE"), "stick.right": tr("PHONE_LOOK"),
				"shoulder.left": tr("PHONE_VIEW"), "shoulder.right": tr("ACTION_JUMP"),
				"menu.select": tr("PHONE_VIEW"), "menu.start": tr("ACTION_PAUSE"),
				"face.west": tr("ACTION_ITEM_1"), "face.south": tr("ACTION_ITEM_2"),
				"face.east": tr("ACTION_ITEM_3")}})
	view.instruments = {"lcd": [seat_name(), device_name(), tr(label)]}
	return view


func status_text() -> String:
	return tr(["PHONE_OPENING", "PHONE_SCAN", "PHONE_PAIRED", "PHONE_LOST", "PHONE_FAILED"][state])
