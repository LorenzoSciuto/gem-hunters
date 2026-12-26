## MatchOverlay.gd
## Full-screen layer above the split-screen viewports: 3-2-1-GO countdown,
## the frenzy banner, and the pause menu. Keeps running while the tree is paused.
extends CanvasLayer

const MAIN_MENU_SCENE: String = "res://scenes/ui/MainMenu.tscn"
const MATCH_SCENE: String = "res://scenes/main/Main.tscn"
const POP_SCALE: float = 1.6
const POP_DURATION: float = 0.35
const GO_HOLD: float = 0.6
const BANNER_PULSE: float = 1.08
## The frenzy banner is a short announcement; each HUD's clock then shows "x2".
const FRENZY_BANNER_TIME: float = 3.0

@onready var countdown_label: Label = $CountdownLabel
@onready var frenzy_banner: PanelContainer = $FrenzyBanner
@onready var pause_menu: Control = $PauseMenu
@onready var resume_button: Button = $PauseMenu/Panel/VBox/ResumeButton
@onready var restart_button: Button = $PauseMenu/Panel/VBox/RestartButton
@onready var menu_button: Button = $PauseMenu/Panel/VBox/MenuButton
@onready var quit_button: Button = $PauseMenu/Panel/VBox/QuitButton


func _ready() -> void:
	InputManager.choose_hunters(true)
	if InputManager.phones_enabled():
		PhoneDialog.install(resume_button, $PauseMenu/Panel, GameManager.get_num_humans)
		InputManager.phone_pause.connect(_phone_pause)
	resume_button.pressed.connect(toggle_pause)
	restart_button.pressed.connect(_on_restart_pressed)
	menu_button.pressed.connect(_on_menu_pressed)
	quit_button.pressed.connect(func() -> void: get_tree().quit())
	quit_button.visible = not OS.has_feature("web")  # A browser tab can't be quit from inside.


## [param seconds_left] 3, 2, 1 shows the number; 0 shows "GO!" then hides.
func show_countdown(seconds_left: int) -> void:
	countdown_label.visible = true
	countdown_label.text = str(seconds_left) if seconds_left > 0 else tr("MSG_GO")
	countdown_label.scale = Vector2.ONE * POP_SCALE
	var tween: Tween = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(countdown_label, "scale", Vector2.ONE, POP_DURATION)
	if seconds_left <= 0:
		tween.tween_interval(GO_HOLD)
		tween.tween_property(countdown_label, "modulate:a", 0.0, POP_DURATION)
		tween.tween_callback(func() -> void:
			countdown_label.visible = false
			countdown_label.modulate.a = 1.0)


## Pulses for a few seconds, then hides (every HUD's clock keeps an "x2" tag).
func show_frenzy() -> void:
	frenzy_banner.visible = true
	var pulses: int = int(FRENZY_BANNER_TIME / (POP_DURATION * 2.0))
	var tween: Tween = create_tween().set_loops(pulses)
	tween.tween_property(frenzy_banner, "scale", Vector2.ONE * BANNER_PULSE, POP_DURATION)
	tween.tween_property(frenzy_banner, "scale", Vector2.ONE, POP_DURATION)
	tween.finished.connect(func() -> void: frenzy_banner.visible = false)


func _phone_pause() -> void:
	if GameManager.is_playing() or resume_button.is_visible_in_tree():
		toggle_pause()


## Escape (keyboard) or Start (any gamepad) toggles pause during play.
## Handled here because this layer keeps processing while the tree is paused.
func _unhandled_input(event: InputEvent) -> void:
	var pressed: bool = (event is InputEventKey and event.pressed and not event.echo \
		and (event as InputEventKey).keycode == KEY_ESCAPE) \
		or (event is InputEventJoypadButton and event.pressed \
		and (event as InputEventJoypadButton).button_index == JOY_BUTTON_START) \
		or (event is InputEventAction and event.is_action_pressed("ui_cancel") and pause_menu.visible)
	if pressed and (GameManager.is_playing() or resume_button.is_visible_in_tree()):
		toggle_pause()
		get_viewport().set_input_as_handled()


func toggle_pause() -> void:
	var pausing: bool = not pause_menu.visible
	pause_menu.visible = pausing
	get_tree().paused = pausing
	if pausing:
		GameManager.pause_match()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		resume_button.grab_focus()
	else:
		GameManager.resume_match()
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Same players, arena and hunters, straight back to the 3-2-1 countdown.
func _on_restart_pressed() -> void:
	get_tree().paused = false
	GameManager.reset_to_lobby()
	get_tree().change_scene_to_file(MATCH_SCENE)


func _on_menu_pressed() -> void:
	get_tree().paused = false
	GameManager.reset_to_lobby()
	get_tree().change_scene_to_file(MAIN_MENU_SCENE)
