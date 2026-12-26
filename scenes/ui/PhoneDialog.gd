## One row per human, in the lobby and in the pause menu. Closing the panel
## cancels unfinished invitations but keeps paired phones across rematches.
extends CenterContainer
class_name PhoneDialog

const QR_SIZE: Vector2 = Vector2(368, 368)
const LIST_WIDTH: float = 570.0
const NONE: int = -1

var _underlay: Control
var _return_to: Button
var _body: BoxContainer = BoxContainer.new()
var _picture: TextureRect = TextureRect.new()
var _hint: Label = Label.new()
var _close: Button = Button.new()
var _labels: Array[Label] = []
var _buttons: Array[Button] = []
var _pending: int = NONE


static func install(return_to: Button, underlay: Control, human_count: Callable) -> void:
	var entry: Button = Button.new()
	entry.text = "PHONE_TITLE"
	entry.theme_type_variation = &"PhoneButton"
	return_to.get_parent().add_child(entry)
	entry.pressed.connect(func() -> void:
		var dialog: PhoneDialog = PhoneDialog.new()
		dialog._return_to = return_to
		dialog._underlay = underlay
		dialog._build(human_count.call())
		underlay.hide()
		underlay.get_parent().add_child(dialog)
		dialog.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		dialog._buttons[0].grab_focus())


func _build(humans: int) -> void:
	var panel: PanelContainer = PanelContainer.new()
	panel.theme_type_variation = &"DialogPanel"
	add_child(panel)
	_body.theme_type_variation = &"PhoneRow"
	panel.add_child(_body)
	var column: VBoxContainer = VBoxContainer.new()
	column.custom_minimum_size.x = LIST_WIDTH
	_body.add_child(column)
	var title: Label = Label.new()
	title.text = "PHONE_TITLE"
	title.theme_type_variation = &"HeadingLabel"
	column.add_child(title)
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_hint)
	for pid: int in humans:
		var row: HBoxContainer = HBoxContainer.new()
		column.add_child(row)
		var label: Label = Label.new()
		label.modulate = Constants.PLAYER_COLORS[pid]
		label.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_child(label)
		_labels.append(label)
		var action: Button = Button.new()
		action.pressed.connect(_pick.bind(pid))
		row.add_child(action)
		_buttons.append(action)
	_close.text = "UI_CLOSE"
	_close.pressed.connect(_dismiss)
	column.add_child(_close)
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_picture.custom_minimum_size = QR_SIZE
	_picture.size_flags_horizontal = SIZE_SHRINK_CENTER
	_picture.size_flags_vertical = SIZE_SHRINK_CENTER
	_body.add_child(_picture)
	ScreenLayout.layout_changed.connect(_arrange)
	InputManager.phones_changed.connect(_refresh.unbind(1))
	LocalizationManager.language_changed.connect(_refresh.unbind(1))
	_arrange()
	_refresh()


func _arrange() -> void:
	_body.vertical = ScreenLayout.portrait


func _pick(pid: int) -> void:
	var pad: PhonePad = InputManager.phones.get(pid)
	if pad:
		InputManager.drop_phone(pid)
		if pad.state != PhonePad.State.FAILED:
			return
	_pending = pid
	InputManager.pair_phone(pid, _buttons.size())


func _refresh() -> void:
	_picture.hide()
	_picture.texture = null
	_hint.text = "PHONE_TRUST"
	var pending: PhonePad = InputManager.phones.get(_pending)
	if pending:
		match pending.state:
			PhonePad.State.INVITING:
				_picture.texture = pending.invitation
				_picture.show()
				_hint.text = tr("PHONE_INSTRUCTIONS").format([pending.seat_name()])
			PhonePad.State.PAIRED:
				_pending = NONE
				_hint.text = tr("PHONE_READY").format([pending.device_name(), pending.seat_name()])
				_close.grab_focus()
			PhonePad.State.FAILED:
				_hint.text = "PHONE_ERROR"
			PhonePad.State.OPENING:
				_hint.text = "PHONE_STARTING"
	else:
		_pending = NONE
	for pid: int in _buttons.size():
		var pad: PhonePad = InputManager.phones.get(pid)
		var action: Button = _buttons[pid]
		action.disabled = _pending != NONE and _pending != pid
		action.text = "PHONE_PAIR"
		_labels[pid].text = tr("UI_PLAYER_SHORT").format([pid + 1]) + "  " + tr(PhonePad.COLORS[pid])
		if pad:
			_labels[pid].text = pad.seat_name() + "  " + pad.status_text()
			if pad.state == PhonePad.State.PAIRED:
				_labels[pid].text = pad.seat_name() + "  " + pad.device_name()
			match pad.state:
				PhonePad.State.PAIRED, PhonePad.State.RESERVED: action.text = "PHONE_DROP"
				PhonePad.State.FAILED: action.text = "PHONE_RETRY"
				_: action.text = "PHONE_CANCEL"


## Phone navigation can leave this panel, never take or release another seat.
func _input(event: InputEvent) -> void:
	if event is InputEventAction:
		get_viewport().set_input_as_handled()
		if _pending == NONE and (event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel")):
			_dismiss()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_dismiss()


func _dismiss() -> void:
	if _pending != NONE:
		InputManager.drop_phone(_pending)
	hide()
	_underlay.show()
	_return_to.grab_focus()
	queue_free()
