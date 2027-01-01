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
		get_viewport().set_input_as_handled()
		_on_action_pressed()


func _on_play_mode_changed(mode: GameRouter.PlayMode) -> void:
	if not is_inside_tree():
		return
	_active_mode = mode
	if mode == GameRouter.PlayMode.LEVEL_COMPLETE:
		visible = true
		_accept_lockout = 0.35
		action_button.disabled = true
		var secs: float = float(GameRouter.last_clear_time_ms) / 1000.0
		var hi_tag: String = "  [NEW HIGH SCORE!]" if GameRouter.last_was_new_high_score else ""
		var is_nome_finale: bool = str(GameRouter.active_request.get("node_id", "")) == "r9_05_nome_depot"
		if is_nome_finale:
			heading_label.text = "SERUM DELIVERED TO NOME!"
			detail_label.text = (
				"Home is saved! Serenity conquered all 9 Reaches of the Iditarod Trail!\nTime: %.1fs (Left: %ds -> +%d pts)  |  Stage: %d\nFinal Run Score: %d%s" % [
					secs,
					GameRouter.last_remaining_sec,
					GameRouter.last_time_bonus,
					GameRouter.last_stage_total_score,
					GameRouter.total_score,
					hi_tag,
				]
			)
			action_button.text = "Return to Trail Map as Hero (Enter / Space)"
		else:
			heading_label.text = "WAYSTATION REACHED!"
			detail_label.text = (
				"Time: %.1fs (Left: %ds -> +%d pts)\nEnemies: %d  |  Power-Ups: %d  |  Stage: %d\nTotal Score: %d%s" % [
					secs,
					GameRouter.last_remaining_sec,
					GameRouter.last_time_bonus,
					GameRouter.stage_enemies_defeated,
					GameRouter.stage_powerups_gained,
					GameRouter.last_stage_total_score,
					GameRouter.total_score,
					hi_tag,
				]
			)
			action_button.text = "Continue Along Trail (Enter / Space)"
	elif mode == GameRouter.PlayMode.GAME_OVER:
		visible = true
		_accept_lockout = 0.35
		action_button.disabled = true
		heading_label.text = "LOST IN THE BLIZZARD"
		detail_label.text = "Regrouping at the trail map with 3 fresh lives — home still needs you."
		action_button.text = "Back to Trail Map (Enter / Space)"
	else:
		visible = false
		_accept_lockout = 0.0


func _on_action_pressed() -> void:
	if _accept_lockout > 0.0:
		return
	AudioManager.play_sfx(AudioManager.Cue.UI_CONFIRM)
	if _active_mode == GameRouter.PlayMode.LEVEL_COMPLETE:
		GameRouter.go_to_overworld()
	elif _active_mode == GameRouter.PlayMode.GAME_OVER:
		GameRouter.return_to_overworld_after_game_over()
