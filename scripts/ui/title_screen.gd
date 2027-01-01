extends Control

@onready var play_button: Button = $CenterBox/Panel/VBox/PlayButton
@onready var quit_button: Button = $CenterBox/Panel/VBox/QuitButton
@onready var status_label: Label = $CenterBox/Panel/VBox/StatusLabel


func _ready() -> void:
	play_button.pressed.connect(_on_play_pressed)
	quit_button.pressed.connect(_on_quit_pressed)
	play_button.grab_focus()

	var cleared_count: int = SaveManager.cleared_nodes.size()
	if cleared_count > 0:
		status_label.text = "Waystation candles lit: %d — Keep pushing toward the medicine!" % cleared_count
	else:
		status_label.text = "Winter fever grips home. Follow the trail candles to the medicine."


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_confirm") and not quit_button.has_focus():
		get_viewport().set_input_as_handled()
		_on_play_pressed()


func _on_play_pressed() -> void:
	AudioManager.play_sfx(AudioManager.Cue.UI_CONFIRM)
	GameRouter.go_to_overworld()


func _on_quit_pressed() -> void:
	AudioManager.play_sfx(AudioManager.Cue.UI_CONFIRM)
	GameRouter.quit_game()
