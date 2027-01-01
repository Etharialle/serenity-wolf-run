extends Control

@onready var heading_label: Label = $Center/Panel/VBox/HeadingLabel
@onready var detail_label: Label = $Center/Panel/VBox/DetailLabel
@onready var action_button: Button = $Center/Panel/VBox/ActionButton

var _active_mode: GameRouter.PlayMode = GameRouter.PlayMode.NONE
var _accept_lockout: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	action_button.pressed.connect(_on_action_pressed)
	GameRouter.play_mode_changed.connect(_on_play_mode_changed)


func _exit_tree() -> void:
	if GameRouter.play_mode_changed.is_connected(_on_play_mode_changed):
		GameRouter.play_mode_changed.disconnect(_on_play_mode_changed)


func _process(delta: float) -> void:
	if _accept_lockout > 0.0:
		_accept_lockout = maxf(0.0, _accept_lockout - delta)
		if _accept_lockout <= 0.0 and visible:
			action_button.disabled = false
			action_button.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if not visible or _accept_lockout > 0.0:
		return
	if event.is_action_pressed("ui_confirm"):
		_on_action_pressed()
		get_viewport().set_input_as_handled()


func _on_play_mode_changed(mode: GameRouter.PlayMode) -> void:
	if not is_inside_tree():
		return
	_active_mode = mode
	if mode == GameRouter.PlayMode.LEVEL_COMPLETE:
		visible = true
		_accept_lockout = 0.35
		action_button.disabled = true
		var secs: float = float(GameRouter.last_clear_time_ms) / 1000.0
		heading_label.text = "STAGE CLEAR!"
		detail_label.text = "Clear Time: %.2fs — Path progress saved." % secs
		action_button.text = "Return to Overworld (Enter / Space)"
	elif mode == GameRouter.PlayMode.GAME_OVER:
		visible = true
		_accept_lockout = 0.35
		action_button.disabled = true
		heading_label.text = "GAME OVER"
		detail_label.text = "Out of lives! Returning to Overworld with 3 fresh lives."
		action_button.text = "Back to Overworld (Enter / Space)"
	else:
		visible = false
		_accept_lockout = 0.0


func _on_action_pressed() -> void:
	if _accept_lockout > 0.0:
		return
	if _active_mode == GameRouter.PlayMode.LEVEL_COMPLETE:
		GameRouter.go_to_overworld()
	elif _active_mode == GameRouter.PlayMode.GAME_OVER:
		GameRouter.return_to_overworld_after_game_over()
