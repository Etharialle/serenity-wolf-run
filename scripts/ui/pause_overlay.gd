extends Control

@onready var resume_btn: Button = $Center/Panel/VBox/ResumeButton
@onready var restart_btn: Button = $Center/Panel/VBox/RestartButton
@onready var map_btn: Button = $Center/Panel/VBox/MapButton
@onready var mute_btn: Button = $Center/Panel/VBox/MuteButton
@onready var quit_btn: Button = $Center/Panel/VBox/QuitButton


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	resume_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx(AudioManager.Cue.UI_CONFIRM)
		GameRouter.set_paused(false)
	)
	restart_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx(AudioManager.Cue.UI_CONFIRM)
		GameRouter.restart_level()
	)
	map_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx(AudioManager.Cue.UI_CONFIRM)
		GameRouter.go_to_overworld()
	)
	mute_btn.pressed.connect(func() -> void:
		AudioManager.toggle_mute(false)
		if not AudioManager.is_muted():
			AudioManager.play_sfx(AudioManager.Cue.UI_CONFIRM)
	)
	quit_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx(AudioManager.Cue.UI_CONFIRM)
		GameRouter.quit_game()
	)
	_sync_mute_button(AudioManager.is_muted())
	AudioManager.mute_changed.connect(_sync_mute_button)
	GameRouter.play_mode_changed.connect(_on_play_mode_changed)


func _exit_tree() -> void:
	if GameRouter.play_mode_changed.is_connected(_on_play_mode_changed):
		GameRouter.play_mode_changed.disconnect(_on_play_mode_changed)
	if AudioManager.mute_changed.is_connected(_sync_mute_button):
		AudioManager.mute_changed.disconnect(_sync_mute_button)


func _sync_mute_button(is_muted: bool) -> void:
	if mute_btn != null:
		mute_btn.text = "Audio: OFF (F4)" if is_muted else "Audio: ON (F4)"


func _unhandled_input(event: InputEvent) -> void:
	if not is_inside_tree():
		return
	if event.is_action_pressed("pause"):
		var host: Node = get_parent().get_parent()
		if host != null and (bool(host.get("_restarting_life")) or bool(host.get("_warping"))):
			return
		if GameRouter.play_mode == GameRouter.PlayMode.ACTIVE or GameRouter.play_mode == GameRouter.PlayMode.PAUSED:
			get_viewport().set_input_as_handled()
			GameRouter.toggle_pause()


func _on_play_mode_changed(mode: GameRouter.PlayMode) -> void:
	if not is_inside_tree():
		return
	visible = (mode == GameRouter.PlayMode.PAUSED)
	if visible:
		resume_btn.grab_focus()
